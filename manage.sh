#!/usr/bin/env bash
# =====================================================================
#  Research Computing Portal 1.3 -- everyday administration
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
  admin list|add|remove <username>...    Who may open the Administration page in the portal (staff only)
  quota [show]                           Storage use against quotas (measured hourly)
  quota set <username|project> <GB>      A different quota for one person or project (0 = none)
  quota measure                          Measure now (e.g. after someone deleted files)
  report                                 Refresh the Administration page now
  monitoring on|off                      Usage dashboards (Grafana) at https://<host>/grafana/
  requests [list]                        Account requests from the /register page (SELF_REGISTRATION=on)
  requests approve|reject <ref>... [--reason "..."]
                                         Make the accounts (password by e-mail, or a slip in out/) or say no
  software [list]                        Software modules people can load ("module avail")
  software catalogue                     Programs that can be added on demand: QGIS, Octave, ParaView, gnuplot
  software add <name> [version]          Install one into /software: a module, a Desktop menu entry and its own tile
  software remove <name>                 Remove it again
  software link matlab|stata|spss <program> [version]
                                         Give licensed software installed under /software its own tile
  software shell                         A root shell on the compute node in /software, to install software
  software spack <spack arguments>       Build and install software with Spack into /software, with modules
                                         (e.g. software spack install gromacs; software spack find)
  containers on|off                      Apptainer containers in jobs and sessions (read the guide first;
                                         restarts the compute node)
  demo [remove]                          Sample accounts with the passwords printed in the docs (test installs only)
  limits                                 Limits per person, partitions and current fair shares
  usage [days]                           CPU hours per account and person (default 30 days)
  jobs                                   Jobs running and waiting
  node list                              Compute servers
  node add <nodeN> <address> --cpus N --memory-gb N [--gpus N]
                                         Add a compute server (node2, node3 ...) and make its set-up folder
  node kit <nodeN>                       Make the set-up folder again (nodes/<nodeN>: copy it to that server)
  node remove <nodeN>                    Take a compute server out of the scheduler
  node resume [nodeN]                    Put a compute server back in service after a problem (default node1)
  mail-test <e-mail>                     Send a test e-mail with the SMTP settings from .env
  setup                                  Apply changed settings from .env without stopping sessions and jobs
                                         (limits, quotas, names, sign-in, e-mail; see docs, "Changing settings")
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
  local demo over
  demo=$($DC exec -T controller python3 -c 'import json; print(sum(1 for d in json.load(open("/accounts/users.json")).values() if d.get("demo")))' 2>/dev/null || echo 0)
  if [ "${demo:-0}" != 0 ]; then
    case "$(envval PORTAL_HOST)" in
      localhost|127.0.0.1|*.test|*.local|*.localhost) ok "Test install with $demo sample account(s) from the docs" ;;
      *) bad "$demo sample account(s) with published passwords -- remove them before real use: ./manage.sh demo remove" ;;
    esac
  fi
  over=$($DC exec -T controller cat /run/rp-over-quota 2>/dev/null | tr '\n' ' ' || true)
  [ -z "$over" ] && ok "Storage: nobody is blocked by a quota" || bad "Over quota, new jobs refused: $over(./manage.sh quota)"
  if running node1; then
    if $DC exec -T node1 test -e /run/rp-apptainer-off; then
      if [ "$(envval APPTAINER)" = on ]; then bad "Containers: $($DC exec -T node1 cat /run/rp-apptainer-off)"
      else ok "Containers (Apptainer): off  (./manage.sh containers on)"; fi
    else ok "Containers (Apptainer): available"; fi
    ok "Software modules: $($DC exec -T node1 sh -c 'ls /software/modulefiles 2>/dev/null | wc -l' | tr -d ' ') in /software, plus the built-in Python and R"
  fi
  if [ -n "$(envval CAMPUS_AI_URL)" ]; then ok "Jupyter AI: $(envval CAMPUS_AI_URL) (model $(envval CAMPUS_AI_MODEL))"
  else ok "Jupyter AI: off (CAMPUS_AI_URL in .env)"; fi
  if [ "$(envval SELF_REGISTRATION)" = on ] && running controller; then
    local w; w=$($DC exec -T controller sh -c 'ls /accounts/requests/*.json 2>/dev/null | wc -l' | tr -d ' ')
    [ "${w:-0}" = 0 ] && ok "Account requests: open, none waiting" || bad "Account requests: $w waiting (./manage.sh requests)"
  fi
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

# restarting the main server stops the sessions and jobs running on it (node1): say so and ask first
confirm_running_jobs() {
  running controller || return 0
  local n; n=$($DC exec -T controller squeue -h -t running -w node1 2>/dev/null | wc -l | tr -d ' ')
  [ "${n:-0}" -gt 0 ] || return 0
  echo "  $n session(s)/job(s) are running on this server; they will be stopped (./manage.sh jobs lists them)."
  [ "${CONFIRM:-}" = yes ] && return 0
  [ -t 0 ] || { echo "  Not confirmed. To go ahead without asking: CONFIRM=yes ./manage.sh $CMD"; exit 1; }
  read -r -p "  Continue? (y/N) " a; [ "$a" = y ] || [ "$a" = Y ] || exit 1
}

# set KEY=value in .env (adds the line if missing)
setenv() {
  local k=$1 v=$2 esc
  esc=$(printf '%s' "$v" | sed 's/[&|\\]/\\&/g')
  if grep -q "^$k=" .env; then sed -i.bak "s|^$k=.*|$k=$esc|" .env && rm -f .env.bak; else printf '%s=%s\n' "$k" "$v" >> .env; fi
}

# the folder an extra compute server needs: compose files, settings and the scheduler's shared key
node_kit() {
  local n=$1 d="nodes/$1" ctl
  ctl=$(envval CONTROLLER_ADDRESS); [ -n "$ctl" ] || ctl=$(envval PORTAL_HOST)
  mkdir -p "$d"; chmod 700 "$d"
  cp docker-compose.node.yml docker-compose.node-gpu.yml docker-compose.node-apptainer.yml "$d/"
  $DC exec -T controller cat /etc/munge/munge.key > "$d/munge.key"; chmod 600 "$d/munge.key"
  {
    echo "# Research Computing Portal: settings for compute server $n"
    echo "NODE_NAME=$n"
    echo "# the main server's address, as this compute server reaches it"
    echo "CONTROLLER_ADDRESS=$ctl"
    echo "# the same shared folders as the main server (HOME_PATH, PROJECTS_PATH, ACCOUNTS_PATH in its .env)"
    echo "HOME_PATH=$(envval HOME_PATH)"
    echo "PROJECTS_PATH=$(envval PROJECTS_PATH)"
    echo "ACCOUNTS_PATH=$(envval ACCOUNTS_PATH)"
    echo "SOFTWARE_PATH=$(envval SOFTWARE_PATH)"
    echo "APPTAINER=$(envval APPTAINER)"
    echo "SCRATCH_DIR="
    echo "SCRATCH_MAX_DAYS=$(envval SCRATCH_MAX_DAYS)"
    echo "PORTAL_VERSION=$(envval PORTAL_VERSION)"
  } > "$d/node.env"
  ok "Set-up folder for $n: $(pwd)/$d"
  echo "    It holds the scheduler's key: copy it securely (e.g. scp -r), then delete it here. On $n:"
  local extra=""; [ "$(envval APPTAINER)" = on ] && extra=" -f docker-compose.node-apptainer.yml"
  echo "    cd $n && sudo docker compose -f docker-compose.node.yml$extra --env-file node.env up -d"
  echo "    (with NVIDIA GPUs add: -f docker-compose.node-gpu.yml)"
  [ -n "$(envval HOME_PATH)" ] || bad "HOME_PATH is empty: extra servers need shared storage (docs/ADMIN-GUIDE.md)"
  [ -n "$(envval SOFTWARE_PATH)" ] || bad "SOFTWARE_PATH is empty: software installed in /software will exist only on node1"
  case "$(envval SLURM_BIND)" in ""|127.0.0.1) bad "SLURM_BIND is 127.0.0.1: compute servers cannot reach the scheduler yet" ;; esac
  return 0
}

restart_scheduler() {
  $DC restart controller >/dev/null && ok "Scheduler restarted with the new list of compute servers"
  for s in portal node1; do running "$s" && $DC exec -T "$s" /usr/local/sbin/rp-sync-accounts || true; done
}

SPACK_VERSION=v1.2.2
# Spack in /software/spack: builds software from source into /software, with a module for each package
spack_ready() {
  $DC exec -T node1 bash -c "set -e
    if [ ! -x /software/spack/bin/spack ]; then
      echo 'Getting Spack $SPACK_VERSION into /software/spack (once) ...'
      git clone -q -c feature.manyFiles=true --depth 1 -b $SPACK_VERSION https://github.com/spack/spack.git /software/spack
    fi
    mkdir -p /software/spack/etc/spack /software/modulefiles
    cat > /software/spack/etc/spack/config.yaml <<'Y'
config:
  install_tree:
    root: /software/spack/opt
  build_stage: [/scratch/.spack-stage]
  source_cache: /software/spack/cache
Y
    cat > /software/spack/etc/spack/modules.yaml <<'Y'
modules:
  default:
    roots:
      tcl: /software/modulefiles
    arch_folder: false
    enable: [tcl]
    tcl:
      hash_length: 0
      hide_implicits: true
      projections:
        all: '{name}/{version}'
Y"
}

cmd_software() {
  case "${1:-list}" in
    list) $DC exec -T -u nobody node1 bash -lc 'module --terse avail 2>&1 | grep -v "^/.*:$" | sed "s/^/  /"; echo; echo "  Load with: module load <name>/<version>   (people see the same list)"' ;;
    shell) echo "Root shell on the compute node, in /software. Install software under /software/<name>/<version> and"
      echo "write a module file in /software/modulefiles/<name>/<version>.lua (docs/ADMIN-GUIDE.md, \"Software\"). exit to leave."
      $DC exec -w /software node1 bash ;;
    spack) shift; spack_ready
      $DC exec -T node1 bash -c 'cd /software && /software/spack/bin/spack "$@"' spack "$@"
      case "${1:-}" in install|uninstall|rm|remove)
        $DC exec -T node1 /software/spack/bin/spack module tcl refresh -y >/dev/null && ok "Modules updated (./manage.sh software)"
        $DC exec -T node1 sh -c '/usr/share/lmod/lmod/libexec/spider -o spider-json /software/modulefiles:/opt/rp/modulefiles > /software/.rp-modules/campus.json' 2>/dev/null || true ;;
      esac ;;
    catalogue) $DC exec -T node1 rp-app catalogue
      echo; echo "  Add one with: ./manage.sh software add <name>   (installed once into /software, every compute server sees it)" ;;
    add|remove|link) [ -n "${2:-}" ] || { echo "Usage: ./manage.sh software $1 <name> [version]   (names: ./manage.sh software catalogue)"; exit 1; }
      $DC exec -T node1 rp-app "$@" ;;
    *) echo "Usage: ./manage.sh software [list] | catalogue | add <name> [version] | link <name> <program> [version] | remove <name> | shell | spack <arguments>"; exit 1 ;;
  esac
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
  if running grafana; then $DC exec -T grafana tar czf - -C /var/lib grafana > "$dest/grafana.tar.gz"; fi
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
  if [ -f "$src/grafana.tar.gz" ] && running grafana; then
    $DC exec -T grafana sh -c 'tar xzf - -C /var/lib' < "$src/grafana.tar.gz" && $DC restart grafana >/dev/null
  fi
  ok "Restored. Check with: ./manage.sh status (give it a minute to start)"
}

[ -f .env ] || { echo "No .env here. Run install.sh first (or copy .env.example to .env and edit it)."; exit 1; }
CMD=${1:-}
case "${1:-}" in
  status) cmd_status ;;
  add-users) need_up; cmd_add_users "${2:-}" "${3:-}" ;;
  add-user) need_up; shift; rp add-user "$@"; cmd_sync ;;
  reset-password) need_up; shift; rp reset-password "$@"; cmd_sync ;;
  remove-user) need_up; shift; rp remove-user "$@"; cmd_sync ;;
  list-users) need_up; shift; rp list "$@" ;;
  project) need_up; shift; rp project "$@"; for s in portal node1; do running "$s" && $DC exec -T "$s" /usr/local/sbin/rp-sync-accounts || true; done ;;
  admin) need_up; shift; rp admin "${@:-list}"; cmd_sync ;;
  quota) need_up; case "${2:-show}" in
      measure) rp measure ;;
      *) shift; rp quota "${@:-show}" ;;
    esac ;;
  report) need_up; rp report ;;
  demo) need_up; shift; rp demo "$@"; cmd_sync ;;
  monitoring) case "${2:-}" in
      on)
        [ -n "$(envval GRAFANA_ADMIN_PASSWORD)" ] || setenv GRAFANA_ADMIN_PASSWORD "$(openssl rand -base64 18 | tr -dc 'A-Za-z0-9' | cut -c1-20)"
        setenv GRAFANA on; setenv COMPOSE_PROFILES monitoring
        $DC up -d grafana controller >/dev/null && $DC restart caddy >/dev/null
        ok "Usage dashboards: https://$(envval PORTAL_HOST)/grafana/  user: admin  password: $(envval GRAFANA_ADMIN_PASSWORD)"
        echo "    (the password is GRAFANA_ADMIN_PASSWORD in .env; change it there and in Grafana's profile page)" ;;
      off) setenv GRAFANA off; setenv COMPOSE_PROFILES ""; $DC stop grafana >/dev/null 2>&1 || true
        $DC rm -f grafana >/dev/null 2>&1 || true; $DC up -d controller >/dev/null; ok "Usage dashboards switched off" ;;
      *) echo "Usage: ./manage.sh monitoring on|off"; exit 1 ;;
    esac ;;
  requests) need_up; shift
    $DC exec -T -e RP_ADMIN="${SUDO_USER:-${USER:-administrator}}" controller rp requests "${@:-list}"
    case "${1:-}" in approve) cmd_sync ;; esac ;;
  software) need_up; shift; cmd_software "$@" ;;
  containers) case "${2:-}" in
      on|off)
        CMD="containers $2"; confirm_running_jobs
        setenv APPTAINER "$2"
        files=$(envval COMPOSE_FILE); [ -n "$files" ] || files=docker-compose.yml
        files=$(printf '%s' "$files" | tr ':' '\n' | grep -vx 'docker-compose.apptainer.yml' | paste -sd: -)
        [ "$2" = on ] && files="$files:docker-compose.apptainer.yml"
        setenv COMPOSE_FILE "$files"; export COMPOSE_FILE="$files"
        $DC up -d node1 2>&1 | grep -E "Recreate|Started" | sed 's/^/  /' || true
        $DC up -d controller >/dev/null 2>&1 || true     # so the Administration page shows the new setting
        for _ in $(seq 1 30); do $DC exec -T node1 test -e /run/munge/munge.socket.2 2>/dev/null && break; sleep 2; done
        sleep 2
        if [ "$2" = off ]; then ok "Containers switched off"
        elif $DC exec -T node1 test -e /run/rp-apptainer-off; then bad "Containers: $($DC exec -T node1 cat /run/rp-apptainer-off)"; exit 1
        else ok "Containers switched on: apptainer works in sessions and jobs (try: apptainer exec docker://alpine cat /etc/os-release)"; fi ;;
      *) echo "Usage: ./manage.sh containers on|off   (read \"Containers\" in docs/ADMIN-GUIDE.md first)"; exit 1 ;;
    esac ;;
  limits) need_up; rp limits ;;
  usage) need_up; rp usage --days "${2:-30}" ;;
  jobs) need_up; $DC exec -T controller squeue -o '%.8i %.12P %.28j %.18u %.9T %.10M %.10l %R' ;;
  node) need_up; case "${2:-}" in
      list) rp node list; echo; $DC exec -T controller sinfo -N -o '%.8N %.12P %.6t %.5c %.8m %E' ;;
      add) shift 2; rp node add "$@" && node_kit "$1" && restart_scheduler ;;
      kit) node_kit "${3:?Usage: ./manage.sh node kit nodeN}" ;;
      remove) rp node remove "${3:?Usage: ./manage.sh node remove nodeN}" && restart_scheduler ;;
      resume) n=${3:-node1}; $DC exec -T controller scontrol update nodename="$n" state=resume && ok "$n is back in service" ;;
      *) echo "Usage: ./manage.sh node list | add | kit | remove | resume"; exit 1 ;;
    esac ;;
  mail-test) need_up; to=${2:?Usage: ./manage.sh mail-test <e-mail>}
    if $DC exec -T controller /usr/local/sbin/rp-mail --test "$to"; then ok "Test e-mail sent to $to"
    else bad "Sending failed: check SMTP_* in .env, then ./manage.sh restart"; exit 1; fi ;;
  setup) need_up
    # apply .env without touching the compute server: recreate the controller and portal if their settings changed
    # (queued and running jobs and sessions are kept), reload the scheduler, re-apply limits and sign-in
    $DC up -d controller portal 2>&1 | grep -v "jobs of project" | grep -E "Recreate|Started" | sed 's/^/  /' || true
    until [ "$($DC ps controller --format '{{.Health}}')" = healthy ]; do sleep 2; done
    $DC restart portal >/dev/null 2>&1 || true     # the portal reads branding/ and the welcome text at start
    $DC exec -T controller scontrol reconfigure >/dev/null 2>&1 || true
    rp setup; cmd_sync; ok "Settings applied (sessions and jobs kept running)" ;;
  sync) need_up; cmd_sync ;;
  logs) if [ -n "${2:-}" ]; then $DC logs --tail 60 "$2"; else $DC logs --tail 20; fi ;;
  backup) cmd_backup "${2:-}" ;;
  restore) cmd_restore "${2:-}" ;;
  start) $DC up -d --remove-orphans && $DC restart caddy >/dev/null 2>&1 && ok "Started (the portal is ready in about a minute)" ;;
  update) confirm_running_jobs; $DC pull --ignore-pull-failures && $DC up -d --remove-orphans && $DC restart caddy >/dev/null 2>&1 && ok "Updated. Check with: ./manage.sh status" ;;
  stop) $DC stop ;;
  restart) confirm_running_jobs; $DC up -d --remove-orphans && $DC restart && ok "Restarted (settings from .env applied)" ;;
  uninstall)
    if [ "${2:-}" = --purge ]; then a=${CONFIRM:-}; [ -n "$a" ] || read -r -p "This DELETES all accounts, home and project folders and the usage history. Type DELETE: " a < /dev/tty
      [ "$a" = DELETE ] || { echo "Cancelled."; exit 1; }; $DC down -v
    else $DC down; echo "Stopped and removed the containers. Your data volumes are kept (use --purge to delete them)."; fi ;;
  *) usage ;;
esac
