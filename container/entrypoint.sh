#!/bin/bash
# Container start-up script. Docker runs this with the image's CMD (or the
# task definition's "command") as its arguments.
set -euo pipefail

MODE="${1:-server}"

case "$MODE" in
  sync)       exec /usr/local/bin/sync.sh ;;
  smoke-test) exec /usr/local/bin/smoke-test.sh ;;
  server)     ;;                       # carry on below
  *)          exec "$@" ;;             # anything else: run it as a command
esac

# ---- server mode ---------------------------------------------------------

: "${FTP_USER:=tam1}"                  # the test account
: "${FTP_UID:=2001}"                   # fixed, so files on the shared disk have the same owner in every container
: "${FTP_HOME_ROOT:=/srv/ftp}"         # where the shared disk (EFS) is mounted
: "${FTP_COLOUR:=none}"                # green or blue, set by Terraform
: "${FTP_VERSION:=dev}"                # baked into the image at build time

if [[ -z "${FTP_PASSWORD:-}" ]]; then
  echo "entrypoint: FTP_PASSWORD is not set" >&2
  exit 1
fi

# In production the accounts are synced from a database by
# sync_linux_accounts.sh. Here there is one account, created at start-up.
# rbash is the same restricted shell production gives FTP-only users.
home="$FTP_HOME_ROOT/$FTP_USER"
if ! id "$FTP_USER" >/dev/null 2>&1; then
  useradd --uid "$FTP_UID" --home-dir "$home" --no-create-home --shell /bin/rbash "$FTP_USER"
fi
echo "$FTP_USER:$FTP_PASSWORD" | chpasswd
mkdir -p "$home"
chown "$FTP_USER:$FTP_USER" "$home"
grep -qx /bin/rbash /etc/shells || echo /bin/rbash >> /etc/shells

# The banner is the first thing a client sees, so it says who answered.
cat > /etc/vsftpd.banner <<BANNER
ftplab colour=${FTP_COLOUR} version=${FTP_VERSION} container=$(hostname)
BANNER

# vsftpd writes to log files. Containers are expected to log to stdout, so
# copy the files there. ECS then ships stdout to CloudWatch Logs.
mkdir -p /var/run/vsftpd/empty
touch /var/log/vsftpd.log /var/log/xferlog
tail -q -n 0 -F /var/log/vsftpd.log /var/log/xferlog &

echo "entrypoint: starting vsftpd colour=${FTP_COLOUR} version=${FTP_VERSION} user=${FTP_USER}"
exec /usr/sbin/vsftpd /etc/vsftpd.conf
