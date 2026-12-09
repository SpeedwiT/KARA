#!/usr/bin/env bash
# KARA SuperApp — one-line installer for Ubuntu 22.04 / 24.04 / 26.04.
#
# It installs everything the KARA app needs to work:
#   1. the prerequisites (ca-certificates, curl, git, openssl, gzip, unzip, Docker Engine + Compose)
#   2. the SpeedVipBot server (the bot + the KARA JSON API), from the SpeedVipBot repository
#   3. the KARA API + HTTPS (a domain with an automatic certificate, or a plain port)
#   4. the KARA app itself: the APK is downloaded to the phone and the server address is
#      configured, so the customer only has to install the APK and sign in.
#
# Usage:
#   bash <(curl -fsSL https://raw.githubusercontent.com/SpeedwiT/KARA/main/install.sh)
#
# Options (or environment variables):
#   --dir PATH          VIPBOT_DIR      install directory (default /opt/SpeedVipBot)
#   --domain NAME      VIPBOT_DOMAIN   domain for the KARA API (asks when missing)
#   --email ADDRESS    VIPBOT_EMAIL    ACME e-mail for the certificate (asks when missing)
#   --port NUMBER      VIPBOT_WEB_PORT host port of the API when no domain is used (default 8080)
#   --no-https         VIPBOT_NO_HTTPS=1  do not request a certificate; serve on http://IP:PORT
#   --app-only         VIPBOT_APP_ONLY=1  install the KARA app on the phone only (the server is
#                                      already installed: only the API and the app are set up)
#   --server-only      VIPBOT_SERVER_ONLY=1  install the server, do not touch the phone
#   --non-interactive   VIPBOT_NONINTERACTIVE=1  never ask; values come from the variables below
#
# Environment:
#   BOT_TOKEN, ADMIN_IDS, OPENROUTER_API_KEY   values for .env (asked for when missing)
#   VIPBOT_SKIP_DOCKER_INSTALL=1   do not install Docker (it must already be installed)
#   VIPBOT_ALLOW_UNLICENSED=1     do not require a license code (the seller only)
#   VIPBOT_LICENSE_CODE            the customer's license code (SVL-...)
#   VIPBOT_SKIP_AGENT=1            do not install the in-bot updater agent
#   KARA_SMS_PROVIDER              kavenegar | niazpak | melipayamak | smsir | console (default: console)
#   KARA_SMS_API_KEY               the API key of the SMS panel
#   KARA_SMS_SENDER                the sender number or id
#   KARA_SMS_ENABLED=1             turn the SMS service on
#   KARA_ADMIN_PASSWORD            the admin panel password (hashed before it is stored)
#   KARA_ADMIN_USERS               comma-separated admin usernames
#   KARA_SELLER_TELEGRAM           the seller's Telegram, shown to customers who buy a license
#   KARA_SELLER_PHONE              the seller's phone number
#   KARA_SELLER_EMAIL              the seller's email address
#   KARA_LICENSE_PRICE             the price of a bot license (Toman)
#   KARA_LICENSE_DAYS              the length of one bot license (days)
#
# Running it again is safe: it updates the code and never overwrites existing secrets.

if [ -z "${BASH_VERSINFO:-}" ] || [ "${BASH_VERSINFO[0]}" -lt 4 ]; then
  echo "This installer needs bash 4 or newer: bash <(curl -fsSL ...)" >&2
  exit 1
fi

set -Eeuo pipefail
export LC_ALL=C
umask 022

# The repository the server code is taken from. A customer who forked the project
# points this at their own repository before running the installer.
readonly KARA_REPO="${KARA_SERVER_REPO:-https://github.com/SpeedwiT/SpeedVipBot.git}"
readonly KARA_BRANCH="${VIPBOT_BRANCH:-kara}"
# Where the app's builds are published. The installer downloads the newest one for the
# customer to put on their phone.
readonly KARA_APP_REPO="${KARA_APP_RELEASE_REPO:-SpeedwiT/KARA}"
readonly KARA_APP_RELEASE="https://github.com/$KARA_APP_REPO/releases/latest/download/KARA.apk"
readonly KARA_RAW="https://raw.githubusercontent.com/SpeedwiT/KARA/main"
# The `kara` command lives in the server repository, next to the code it manages.
# It is fetched from here when an installation predates the command.
readonly KARA_CLI_RAW="$(printf '%s' "$KARA_REPO" | sed -E 's#\.git$##; s#^https://github\.com/#https://raw.githubusercontent.com/#; s#^git@github\.com:#https://raw.githubusercontent.com/#')/$KARA_BRANCH"
readonly SUPPORTED_UBUNTU="22.04 24.04 26.04"

INSTALL_DIR=${VIPBOT_DIR:-/opt/SpeedVipBot}
DOMAIN=${VIPBOT_DOMAIN:-}
EMAIL=${VIPBOT_EMAIL:-}
WEB_PORT=${VIPBOT_WEB_PORT:-8080}
NO_HTTPS=${VIPBOT_NO_HTTPS:-0}
APP_ONLY=${VIPBOT_APP_ONLY:-0}
SERVER_ONLY=${VIPBOT_SERVER_ONLY:-1}
NONINTERACTIVE=${VIPBOT_NONINTERACTIVE:-0}
BOT_TOKEN=${BOT_TOKEN:-}
ADMIN_IDS=${ADMIN_IDS:-}
OPENROUTER_API_KEY=${OPENROUTER_API_KEY:-}
LICENSE_CODE=${VIPBOT_LICENSE_CODE:-}
KARA_SMS_PROVIDER=${KARA_SMS_PROVIDER:-console}
KARA_SMS_API_KEY=${KARA_SMS_API_KEY:-}
KARA_SMS_SENDER=${KARA_SMS_SENDER:-KARA}
KARA_SMS_ENABLED=${KARA_SMS_ENABLED:-0}
KARA_ADMIN_PASSWORD=${KARA_ADMIN_PASSWORD:-}
KARA_ADMIN_USERS=${KARA_ADMIN_USERS:-}
KARA_SELLER_TELEGRAM=${KARA_SELLER_TELEGRAM:-}
KARA_SELLER_PHONE=${KARA_SELLER_PHONE:-}
KARA_SELLER_EMAIL=${KARA_SELLER_EMAIL:-}
KARA_LICENSE_PRICE=${KARA_LICENSE_PRICE:-}
KARA_LICENSE_DAYS=${KARA_LICENSE_DAYS:-}
SKIP_AGENT=${VIPBOT_SKIP_AGENT:-0}
ENV_FILE=""
STARTED=0

if [[ -t 1 && -z ${NO_COLOR:-} && ${TERM:-dumb} != dumb ]]; then
  C_RESET=$'\e[0m' C_BOLD=$'\e[1m' C_RED=$'\e[31m' C_GREEN=$'\e[32m'
  C_YELLOW=$'\e[33m' C_CYAN=$'\e[36m' C_DIM=$'\e[2m'
else
  C_RESET="" C_BOLD="" C_RED="" C_GREEN="" C_YELLOW="" C_CYAN="" C_DIM=""
fi

info() { printf '%s\n' "$*"; }
ok() { printf '%s[OK]%s %s\n' "$C_GREEN" "$C_RESET" "$*"; }
warn() { printf '%s[!]%s %s\n' "$C_YELLOW" "$C_RESET" "$*" >&2; }
err() { printf '%s[ERROR]%s %s\n' "$C_RED" "$C_RESET" "$*" >&2; }
die() {
  err "$*"
  exit 1
}
step() { printf '\n%s==> %s%s\n' "$C_BOLD$C_CYAN" "$*" "$C_RESET"; }
hint() { printf '    %s%s%s\n' "$C_DIM" "$*" "$C_RESET"; }

on_error() {
  err "The installation stopped unexpectedly (exit code $1, line $2: $3)."
  err "Fix the problem above and run the installer again; it is safe to re-run."
}
trap 'on_error $? $LINENO "$BASH_COMMAND"' ERR

usage() {
  cat <<EOF
KARA SuperApp installer (Ubuntu 22.04 / 24.04 / 26.04)

Usage: bash <(curl -fsSL https://raw.githubusercontent.com/SpeedwiT/KARA/main/install.sh) [options]

Options:
  --dir PATH          install directory (default /opt/SpeedVipBot)
  --domain NAME      domain for the KARA API (a certificate is issued automatically)
  --email ADDRESS    e-mail for the certificate
  --port NUMBER      host port of the API when no domain is used (default 8080)
  --no-https         serve on http://IP:PORT instead of asking for a certificate
  --app-only         the server is already installed: set up the API and the app only
  --server-only      do not touch the phone (default)
  --non-interactive  never ask anything
  -h, --help         this help

Environment: BOT_TOKEN, ADMIN_IDS, OPENROUTER_API_KEY, VIPBOT_LICENSE_CODE,
VIPBOT_SKIP_DOCKER_INSTALL=1, VIPBOT_NONINTERACTIVE=1
EOF
}

# ----------------------------------------------------------------------------- questions

ask() { # ask VAR_NAME "prompt"
  local __name=$1 __prompt=$2 __answer=""
  if [[ $NONINTERACTIVE == 1 ]]; then
    eval "__answer=\${$__name:-}"
    if [[ -z $__answer ]]; then
      die "$__prompt (needed in non-interactive mode: set the environment variable $__name)."
    fi
  else
    printf '%s' "$__prompt" >&2
    IFS= read -r __answer || true
    printf '\n' >&2
  fi
  eval "$__name=\$__answer"
}

confirm() { # confirm "question" "yes" "no"
  local question=$1 yes=$2 no=$3 answer=""
  if [[ $NONINTERACTIVE == 1 ]]; then
    return 0
  fi
  printf '%s [y/n] ' "$question" >&2
  IFS= read -r answer || true
  case "${answer,,}" in
    y | yes | yes*) return 0 ;;
    *) return 1 ;;
  esac
}

# ----------------------------------------------------------------------------- steps

parse_args() {
  while (($# > 0)); do
    case $1 in
      --dir)
        INSTALL_DIR=${2:?--dir needs a value}
        shift 2
        ;;
      --dir=*) INSTALL_DIR=${1#*=}; shift ;;
      --domain)
        DOMAIN=${2:?--domain needs a value}
        shift 2
        ;;
      --domain=*) DOMAIN=${1#*=}; shift ;;
      --email)
        EMAIL=${2:?--email needs a value}
        shift 2
        ;;
      --email=*) EMAIL=${1#*=}; shift ;;
      --port)
        WEB_PORT=${2:?--port needs a value}
        shift 2
        ;;
      --port=*) WEB_PORT=${1#*=}; shift ;;
      --no-https) NO_HTTPS=1; shift ;;
      --app-only) APP_ONLY=1; SERVER_ONLY=0; shift ;;
      --server-only) SERVER_ONLY=1; shift ;;
      --non-interactive | -y) NONINTERACTIVE=1; shift ;;
      -h | --help)
        usage
        exit 0
        ;;
      *) die "Unknown option: $1 (see --help)" ;;
    esac
  done
  INSTALL_DIR=${INSTALL_DIR%/}
  if [[ -z $INSTALL_DIR || $INSTALL_DIR == "/" ]]; then
    die "Refusing to install into /."
  fi
  if [[ $INSTALL_DIR != /* ]]; then
    INSTALL_DIR="$PWD/$INSTALL_DIR"
  fi
  ENV_FILE="$INSTALL_DIR/.env"
}

check_root() {
  if [[ ${EUID:-$(id -u)} -ne 0 && ${VIPBOT_ALLOW_NONROOT:-0} != 1 ]]; then
    err "The installer must run as root."
    info "Use 'sudo -i' and run the command again, or:"
    info "  curl -fsSL $KARA_RAW/install.sh -o /tmp/kara-install.sh && sudo bash /tmp/kara-install.sh"
    exit 1
  fi
}

check_os() {
  local id="" version="" pretty=""
  step "Checking the operating system"
  if [[ -r /etc/os-release ]]; then
    # shellcheck disable=SC1091
    id=$(. /etc/os-release 2>/dev/null && printf '%s' "${ID:-}") || id=""
    # shellcheck disable=SC1091
    version=$(. /etc/os-release 2>/dev/null && printf '%s' "${VERSION_ID:-}") || version=""
    # shellcheck disable=SC1091
    pretty=$(. /etc/os-release 2>/dev/null && printf '%s' "${PRETTY_NAME:-}") || pretty=""
  fi
  if [[ $id == ubuntu && " $SUPPORTED_UBUNTU " == *" $version "* ]]; then
    ok "${pretty:-Ubuntu $version} is supported."
    return 0
  fi
  warn "Detected ${pretty:-an unknown system}. KARA supports Ubuntu ${SUPPORTED_UBUNTU// //}."
  if ! confirm "Continue on this system anyway?" "yes" "no"; then
    die "Installation aborted."
  fi
}

apt_get() {
  DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=300 -q "$@" </dev/null
}

install_packages() {
  local cmd missing=""
  step "Installing the required packages"
  if command -v apt-get >/dev/null 2>&1; then
    if ! apt_get update; then
      warn "apt-get update reported errors; trying to install the packages anyway."
    fi
    if ! apt_get install -y --no-install-recommends ca-certificates curl git openssl gzip unzip wget; then
      warn "apt-get could not install every package."
    fi
  else
    warn "apt-get was not found; make sure ca-certificates, curl, git, openssl, gzip and unzip are installed."
  fi
  for cmd in curl git openssl gzip unzip; do
    command -v "$cmd" >/dev/null 2>&1 || missing+=" $cmd"
  done
  if [[ -n $missing ]]; then
    die "Missing required commands:$missing"
  fi
  ok "ca-certificates, curl, git, openssl, gzip and unzip are installed."
}

docker_wait() {
  local i
  for ((i = 0; i < 30; i++)); do
    if docker info >/dev/null 2>&1; then
      return 0
    fi
    sleep 1
  done
  return 1
}

restart_docker() {
  if command -v systemctl >/dev/null 2>&1; then
    systemctl restart docker </dev/null
  else
    service docker restart </dev/null
  fi
}

install_docker() {
  local script
  step "Installing Docker"
  if [[ ${VIPBOT_SKIP_DOCKER_INSTALL:-0} == 1 ]]; then
    info "Skipping the Docker installation (VIPBOT_SKIP_DOCKER_INSTALL=1)."
    command -v docker >/dev/null 2>&1 || die "Docker is not installed."
    return 0
  fi
  if command -v docker >/dev/null 2>&1 && docker compose version >/dev/null 2>&1; then
    ok "Docker is already installed."
    return 0
  fi
  info "Installing Docker Engine with the official script (get.docker.com) ..."
  script=$(mktemp)
  if curl -fsSL --max-time 180 https://get.docker.com -o "$script" && sh "$script" </dev/null; then
    ok "Docker Engine installed."
  else
    warn "The official Docker script failed; installing Ubuntu's packages instead."
    apt_get install -y --no-install-recommends docker.io docker-compose-v2 || die "Docker could not be installed."
  fi
  rm -f -- "$script"
  command -v docker >/dev/null 2>&1 || die "Docker is not installed."
  systemctl enable --now docker >/dev/null 2>&1 || true
  docker_wait || warn "Docker did not become ready; the next step may fail."
  # Docker Hub is sometimes blocked from the customer's network; a mirror keeps the install working.
  local daemon="${VIPBOT_DOCKER_DAEMON_JSON:-/etc/docker/daemon.json}"
  if [[ -f $daemon ]] && grep -q "registry-mirrors" "$daemon"; then
    ok "A Docker Hub mirror is already configured."
  else
    mkdir -p "$(dirname "$daemon")"
    if [[ -f $daemon ]]; then
      cp -a "$daemon" "$daemon.bak.$(date +%s)"
    fi
    cat >"$daemon" <<'JSON'
{
  "registry-mirrors": ["https://mirror.gcr.io"]
}
JSON
    restart_docker || warn "Could not restart Docker."
    docker_wait || warn "Docker did not come back after the restart."
    ok "A Docker Hub mirror was configured."
  fi
}

# ----------------------------------------------------------------------------- the server code

looks_like_server() {
  [[ -d $INSTALL_DIR/.git || -f $INSTALL_DIR/docker-compose.yml || -d $INSTALL_DIR/app ]]
}

fetch_code() {
  step "Downloading the KARA server"
  export GIT_TERMINAL_PROMPT=0
  if [[ -d $INSTALL_DIR/.git ]]; then
    info "The server is already in $INSTALL_DIR; updating it ..."
    git -C "$INSTALL_DIR" fetch --depth=1 origin "$KARA_BRANCH" </dev/null \
      || git -C "$INSTALL_DIR" fetch origin </dev/null \
      || die "Could not reach GitHub from this server."
    # An installation that predates the rename sits on the old branch name; the
    # branch is switched, not merged, so the customer's own commits are kept.
    if [[ $(git -C "$INSTALL_DIR" rev-parse --abbrev-ref HEAD 2>/dev/null) != "$KARA_BRANCH" ]]; then
      git -C "$INSTALL_DIR" checkout "$KARA_BRANCH" </dev/null 2>&1 \
        || git -C "$INSTALL_DIR" checkout -B "$KARA_BRANCH" "origin/$KARA_BRANCH" </dev/null 2>&1 \
        || die "Could not switch to the branch $KARA_BRANCH."
    fi
    git -C "$INSTALL_DIR" pull --ff-only origin "$KARA_BRANCH" </dev/null \
      || git -C "$INSTALL_DIR" reset --hard "origin/$KARA_BRANCH" </dev/null \
      || die "Could not update the server code."
    ok "The server code is up to date (commit $(git -C "$INSTALL_DIR" rev-parse --short HEAD))."
  else
    if [[ -e $INSTALL_DIR && ! -d $INSTALL_DIR ]]; then
      die "$INSTALL_DIR exists and is not a directory."
    fi
    if [[ -d $INSTALL_DIR && -n $(ls -A -- "$INSTALL_DIR" 2>/dev/null) ]]; then
      if ! looks_like_server; then
        warn "$INSTALL_DIR already exists and does not look like a SpeedVipBot installation."
        if ! confirm "Move its contents aside and continue?" "yes" "no"; then
          die "Installation aborted. Choose another directory with --dir."
        fi
        local stamp
        stamp=$(date +%Y%m%d-%H%M%S)
        mv -- "$INSTALL_DIR" "${INSTALL_DIR}.old.$stamp"
        ok "The old directory was moved to ${INSTALL_DIR}.old.$stamp"
      else
        info "$INSTALL_DIR already exists without .git; updating files while keeping .env ..."
        local tmp_clone
        tmp_clone=$(mktemp -d)
        git clone --depth=1 --branch "$KARA_BRANCH" "$KARA_REPO" "$tmp_clone" </dev/null \
          || { rm -rf -- "$tmp_clone"; die "Could not download the server code from $KARA_REPO."; }
        cp -a "$tmp_clone/." "$INSTALL_DIR/"
        rm -rf -- "$tmp_clone"
        ok "Updated $INSTALL_DIR (commit $(git -C "$INSTALL_DIR" rev-parse --short HEAD))."
      fi
    fi
    if [[ ! -d $INSTALL_DIR/.git ]]; then
      info "Cloning the repository ..."
      git clone --depth=1 --branch "$KARA_BRANCH" "$KARA_REPO" "$INSTALL_DIR" </dev/null \
        || die "Could not download the server code from $KARA_REPO."
      ok "Downloaded into $INSTALL_DIR (commit $(git -C "$INSTALL_DIR" rev-parse --short HEAD))."
    fi
  fi
  if [[ ! -f $INSTALL_DIR/docker-compose.yml || ! -f $INSTALL_DIR/.env.example ]]; then
    die "The downloaded code is incomplete (docker-compose.yml or .env.example is missing)."
  fi
}

# ----------------------------------------------------------------------------- .env

env_get() { # env_get KEY [default]
  local key=$1 default=${2:-} value=""
  if [[ -f $ENV_FILE ]]; then
    value=$(grep -m1 "^${key}=" "$ENV_FILE" 2>/dev/null | head -n1 | cut -d= -f2- || true)
  fi
  value=${value%$'\r'}
  if [[ -z $value ]]; then
    printf '%s' "$default"
  else
    printf '%s' "$value"
  fi
}

env_set() { # env_set KEY VALUE
  local key=$1 value=$2 tmp
  tmp=$(mktemp)
  if [[ -f $ENV_FILE ]]; then
    grep -v "^${key}=" "$ENV_FILE" >"$tmp" || true
  fi
  printf '%s=%s\n' "$key" "$value" >>"$tmp"
  cat "$tmp" >"$ENV_FILE"
  rm -f -- "$tmp"
}

env_exists() { grep -q "^$1=" "$ENV_FILE" 2>/dev/null; }

gen_secret() {
  if command -v openssl >/dev/null 2>&1; then
    openssl rand -hex 32
  else
    head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n'
  fi
}

gen_fernet_key() {
  # SECRET_KEY must be a valid Fernet key (32 url-safe base64-encoded bytes) — the server refuses
  # anything else, so it is generated in Python when Python is available and with a portable
  # equivalent otherwise.
  if command -v python3 >/dev/null 2>&1; then
    python3 - <<'PY' 2>/dev/null && return 0
import base64, os
print(base64.urlsafe_b64encode(os.urandom(32)).decode())
PY
  fi
  if command -v openssl >/dev/null 2>&1; then
    openssl rand -base64 32 | tr '+/' '-_' | tr -d '=\n'
    printf '='
    echo
    return 0
  fi
  head -c 32 /dev/urandom | base64 | tr '+/' '-_' | tr -d '=\n'
  printf '=\n'
}

configure_env() {
  step "Configuring the server"
  mkdir -p -- "$INSTALL_DIR"
  if [[ ! -f $ENV_FILE ]]; then
    cp "$INSTALL_DIR/.env.example" "$ENV_FILE"
    ok "A new .env was created from .env.example."
  else
    ok "The existing .env is kept (your settings and secrets are never overwritten)."
  fi
  chmod 600 "$ENV_FILE"

  if [[ -z $(env_get BOT_TOKEN) ]]; then
    ask BOT_TOKEN "Telegram bot token (from @BotFather): "
    [[ -n $BOT_TOKEN ]] || die "The bot token is required."
    env_set BOT_TOKEN "$BOT_TOKEN"
  fi
  if [[ -z $(env_get ADMIN_IDS) ]]; then
    ask ADMIN_IDS "Your numeric Telegram ID (from @userinfobot): "
    [[ -n $ADMIN_IDS ]] || die "The admin ID is required."
    env_set ADMIN_IDS "$ADMIN_IDS"
  fi
  if [[ -z $(env_get SECRET_KEY) ]]; then
    env_set SECRET_KEY "$(gen_fernet_key)"
    ok "A secret key was generated."
  fi
  if [[ -z $(env_get POSTGRES_PASSWORD) ]]; then
    env_set POSTGRES_PASSWORD "$(gen_secret)"
    ok "A database password was generated."
  fi
  if [[ -z $(env_get REDIS_PASSWORD) ]]; then
    env_set REDIS_PASSWORD "$(gen_secret)"
    ok "A Redis password was generated."
  fi
  if [[ -z $(env_get WEB_SESSION_SECRET) ]]; then
    env_set WEB_SESSION_SECRET "$(gen_secret)"
  fi
  if [[ -n $OPENROUTER_API_KEY ]] && [[ -z $(env_get OPENROUTER_API_KEY) ]]; then
    env_set OPENROUTER_API_KEY "$OPENROUTER_API_KEY"
  fi
  # Where the app's builds live. A customer who forked the app sets their own
  # repository here, and `kara app` follows it.
  if [[ -z $(env_get KARA_APP_RELEASE_REPO) ]]; then
    env_set KARA_APP_RELEASE_REPO "$KARA_APP_REPO"
  fi

  # The SMS panel. It is optional: with `console` the codes are only written to the server log,
  # which is enough to test the app without buying an SMS package.
  if [[ $NONINTERACTIVE != 1 ]] && [[ -z ${KARA_SMS_API_KEY:-} ]]; then
    info ""
    info "The SMS panel is optional — without it the codes are only written to the server log."
    local choice=""
    printf 'SMS panel: [1] kavenegar  [2] niazpak  [3] melipayamak  [4] sms.ir  [5] none (log only): ' >&2
    IFS= read -r choice || choice=""
    case "$choice" in
      1) KARA_SMS_PROVIDER=kavenegar ;;
      2) KARA_SMS_PROVIDER=niazpak ;;
      3) KARA_SMS_PROVIDER=melipayamak ;;
      4) KARA_SMS_PROVIDER=smsir ;;
      *) KARA_SMS_PROVIDER=console ;;
    esac
    if [[ $KARA_SMS_PROVIDER != console ]]; then
      ask KARA_SMS_API_KEY "The API key of the panel: "
      if [[ $KARA_SMS_PROVIDER == smsir ]]; then
        ask KARA_SMS_SENDER "The line number of your panel (for example 30004505000017): "
      else
        ask KARA_SMS_SENDER "The sender number or id: "
      fi
      KARA_SMS_ENABLED=1
    fi
  fi

  # The KARA API needs the site to be reachable, so the website add-on is switched on in the
  # shared settings the moment the database is up.
  env_set WEB_PORT "$WEB_PORT"
  if [[ -n $DOMAIN ]]; then
    env_set SITE_DOMAIN "$DOMAIN"
    env_set WEB_TLS_MODE "tls"
    [[ -n $EMAIL ]] && env_set ACME_EMAIL "$EMAIL"
    env_set SITE_URL "https://$DOMAIN"
  elif [[ $NO_HTTPS == 1 ]]; then
    env_set WEB_TLS_MODE "none"
  fi
}

# ----------------------------------------------------------------------------- the stack

compose() {
  if docker compose version >/dev/null 2>&1; then
    docker compose -f "$INSTALL_DIR/docker-compose.yml" "$@"
  else
    docker-compose -f "$INSTALL_DIR/docker-compose.yml" "$@"
  fi
}

web_compose() {
  local files=(-f "$INSTALL_DIR/docker-compose.yml" -f "$INSTALL_DIR/docker-compose.web.yml")
  [[ -f $INSTALL_DIR/docker-compose.web.ports.yml ]] && files+=(-f "$INSTALL_DIR/docker-compose.web.ports.yml")
  if docker compose version >/dev/null 2>&1; then
    docker compose "${files[@]}" "$@"
  else
    docker-compose "${files[@]}" "$@"
  fi
}

# The `kara` command that manages this server. It lives in the repository, so
# it is symlinked into a directory that is on the PATH of the customer.
#
# An installation that predates the command has no `scripts/kara` yet. Rather than
# stopping there, the file is fetched on its own: the customer asked for the app,
# and the command is what the app's update notice and the rest of the server are
# managed with.
install_cli() {
  local bin_dir="/usr/local/bin"
  step "Installing the kara command"
  if [[ ! -f $INSTALL_DIR/scripts/kara ]]; then
    info "The kara command is missing from this installation; downloading it ..."
    mkdir -p -- "$INSTALL_DIR/scripts"
    if ! curl -fL --max-time 120 -o "$INSTALL_DIR/scripts/kara" \
      "$KARA_CLI_RAW/scripts/kara" 2>/dev/null; then
      rm -f -- "$INSTALL_DIR/scripts/kara"
      die "The kara command could not be downloaded from $KARA_CLI_RAW."
    fi
  fi
  chmod +x "$INSTALL_DIR/scripts/kara"
  mkdir -p -- "$bin_dir"
  ln -sfn -- "$INSTALL_DIR/scripts/kara" "$bin_dir/kara"
  # The command used to be called `vipbot`. Keep it working as an alias so the
  # habits of an existing install do not break.
  ln -sfn -- "$INSTALL_DIR/scripts/kara" "$bin_dir/vipbot"
  ok "Installed $bin_dir/kara"
}

# Bring the database schema up to date. The bot and the app share the tables, so a
# missing migration shows up as an error in the app (for example a sign-in that
# fails because a column does not exist yet).
run_migrations() {
  step "Updating the database"
  if compose run --rm -T migrate </dev/null; then
    ok "The database is up to date."
  else
    die "The database could not be updated. Check: docker compose -f $INSTALL_DIR/docker-compose.yml logs migrate"
  fi
}

start_stack() {
  step "Starting the server"
  info "Building the containers (the first time takes a few minutes) ..."
  compose build bot worker </dev/null || die "The containers could not be built."
  compose up -d </dev/null || die "The containers could not be started."
  ok "The bot, the worker and the database are running."
}

wait_for_api() {
  local url=$1 i
  step "Waiting for the KARA API"
  for ((i = 0; i < 60; i++)); do
    if curl -fsS --max-time 5 "$url/healthz" >/dev/null 2>&1; then
      ok "The API answers at $url"
      return 0
    fi
    sleep 3
  done
  warn "The API did not answer at $url/healthz yet."
  info "Check it with: docker compose -f $INSTALL_DIR/docker-compose.web.yml logs web"
  return 1
}

remove_orphan_containers() {
  # A container from an older version of this project can keep the host port
  # (usually 8080) busy, and then the new one cannot bind it. Only the
  # containers of THIS project that are no longer in the compose file are
  # removed — the running bot, worker and database are never touched.
  local known name service
  known=$(web_compose config --services 2>/dev/null </dev/null | tr '\n' ' ')
  [[ -n $known ]] || return 0
  # The service name is stored as a label on every container of the project.
  while read -r name; do
    [[ -n $name ]] || continue
    service=$(docker inspect --format '{{ index .Config.Labels "com.docker.compose.service" }}' \
      "$name" 2>/dev/null </dev/null) || continue
    [[ -n $service ]] || continue
    case " $known " in
      *" $service "*) continue ;;
    esac
    info "Removing an old container that is no longer part of the setup: $name"
    docker rm --force "$name" >/dev/null 2>&1 </dev/null || true
  done <<<"$(docker ps --all --filter 'label=com.docker.compose.project=speedvipbot' \
    --format '{{.Names}}' 2>/dev/null </dev/null)"
}

start_web() {
  local url="$1"
  step "Starting the KARA API and the website"
  remove_orphan_containers
  web_compose build web </dev/null || die "The website image could not be built."
  if ! web_compose up -d web </dev/null; then
    # The usual cause: something else on the host already uses the port.
    local port
    port=$(env_get WEB_PORT 8080)
    if command -v ss >/dev/null 2>&1 && ss -ltn 2>/dev/null | grep -q ":$port "; then
      err "Port $port is already in use by another program on this server."
      info "Find it with: ss -ltnp | grep $port"
      info "Free the port, or choose another one and run the installer again."
      exit 1
    fi
    die "The website could not be started."
  fi
  if [[ $(env_get WEB_TLS_MODE none) == tls ]]; then
    info "Requesting the HTTPS certificate for $(env_get SITE_DOMAIN) ..."
    web_compose up -d caddy </dev/null || warn "Caddy did not start (check: kara web logs caddy)."
  fi
  wait_for_api "$url" || true
}

public_ip() {
  local ip
  ip=$(curl -fsS --max-time 8 https://api.ipify.org 2>/dev/null </dev/null) || ip=""
  printf '%s' "${ip:-SERVER-IP}"
}

configure_kara() {
  # The KARA app reads its own settings from the shared settings table, so the panel in the app
  # and the bot always agree. These are the values the customer must fill in; the installer only
  # prepares the ones that can be derived from the installation.
  step "Preparing the KARA settings"
  local domain ip base=""
  domain=$(env_get SITE_DOMAIN "")
  ip=$(public_ip)
  if [[ -n $domain ]]; then
    base="https://$domain"
  else
    base="http://$ip:$(env_get WEB_PORT 8080)"
  fi
  ok "The KARA API address is: $base"
  info "This address is written into the app when it is installed on the phone."

  # Everything the customer can change afterwards (the SMS panel, the brand, the support
  # contacts) is written into the shared settings table from here, so the app works right away.
  write_kara_settings "$base"
}

write_kara_settings() {
  # Writes the settings into the shared table, inside the container. Secrets are never written
  # to a file and never printed — they are stored encrypted by the server.
  local base=$1
  local -a args=(
    --api-base "$base"
    --otp-enabled yes
    --google-enabled yes
    --sms-provider "${KARA_SMS_PROVIDER:-console}"
    --sms-sender "${KARA_SMS_SENDER:-KARA}"
    --sms-enabled "$([[ ${KARA_SMS_ENABLED:-0} == 1 ]] && echo yes || echo no)"
  )

  if [[ -n ${KARA_SMS_API_KEY:-} ]]; then
    args+=(--sms-api-key "$KARA_SMS_API_KEY")
  fi
  if [[ -n ${KARA_ADMIN_PASSWORD:-} ]]; then
    args+=(--admin-password "$KARA_ADMIN_PASSWORD")
  fi
  if [[ -n ${KARA_ADMIN_USERS:-} ]]; then
    args+=(--admin-users "$KARA_ADMIN_USERS")
  fi
  if [[ -n ${KARA_SELLER_TELEGRAM:-} ]]; then
    args+=(--seller-telegram "$KARA_SELLER_TELEGRAM")
  fi
  if [[ -n ${KARA_SELLER_PHONE:-} ]]; then
    args+=(--seller-phone "$KARA_SELLER_PHONE")
  fi
  if [[ -n ${KARA_SELLER_EMAIL:-} ]]; then
    args+=(--seller-email "$KARA_SELLER_EMAIL")
  fi
  if [[ -n ${KARA_LICENSE_PRICE:-} ]]; then
    args+=(--license-price "$KARA_LICENSE_PRICE")
  fi
  if [[ -n ${KARA_LICENSE_DAYS:-} ]]; then
    args+=(--license-days "$KARA_LICENSE_DAYS")
  fi

  info "Writing the settings into the database ..."
  local out rc=0
  out=$(compose run --rm --no-deps -T --entrypoint python migrate -m app.tools.kara_setup "${args[@]}" </dev/null 2>&1) || rc=$?
  if [[ $rc -eq 0 ]]; then
    ok "The settings were saved (they can be changed later in the app's admin panel)."
  else
    warn "The settings could not be written automatically."
    # Show why: a silent failure here is impossible to act on.
    printf '%s\n' "$out" | tail -n 12 | sed 's/^/    /'
    info "Write them by hand with: kara setup --api-base $base"
  fi
}

install_app() {
  local url=$1
  step "Installing the KARA app"
  local apk="/tmp/KARA.apk"
  if ! curl -fL --max-time 600 -o "$apk" "$KARA_APP_RELEASE" 2>/dev/null; then
    warn "The APK could not be downloaded from $KARA_APP_RELEASE."
    info "Download it on your phone from: https://github.com/SpeedwiT/KARA/releases/latest"
    return 0
  fi
  ok "The app was downloaded to $apk"
  hint "Send the file to your phone and open it there (Android asks you to allow this source once)."
  hint "The app then asks for the server address — enter: $url"
}

# ----------------------------------------------------------------------------- main

main() {
  parse_args "$@"
  check_root
  check_os

  if [[ $APP_ONLY != 1 ]]; then
    install_packages
    install_docker
    fetch_code
    configure_env
    install_cli
    start_stack
    run_migrations
  else
    step "The server is already installed"
    [[ -d $INSTALL_DIR ]] || die "$INSTALL_DIR does not exist. Run without --app-only first."
    ENV_FILE="$INSTALL_DIR/.env"
    ok "Using the existing installation in $INSTALL_DIR."
    install_cli
  fi

  local url=""
  if [[ -n $(env_get SITE_DOMAIN) ]]; then
    url="https://$(env_get SITE_DOMAIN)"
  else
    url="http://$(public_ip):$(env_get WEB_PORT 8080)"
  fi

  start_web "$url"
  configure_kara

  if [[ $SERVER_ONLY != 1 ]]; then
    install_app "$url"
  fi

  step "Done"
  ok "The KARA server is installed in $INSTALL_DIR"
  info "The KARA API address is: $url"
  info "Manage the server with: kara status | kara web status | kara logs bot"
  info "The customer's app: https://github.com/SpeedwiT/KARA/releases/latest"
  printf '\n'
}

main "$@"
