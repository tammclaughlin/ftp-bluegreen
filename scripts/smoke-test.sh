#!/bin/bash
# Start the smoke-test container inside the VPC, wait for it to finish and
# print what it logged.
#
#   AWS_PROFILE=claude-rw scripts/smoke-test.sh                          test the live name
#   AWS_PROFILE=claude-rw scripts/smoke-test.sh blue.ftplab-sd.internal  test one colour directly
set -euo pipefail
cd "$(dirname "$0")/.."

# On your machine the credentials come from a profile. In GitHub Actions they
# are already in the environment, so no profile is needed there.
if [[ -z "${AWS_PROFILE:-}" && -z "${AWS_ACCESS_KEY_ID:-}" ]]; then
  echo "Set AWS_PROFILE, for example: AWS_PROFILE=claude-rw scripts/smoke-test.sh" >&2
  exit 1
fi

tf_output() { terraform -chdir=infra output "$@"; }

cluster=$(tf_output -raw cluster)
host=${1:-$(tf_output -raw ftp_dns_name)}
subnets=$(tf_output -json subnet_ids | jq -r 'join(",")')
security_group=$(tf_output -raw job_security_group_id)

echo "Starting smoke test against $host ..."

# --overrides replaces the FTP_HOST the task definition would otherwise use.
task_arn=$(aws ecs run-task \
  --cluster "$cluster" \
  --task-definition "$cluster-smoke" \
  --launch-type FARGATE \
  --network-configuration "awsvpcConfiguration={subnets=[$subnets],securityGroups=[$security_group],assignPublicIp=ENABLED}" \
  --overrides "{\"containerOverrides\":[{\"name\":\"smoke\",\"environment\":[{\"name\":\"FTP_HOST\",\"value\":\"$host\"}]}]}" \
  --query 'tasks[0].taskArn' --output text)

if [[ -z "$task_arn" || "$task_arn" == "None" ]]; then
  echo "ECS did not start the task. Run the aws ecs run-task command by hand to see why." >&2
  exit 1
fi

task_id=${task_arn##*/}
echo "Task $task_id started. Waiting for it to finish (about a minute) ..."
aws ecs wait tasks-stopped --cluster "$cluster" --tasks "$task_arn"

echo "----------------------------------------------------------------------"
# The last log lines can arrive a few seconds after the task stops.
log=""
for _ in 1 2 3 4 5 6; do
  log=$(aws logs get-log-events --log-group-name "/ecs/$cluster" \
          --log-stream-name "smoke/smoke/$task_id" --start-from-head \
          --query 'events[].message' --output json 2>/dev/null | jq -r '.[]') || log=""
  grep -q '^== smoke test' <<<"$log" && break
  sleep 5
done
echo "${log:-(no log output - see the stopped reason below)}"
echo "----------------------------------------------------------------------"

read -r exit_code reason < <(aws ecs describe-tasks --cluster "$cluster" --tasks "$task_arn" \
  --query 'tasks[0].[containers[0].exitCode,stoppedReason]' --output text)

if [[ "$exit_code" == "0" ]]; then
  echo "RESULT: passed"
else
  echo "RESULT: FAILED (exit code $exit_code, $reason)"
  exit 1
fi
