#!/bin/bash
# Show which colour is live and what each colour is running.
# The Terraform equivalent of "ftp-deploy.sh status".
#
#   AWS_PROFILE=claude-ro scripts/status.sh     (or: make status)
set -euo pipefail
cd "$(dirname "$0")/.."

: "${AWS_PROFILE:?Set AWS_PROFILE, for example: AWS_PROFILE=claude-ro scripts/status.sh}"

tf_output() { terraform -chdir=infra output -raw "$1"; }

cluster=$(tf_output cluster)
zone_id=$(tf_output zone_id)
ftp_name=$(tf_output ftp_dns_name)

echo "DNS weights for $ftp_name"
aws route53 list-resource-record-sets --hosted-zone-id "$zone_id" \
  --query "ResourceRecordSets[?Type=='CNAME'].[SetIdentifier,Weight,ResourceRecords[0].Value]" \
  --output text |
  while read -r colour weight target; do
    printf '  %-6s weight %-4s -> %s\n' "$colour" "$weight" "$target"
  done

echo
echo "ECS services"
aws ecs describe-services --cluster "$cluster" --services "$cluster-green" "$cluster-blue" \
  --query 'services[].[serviceName,desiredCount,runningCount,taskDefinition]' --output text |
  while read -r name desired running task_def; do
    image=$(aws ecs describe-task-definition --task-definition "$task_def" \
      --query 'taskDefinition.containerDefinitions[0].image' --output text)
    printf '  %-13s desired %s  running %s  image %s\n' "$name" "$desired" "$running" "${image##*/}"
  done

echo
# The schedule is added in a later step than the services, so it may not exist yet.
if sync_task=$(aws scheduler get-schedule --name "$cluster-sync" \
     --query 'Target.EcsParameters.TaskDefinitionArn' --output text 2>/dev/null); then
  echo "Sync job runs from: ${sync_task##*/}"
else
  echo "Sync job: not created yet"
fi
