#!/bin/bash
# FTP client used to test the deployment from inside the VPC.
# Logs in as the test account, uploads a file, lists the home directory.
# Exits non-zero if the login, the upload or the listing fails.
set -euo pipefail

: "${FTP_HOST:?FTP_HOST is not set}"
: "${FTP_USER:=tam1}"
: "${FTP_PASSWORD:?FTP_PASSWORD is not set}"

# Run curl against the server and print only the server's status replies.
# curl -v prints the whole conversation. The password is in a "> PASS" line,
# so only "< ..." lines (what the server said) are kept and nothing secret
# reaches the log. Returns curl's exit code.
ftp() {
  local out rc=0
  out=$(curl --silent --show-error --verbose --connect-timeout 10 \
             --user "$FTP_USER:$FTP_PASSWORD" "$@" 2>&1 >/dev/null) || rc=$?
  grep -E '^(< (220-|226|230|530)|curl:)' <<<"$out" || true
  return "$rc"
}

echo "== 1. What does $FTP_HOST resolve to?"
dig +noall +answer "$FTP_HOST" || true

echo "== 2. Who answers? (4 connections)"
for _ in 1 2 3 4; do
  ftp --list-only "ftp://$FTP_HOST/" | grep -E '^< 220-' || echo "no banner"
done

file="smoke-$(date -u +%Y%m%dT%H%M%SZ).txt"
echo "uploaded through $FTP_HOST" > "/tmp/$file"

echo "== 3. Log in as $FTP_USER and upload $file"
ftp --upload-file "/tmp/$file" "ftp://$FTP_HOST/"

echo "== 4. Files in ${FTP_USER}'s home directory"
curl --silent --show-error --connect-timeout 10 \
     --user "$FTP_USER:$FTP_PASSWORD" --list-only "ftp://$FTP_HOST/"

echo "== smoke test PASSED"
