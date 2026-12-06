#!/usr/bin/env bash
# =====================================================================
#  Research Computing Portal 1.3 -- installer
#  Packaged by Robert Bakyayita · MIT License
#
#  Interactive:   sudo bash install.sh
#  Unattended:    sudo bash install.sh --yes --name "Uganda Martyrs University, Nkozi" \
#                      --host research.umu.ac.ug --domain umu.ac.ug --admin gnamuli
#  Options:
#    --name    "<institution name>"  shown on the portal and on account slips
#    --host    <web address>         a DNS name pointing at this server (or "localhost" to try it out)
#    --domain  <e-mail domain>       people sign in as <ID>@<domain>
#    --admin   <ID>                  a first staff account for you, to try the portal (default: admin)
#    --contact "<help contact>"      shown when people need help
#    --tls     internal|<e-mail>     internal certificate (default) or Let's Encrypt with this e-mail
#    --demo                          also create the sample accounts from the docs (only with --host localhost)
# =====================================================================
set -euo pipefail
KIT_VERSION="1.3.0"
DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$DIR"

NAME=""; HOST=""; DOMAIN=""; ADMIN=""; CONTACT=""; TLS=""; ASSUME_YES=0; DEMO=0
while [ $# -gt 0 ]; do
  case "$1" in
    --yes|-y) ASSUME_YES=1; shift ;;
    --name) NAME=$2; shift 2 ;;
    --host) HOST=$2; shift 2 ;;
    --domain) DOMAIN=$2; shift 2 ;;
    --admin) ADMIN=$2; shift 2 ;;
    --contact) CONTACT=$2; shift 2 ;;
    --tls) TLS=$2; shift 2 ;;
    --demo) DEMO=1; shift ;;
    -h|--help) sed -n 2,19p "$0"; exit 0 ;;
    *) echo "Unknown option: $1 (see --help)"; exit 1 ;;
  esac
done

bold() { printf '\n\033[1m%s\033[0m\n' "$*"; }
ok()   { printf '  \033[32m✔\033[0m %s\n' "$*"; }
warn() { printf '  \033[33m!\033[0m %s\n' "$*"; }
die()  { printf '  \033[31m✘\033[0m %s\n' "$*"; exit 1; }
ask()  { local q=$1 def=${2:-}; if [ "$ASSUME_YES" = 1 ]; then REPLY=$def; return; fi
         read -r -p "  $q${def:+ [$def]}: " REPLY < /dev/tty; REPLY=${REPLY:-$def}; }
setenv() { local k=$1 v=$2; v=${v//\\/\\\\}; v=${v//|/\\|}; v=${v//&/\\&}; sed -i.bak "s|^$k=.*|$k=$v|" .env && rm -f .env.bak; }

bold "Research Computing Portal $KIT_VERSION installer (packaged by Robert Bakyayita)"

# ---------------------------------------------------------------- checks
bold "1. Checking this server"
# root on a server; on a laptop with Docker Desktop (or a member of the docker group) no root is needed
if [ "$(id -u)" != 0 ]; then
  docker info >/dev/null 2>&1 || die "Run as root:  sudo bash install.sh"
  ok "Running as $(id -un), who can use Docker"
fi
if ! command -v docker >/dev/null 2>&1; then
  warn "Docker is not installed."
  ask "Install Docker now with the official script? (y/n)" "y"
  [ "$REPLY" = y ] || die "Install Docker first: https://docs.docker.com/engine/install/"
  curl -fsSL https://get.docker.com | sh
fi
docker info >/dev/null 2>&1 || die "Docker is installed but not running. Start it:  sudo systemctl start docker"
docker compose version >/dev/null 2>&1 || die "The Docker Compose plugin is missing. Install the package 'docker-compose-plugin'."
ok "Docker $(docker version -f '{{.Server.Version}}') with Compose"

# what Docker can use (on a laptop: the Docker Desktop virtual machine)
MEM_GB=$(docker info --format '{{.MemTotal}}' 2>/dev/null | awk '{printf "%d", $1/1024/1024/1024}')
CPUS=$(docker info --format '{{.NCPU}}' 2>/dev/null || echo 1)
[ -n "$MEM_GB" ] && [ "$MEM_GB" -gt 0 ] || MEM_GB=$(awk '/MemTotal/ {printf "%d", $2/1024/1024}' /proc/meminfo 2>/dev/null || echo 0)
FREE_GB=$(df -Pk "$DIR" | awk 'NR==2 {printf "%d", $4/1024/1024}')
GPUS=0; GPU_NAME=""
if command -v nvidia-smi >/dev/null 2>&1; then
  GPUS=$(nvidia-smi -L 2>/dev/null | grep -c '^GPU' || true)
  GPU_NAME=$(nvidia-smi --query-gpu=name --format=csv,noheader 2>/dev/null | head -1)
fi
[ "$MEM_GB" -ge 16 ] && ok "Memory: ${MEM_GB} GB" || warn "Memory: ${MEM_GB} GB -- 16 GB or more is recommended (jobs share what is left after the system)."
[ "$CPUS" -ge 4 ] && ok "CPU cores: $CPUS" || warn "CPU cores: $CPUS -- 4 or more are recommended."
[ "$FREE_GB" -ge 40 ] && ok "Free disk: ${FREE_GB} GB" || warn "Free disk: ${FREE_GB} GB -- 40 GB or more is recommended (images about 8 GB, plus everyone's files)."
case "$(uname -m)" in
  x86_64) ok "Processor: x86_64 (JupyterLab, RStudio and VS Code)" ;;
  aarch64|arm64) ok "Processor: ARM (JupyterLab and VS Code; RStudio Server is only made for x86_64)" ;;
  *) die "Processor $(uname -m) is not supported (x86_64 or ARM64 needed)" ;;
esac
if [ "$GPUS" -gt 0 ]; then
  ok "NVIDIA GPUs: $GPUS x $GPU_NAME"
  docker info 2>/dev/null | grep -qi nvidia || warn "The NVIDIA Container Toolkit does not seem to be set up for Docker: https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/"
else
  ok "No NVIDIA GPU found (jobs use the CPUs; add GPUs later, see docs/ADMIN-GUIDE.md)"
fi
for p in 80 443; do
  if (ss -ltn 2>/dev/null || netstat -ltn 2>/dev/null) | grep -qE "[:.]$p\s"; then warn "Port $p is already in use. Free it, or set HTTP_PORT/HTTPS_PORT in .env."; fi
done

# ---------------------------------------------------------------- settings
bold "2. Your university"
if [ -f .env ]; then
  ok "Existing settings found in .env -- keeping them"
else
  [ -n "$NAME" ]    || { ask "University name" "Uganda Martyrs University, Nkozi"; NAME=$REPLY; }
  [ -n "$HOST" ]    || { ask "Web address of the portal (a DNS name for this server)" "research.umu.ac.ug"; HOST=$REPLY; }
  [ -n "$DOMAIN" ]  || { def=${HOST#*.}; [ "$HOST" = localhost ] && def="umu.ac.ug"; ask "E-mail domain people sign in with (<ID>@domain)" "$def"; DOMAIN=$REPLY; }
  [ -n "$CONTACT" ] || { ask "Help contact shown to users" "the ICT help desk"; CONTACT=$REPLY; }
  [ -n "$TLS" ]     || { ask "HTTPS certificate: 'internal', or an e-mail address for Let's Encrypt" "internal"; TLS=$REPLY; }
  [ -n "$ADMIN" ]   || { ask "Your own ID, for a first staff account to try the portal" "admin"; ADMIN=$REPLY; }
  [[ "$NAME$CONTACT" != *'"'* && "$NAME$CONTACT" != *'$'* ]] || die "Please don't use double quotes or \$ in the name or contact."
  [[ "$HOST" =~ ^[A-Za-z0-9.-]+(:[0-9]+)?$ ]] || die "The web address should look like research.umu.ac.ug"
  [[ "$DOMAIN" =~ ^[A-Za-z0-9.-]+$ ]] || die "The e-mail domain should look like umu.ac.ug"

  cp .env.example .env
  chmod 600 .env
  setenv INSTITUTION_NAME "\"$NAME\""
  setenv PORTAL_HOST "$HOST"
  setenv ACCOUNT_EMAIL_DOMAIN "$DOMAIN"
  setenv SUPPORT_CONTACT "\"$CONTACT\""
  setenv CADDY_TLS "$TLS"
  setenv DB_PASSWORD "$(openssl rand -hex 24)"
  setenv OIDC_CLIENT_SECRET "$(openssl rand -hex 32)"
  setenv OIDC_CRYPTO_PASSPHRASE "$(openssl rand -hex 32)"
  grep -q '^GRAFANA_ADMIN_PASSWORD=' .env && setenv GRAFANA_ADMIN_PASSWORD "$(openssl rand -hex 12)"
  if [ "$GPUS" -gt 0 ]; then
    setenv NODE_GPUS "$GPUS"
    echo "COMPOSE_FILE=docker-compose.yml:docker-compose.gpu.yml" >> .env
  fi
  ok "University: $NAME"
  ok "Address: https://$HOST"
  ok "Sign-in: <ID>@$DOMAIN"
  ok "Settings written to .env (readable by root only)"
fi
mkdir -p out backups branding && chmod 700 out backups

# ---------------------------------------------------------------- start
bold "3. Starting the portal (the first download is about 8 GB and can take a while)"
docker compose pull -q --ignore-pull-failures
docker compose up -d --remove-orphans
printf '  waiting for the scheduler'
for i in $(seq 1 90); do
  [ "$(docker compose ps controller --format '{{.Health}}' 2>/dev/null)" = healthy ] && break
  printf '.'; sleep 4
done
echo
[ "$(docker compose ps controller --format '{{.Health}}' 2>/dev/null)" = healthy ] || die "The scheduler did not start. See: sudo docker compose logs controller"
ok "Services started"

# ---------------------------------------------------------------- first account
if [ -n "$ADMIN" ]; then
  bold "4. Your first staff account"
  docker compose exec -T controller rp add-user staff "$ADMIN" "Portal administrator" >/dev/null
  admin_user=$(docker compose exec -T controller python3 -c 'import sys; sys.path.insert(0, "/usr/local/bin"); import importlib.machinery as m; print(m.SourceFileLoader("rp", "/usr/local/bin/rp").load_module().username_for(sys.argv[1]))' "$ADMIN" | tr -d '\r')
  docker compose exec -T controller rp admin add "$admin_user" >/dev/null || true
  ./manage.sh sync >/dev/null
  slip=$(ls -t out/accounts-staff-*.csv 2>/dev/null | head -1 || true)
  if [ -n "$slip" ]; then
    IFS=, read -r _ user email pw _ _ < <(sed -n 2p "$slip")
    ok "Sign in as $email with password $pw (username $user)"
  fi
fi

if [ "$DEMO" = 1 ]; then
  bold "5. Sample accounts (test install)"
  docker compose exec -T controller rp demo | sed 's/^/  /' || warn "Sample accounts are only made when the address is localhost"
  ./manage.sh sync >/dev/null
fi

# ---------------------------------------------------------------- done
bold "The Research Computing Portal is ready"
cat <<EOF
  Portal:  https://$(grep '^PORTAL_HOST=' .env | cut -d= -f2-)

  Next steps:
    sudo ./manage.sh add-users student students.txt     # accounts and printable slips (in out/)
    sudo ./manage.sh add-users staff staff.txt
    sudo ./manage.sh project create genomics2026 --owner <ID>   # shared folder + fair share for a group
    sudo ./manage.sh status
  Nightly backups:  sudo crontab -e   and add
    30 2 * * * cd $DIR && ./manage.sh backup >> backups/backup.log 2>&1
  Guides: docs/ADMIN-GUIDE.md (administrators), docs/STUDENT-GUIDE.md, docs/LECTURER-GUIDE.md, docs/RESEARCHER-GUIDE.md

EOF
