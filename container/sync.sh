#!/bin/bash
# The job that runs only on the PRIMARY ftp server in production
# (backup_and_transfer.sh under cron). It moves every file in the FTP home
# directories on the shared disk to S3:
#
#   /srv/ftp/tam1/report.csv  ->  s3://<bucket>/tam1/report.csv
#
# EventBridge Scheduler starts it on a timer, from the live colour's image.
set -euo pipefail

: "${SYNC_BUCKET:?SYNC_BUCKET is not set}"
: "${FTP_COLOUR:=none}"
: "${FTP_VERSION:=dev}"
: "${FTP_HOME_ROOT:=/srv/ftp}"
: "${SYNC_MIN_AGE_SECONDS:=60}"        # leave newer files alone: they may still be uploading

echo "sync: start colour=${FTP_COLOUR} version=${FTP_VERSION} bucket=${SYNC_BUCKET}"

# Only one run at a time. The lock file is on the shared disk, so it is seen
# by every container. If the previous run is still going, this one gives up.
exec 9>"$FTP_HOME_ROOT/.sync.lock"
if ! flock --nonblock 9; then
  echo "sync: another run holds the lock, nothing to do"
  exit 0
fi

moved=0
failed=0
for home in "$FTP_HOME_ROOT"/*/; do
  [[ -d "$home" ]] || continue
  account=$(basename "$home")

  # -print0 and read -d '' cope with spaces and newlines in file names.
  while IFS= read -r -d '' file; do
    key="$account/${file#"$home"}"
    # "aws s3 mv" uploads the file, then deletes the local copy only if the
    # upload succeeded.
    if aws s3 mv --only-show-errors "$file" "s3://$SYNC_BUCKET/$key"; then
      echo "sync: moved $key"
      moved=$((moved + 1))
    else
      echo "sync: FAILED $key"
      failed=$((failed + 1))
    fi
  done < <(find "$home" -type f ! -newermt "$SYNC_MIN_AGE_SECONDS seconds ago" -print0)
done

echo "sync: done moved=${moved} failed=${failed}"
[[ "$failed" -eq 0 ]]
