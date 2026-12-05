#!/usr/bin/env bash
# =====================================================================
#  Research Computing Portal 1.0 -- everyday administration
#  Packaged by Robert Bakyayita · MIT License
#  Run from the install folder (default /opt/research-portal):  sudo ./manage.sh <command>
# =====================================================================
set -euo pipefail
cd "$(dirname "$0")"
DC="docker compose"
KEEP_BACKUPS=${KEEP_BACKUPS:-7}

bold() { printf '\033[1m%s\033[0m\n' "$*"; }
ok()   { printf '  \033[32m✔\033[0m %s\n' "$*"; }
bad()  { printf '  \033[31m✘\033[0m %s\n' "$*"; }
# a value from .env, without quotes or a trailing comment
envval() { grep "^$1=" .env 2>/dev/null | head -1 | cut -d= -f2- | sed -E 's/[[:space:]]+#.*$//; s/^"(.*)"$/\1/' || true; }

usage() {
  cat <<EOF
Research Computing Portal -- manage.sh

  status                                 Is everything running? Scheduler, compute node, accounts, backups
  add-users student|staff <file>         Accounts from a list: one "ID" or "ID, Full Name" per line.
                                         Passwords and printable slips are saved in out/ (delete after use)
  add-user student|staff <ID> ["Name"]   One account
  reset-password <username>...           New passwords (slips in out/)
  remove-user <username>... [--delete-files]
                                         Remove accounts; running jobs are stopped, home folders are kept
                                         unless --delete-files
  list-users [--role student|staff]      All accounts
  project list                           Research projects: a shared folder /projects/<name> and a Slurm
  project create <name> --owner <user> [--title "..."] [--shares N]
  project add|remove <name> <user>...    account with its own fair share
  project shares <name> <N>
  project delete <name> [--force]
  limits                                 Limits per person, partitions and current fair shares
  usage [days]                           CPU hours per account and person (default 30 days)
  jobs                                   Jobs running and waiting
  node resume                            Put the compute node back in service after a problem
  setup                                  Re-apply limits from .env, accounts and the sign-in settings
  sync                                   Make new accounts and passwords active everywhere right away
  logs [service]                         Recent messages (portal, controller, node1, dex, caddy, db)
  backup [--without-home] | restore <folder>
  update | start | stop | restart | uninstall [--purge]

For scripts, confirm without typing:  CONFIRM=RESTORE ./manage.sh restore <folder>
Nightly backup at 02:30 (sudo crontab -e):  30 2 * * * cd $(pwd) && ./manage.sh backup >> backups/backup.log 2>&1
EOF
}

running() { [ "$($DC ps "$1" --format '{{.State}}' 2>/dev/null)" = running ]; }
need_up() { running controller || { echo "The portal is not running. Start it: sudo ./manage.sh start"; exit 1; }; }
rp() { $DC exec -T controller rp "$@"; }

# accounts are picked up by every container within 15 seconds; this makes them active now, and restarts the
# sign-in service so new passwords work
cmd_sync() {
  for s in portal node1; do running "$s" && $DC exec -T "$s" /usr/local/sbin/rp-sync-accounts || true; done
  $DC restart dex >/dev/null 2>&1 && ok "Accounts and passwords are active"
}

cmd_status() {
  bold "Research Computing Portal status  ($(envval INSTITUTION_NAME))"
  for s in caddy portal dex controller node1 db; do
    if running "$s"; then
      h=$($DC ps "$s" --format '{{.Health}}' 2>/dev/null)
      ok "$s running${h:+ ($h)}"
    else bad "$s is not running"; fi
  done
  ok "Address: https://$(envval PORTAL_HOST)"
  if [ -n "$(envval SSO_ISSUER)" ]; then ok "Sign-in: university single sign-on$([ "$(envval LOCAL_PASSWORDS)" = false ] || echo ' and account-slip passwords')"
  else ok "Sign-in: account-slip passwords"; fi
  if running controller; then
    local state; state=$($DC exec -T controller sinfo -h -n node1 -o '%T' 2>/dev/null | head -1)
    case "$state" in
      idle|mixed|allocated|completing) ok "Compute node: $state ($($DC exec -T controller sinfo -h -n node1 -o '%C' | awk -F/ '{print $1 " of " $4 " CPUs in use"}'))" ;;
      "") bad "Compute node: no answer from the scheduler" ;;
      *) bad "Compute node: $state  (after fixing the cause: sudo ./manage.sh node resume)" ;;
    esac
    ok "Jobs: $($DC exec -T controller squeue -h -t running | wc -l | tr -d ' ') running, $($DC exec -T controller squeue -h -t pending | wc -l | tr -d ' ') waiting"
    ok "Accounts: $($DC exec -T controller sh -c 'grep -c . /accounts/passwd 2>/dev/null || echo 0') ($(rp project list 2>/dev/null | grep -c 'shares=' || true) projects)"
  fi
  if command -v free >/dev/null 2>&1; then ok "Memory: $(free -h | awk '/^Mem:/ {print $3 " used of " $2}')"; fi
  ok "Disk: $(df -h . | awk 'NR==2 {print $4 " free"}')"
  local slips; slips=$(ls out/*.csv 2>/dev/null | wc -l | tr -d ' ')
  [ "$slips" = 0 ] || bad "$slips password file(s) in out/ -- delete them once the slips are handed out"
  local last; last=$(ls -1d backups/20* 2>/dev/null | sort | tail -1 || true)
  [ -n "$last" ] && ok "Last backup: ${last#backups/}" || bad "No backup yet (sudo ./manage.sh backup)"
}

cmd_add_users() {
  local role=${1:-} file=${2:-}
  case "$role" in student|staff) ;; *) echo "Usage: ./manage.sh add-users student|staff <file>"; exit 1 ;; esac
  [ -f "$file" ] || { echo "No such file: $file"; exit 1; }
  rp add-users "$role" - < "$file"
  cmd_sync
}

cmd_backup() {
  need_up
  local dest; dest="backups/$(date +%Y-%m-%d_%H%M)"; mkdir -p "$dest"; chmod 700 backups "$dest"
  bold "Backing up to $dest"
  local what="accounts projects etc/munge"
  [ "${1:-}" = --without-home ] || what="$what home"
  # shellcheck disable=SC2086
  $DC exec -T controller tar czf - -C / $what > "$dest/files.tar.gz"
  $DC exec -T db sh -c 'mariadb-dump --single-transaction -u slurm -p"$MARIADB_PASSWORD" slurm_acct_db' | gzip > "$dest/accounting.sql.gz"
  cp .env "$dest/env.backup"
  [ -d branding ] && cp -r branding "$dest/branding"
  chmod -R go-rwx "$dest"
  ok "Saved: $(du -sh "$dest" | cut -f1)  (accounts, passwords, $([ "${1:-}" = --without-home ] && echo 'project folders' || echo 'home and project folders'), usage history, settings)"
  ls -1d backups/20* 2>/dev/null | sort | awk -v k="$KEEP_BACKUPS" '{a[NR]=$0} END {for (i=1; i<=NR-k; i++) print a[i]}' | while read -r o; do rm -rf "$o"; done || true
  echo "  Copy the backups/ folder to another machine regularly. /scratch is never backed up."
}

cmd_restore() {
  local src=${1:-}; [ -f "$src/files.tar.gz" ] || { echo "Usage: ./manage.sh restore backups/<date>"; exit 1; }
  bold "Restore $src -- this REPLACES accounts, passwords, folders in the backup and the usage history."
  local a=${CONFIRM:-}; [ -n "$a" ] || read -r -p "Type RESTORE to continue: " a < /dev/tty; [ "$a" = RESTORE ] || { echo "Cancelled."; exit 1; }
  need_up
  $DC stop portal node1 dex >/dev/null 2>&1
  $DC exec -T controller tar xzf - -C / < "$src/files.tar.gz"
  # the scheduler's accounting service holds the database: stop it while the usage history is loaded
  $DC stop controller >/dev/null 2>&1
  if [ -f "$src/accounting.sql.gz" ]; then
    gunzip -c "$src/accounting.sql.gz" | $DC exec -T db sh -c 'mariadb -u slurm -p"$MARIADB_PASSWORD" slurm_acct_db'
  fi
  $DC up -d >/dev/null 2>&1
  ok "Restored. Check with: ./manage.sh status (give it a minute to start)"
}

[ -f .env ] || { echo "No .env here. Run install.sh first (or copy .env.example to .env and edit it)."; exit 1; }
case "${1:-}" in
  status) cmd_status ;;
  add-users) need_up; cmd_add_users "${2:-}" "${3:-}" ;;
  add-user) need_up; shift; rp add-user "$@"; cmd_sync ;;
  reset-password) need_up; shift; rp reset-password "$@"; cmd_sync ;;
  remove-user) need_up; shift; rp remove-user "$@"; cmd_sync ;;
  list-users) need_up; shift; rp list "$@" ;;
  project) need_up; shift; rp project "$@"; for s in portal node1; do running "$s" && $DC exec -T "$s" /usr/local/sbin/rp-sync-accounts || true; done ;;
  limits) need_up; rp limits ;;
  usage) need_up; rp usage --days "${2:-30}" ;;
  jobs) need_up; $DC exec -T controller squeue -o '%.8i %.12P %.28j %.18u %.9T %.10M %.10l %R' ;;
  node) need_up; case "${2:-}" in
      resume) $DC exec -T controller scontrol update nodename=node1 state=resume && ok "node1 is back in service" ;;
      *) echo "Usage: ./manage.sh node resume"; exit 1 ;;
    esac ;;
  setup) need_up; rp setup; cmd_sync ;;
  sync) need_up; cmd_sync ;;
  logs) if [ -n "${2:-}" ]; then $DC logs --tail 60 "$2"; else $DC logs --tail 20; fi ;;
  backup) cmd_backup "${2:-}" ;;
  restore) cmd_restore "${2:-}" ;;
  start) $DC up -d --remove-orphans && $DC restart caddy >/dev/null 2>&1 && ok "Started (the portal is ready in about a minute)" ;;
  update) $DC pull --ignore-pull-failures && $DC up -d --remove-orphans && $DC restart caddy >/dev/null 2>&1 && ok "Updated. Check with: ./manage.sh status" ;;
  stop) $DC stop ;;
  restart) $DC up -d --remove-orphans && $DC restart && ok "Restarted (settings from .env applied)" ;;
  uninstall)
    if [ "${2:-}" = --purge ]; then a=${CONFIRM:-}; [ -n "$a" ] || read -r -p "This DELETES all accounts, home and project folders and the usage history. Type DELETE: " a < /dev/tty
      [ "$a" = DELETE ] || { echo "Cancelled."; exit 1; }; $DC down -v
    else $DC down; echo "Stopped and removed the containers. Your data volumes are kept (use --purge to delete them)."; fi ;;
  *) usage ;;
esac
