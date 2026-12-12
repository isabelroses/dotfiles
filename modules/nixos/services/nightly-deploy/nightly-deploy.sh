#!/usr/bin/env bash
# deploy every host in $HOSTS from a CI-green main, rolling back on failure.
# wrapped by writeShellApplication, which adds the real shebang and strict mode;
# the one above is only for shellcheck and shfmt.
#
# environment: REPO HOSTS SSH_KEY GH_TOKEN_FILE HA_URL HA_NOTIFY HA_TOKEN_FILE
#              LETHE_SERVER LETHE_TOKEN_FILE STATE_DIRECTORY
# HOSTS is space separated name=address=mode, mode being one of
#   local   build here, copy, switch over ssh
#   remote  build on the target, switch over ssh
#   self    build and switch this machine

DRY_RUN=${DRY_RUN:-0}
FORCE=0
SYSTEM=/nix/var/nix/profiles/system

# set by switch_host for rollback, and by deploy_all for the report
PREV=""
DEPLOYED=""

log() { printf '%s\n' "$*" >&2; }

# retry <times> <delay> <what> cmd...
retry() {
  local times=$1 delay=$2 what=$3 try
  shift 3
  for try in $(seq "$times"); do
    "$@" && return 0
    log "$what attempt $try failed"
    ((try < times)) && sleep "$delay"
  done
  return 1
}

# read by the ssh wrapper in front of every ssh we, nix, nixos-rebuild and
# lethe run. keepalives turn a dead connection into a failure instead of a
# hang, with enough slack to ride out a target restarting tailscaled mid-switch
ssh_config() {
  cat >"$STATE_DIRECTORY/ssh_config" <<EOF
Host *
  User isabel
  IdentityFile $SSH_KEY
  IdentitiesOnly yes
  BatchMode yes
  ConnectTimeout 20
  ServerAliveInterval 15
  ServerAliveCountMax 8
  StrictHostKeyChecking accept-new
  UserKnownHostsFile $STATE_DIRECTORY/known_hosts
EOF
}

each_host() {
  local entry name address mode
  for entry in $HOSTS; do
    IFS='=' read -r name address mode <<<"$entry"
    printf '%s %s %s\n' "$name" "$address" "$mode"
  done
}

# run a command on a host, as root when the third argument is "root".
# ssh gets -n so it never reads the caller's stdin
on() {
  local address=$1 mode=$2 elevate=$3
  shift 3
  [[ $mode == self ]] && {
    "$@"
    return
  }
  [[ $elevate == root ]] && set -- run0 "$@"
  ssh -n "$address" "$(printf '%q ' "$@")"
}

api() {
  GH_TOKEN=$(<"$GH_TOKEN_FILE") gh api "repos/$REPO/$1"
}

head_sha() {
  api commits/main | jq -er .sha
}

# 0 when every check run on the commit passed; otherwise prints why
ci_green() {
  local runs out
  runs=$(api "commits/$1/check-runs?per_page=100") || {
    echo "could not reach GitHub"
    return 1
  }
  out=$(jq -r '
    def failed: .conclusion | IN("success", "skipped", "neutral") | not;
    if .total_count == 0 then "no CI checks"
    elif any(.check_runs[]; .status != "completed") then "CI pending"
    elif any(.check_runs[]; failed) then
      "CI failed: " + ([.check_runs[] | select(failed) | .name] | join(", "))
    else empty end' <<<"$runs" 2>/dev/null) || {
    echo "bad CI response"
    return 1
  }
  [[ -z $out ]] || {
    echo "$out"
    return 1
  }
}

# nixos-rebuild with the target flags for a host; this machine needs neither
# ssh nor elevation since the service already runs as root
rebuild() {
  local address=$1 mode=$2
  shift 2
  local target=()
  [[ $mode == self ]] || target=(--target-host "$address" --elevate run0)
  nixos-rebuild "$@" --no-reexec "${target[@]}"
}

# prints the toplevel store path. remote hosts build on themselves, which
# nixos-rebuild skips copying back since the build and target host match.
# no --no-link: remote flake builds hand it to `nix eval`, which rejects it, so
# build from a scratch dir instead and drop the ./result it leaves behind
build_host() {
  local name=$1 address=$2 mode=$3 sha=$4 on_target=() scratch status=0
  [[ $mode == remote ]] && on_target=(--build-host "$address" --target-host "$address")
  scratch=$(mktemp -d)
  (cd "$scratch" && nixos-rebuild build --no-reexec --flake "github:$REPO/$sha#$name" "${on_target[@]}") |
    tail -n1 || status=$?
  rm -rf "$scratch"
  return "$status"
}

# 0 switched, 10 failed before the system profile changed (nothing to roll
# back), anything else failed after it changed. remote hosts already hold
# their build, which --store-path would try to copy from here, so they
# switch from the flake instead; the build is a no-op
switch_host() {
  local name=$1 address=$2 mode=$3 path=$4 sha=$5 now source
  if [[ $DRY_RUN == 1 ]]; then
    echo "would switch $name ($mode) to $path"
    return 0
  fi
  if [[ $mode == remote ]]; then
    source=(--flake "github:$REPO/$sha#$name" --build-host "$address")
  else
    source=(--store-path "$path" --substitute-on-destination)
  fi
  PREV=$(on "$address" "$mode" user readlink -f "$SYSTEM") && [[ -n $PREV ]] || return 10
  rebuild "$address" "$mode" switch "${source[@]}" && return 0
  now=$(on "$address" "$mode" user readlink -f "$SYSTEM") || return 1
  [[ $now == "$PREV" ]] && return 10
  return 1
}

healthy() {
  local state
  state=$(on "$2" "$3" user timeout 300 systemctl is-system-running --wait || true)
  log "$1: $state"
  [[ $state == running ]]
}

# back to the generation switch_host replaced. only reached once the profile
# moved off PREV, so one generation back is PREV, and nothing needs copying
rollback() {
  rebuild "$2" "$3" switch --rollback
}

# notify the phone through home assistant; retries while hass restarts
report() {
  local title=$1 message=$2
  if [[ $DRY_RUN == 1 ]]; then
    printf '%s\n%s\n' "$title" "$message"
    return 0
  fi
  retry 20 15 notify notify_once "$(jq -n --arg t "$title" --arg m "$message" '{title: $t, message: $m}')" ||
    log "could not notify: $title: $message"
}

notify_once() {
  curl -sf --max-time 30 -o /dev/null -X POST \
    --config <(printf 'header = "Authorization: Bearer %s"\n' "$(<"$HA_TOKEN_FILE")") \
    -H 'Content-Type: application/json' -d "$1" \
    "$HA_URL/api/services/notify/$HA_NOTIFY"
}

record() {
  local name=$1 address=$2 mode=$3 target=()
  [[ $mode == self ]] || target=("ssh-ng://$address")
  lethe record --db "$STATE_DIRECTORY/lethe.db" --name "$name" "${target[@]}"
}

sync_lethe() {
  retry 5 10 "lethe sync" lethe sync --db "$STATE_DIRECTORY/lethe.db" \
    --server "$LETHE_SERVER" --token-file "$LETHE_TOKEN_FILE"
}

# switch every host in order from the global `paths`; reports and returns 1
# on the first failure. hosts come in on fd 3 so nothing in the loop can
# swallow them from stdin
deploy_all() {
  local short=${1:0:8} name address mode rc
  DEPLOYED=""
  while read -r name address mode <&3; do
    log "deploying $name"
    rc=0
    switch_host "$name" "$address" "$mode" "${paths[$name]}" "$1" || rc=$?
    if [[ $rc == 0 ]] && { [[ $DRY_RUN == 1 ]] || healthy "$name" "$address" "$mode"; }; then
      DEPLOYED+="$name ✓ "
      [[ $DRY_RUN == 1 ]] || record "$name" "$address" "$mode" || log "lethe record failed for $name"
      continue
    fi
    if [[ $rc == 10 ]]; then
      report "Nightly deploy failed" "${DEPLOYED}$name ✗ not switched at $short; later hosts untouched"
    elif rollback "$name" "$address" "$mode"; then
      report "Nightly deploy rolled back" "${DEPLOYED}$name ✗ at $short, rolled back; later hosts untouched"
    else
      report "Nightly deploy rollback FAILED" "${DEPLOYED}$name ✗ at $short, rollback FAILED, host may be on $short; later hosts untouched"
    fi
    return 1
  done 3< <(each_host)
}

main() {
  local arg sha short last reason name address mode
  declare -gA paths=()
  for arg in "$@"; do
    case $arg in
    --dry-run) DRY_RUN=1 ;;
    --force) FORCE=1 ;;
    *)
      log "unknown argument: $arg"
      exit 2
      ;;
    esac
  done

  ssh_config

  sha=$(head_sha) || {
    report "Nightly deploy failed" "could not resolve main"
    exit 1
  }
  short=${sha:0:8}
  last=$(cat "$STATE_DIRECTORY/last-sha" 2>/dev/null || true)
  if [[ $sha == "$last" && $FORCE == 0 ]]; then
    log "$short already deployed"
    exit 0
  fi

  if ! reason=$(ci_green "$sha"); then
    report "Nightly deploy skipped" "$reason on $short"
    exit 1
  fi

  while read -r name address mode <&3; do
    log "building $name"
    paths[$name]=$(build_host "$name" "$address" "$mode" "$sha") || {
      report "Nightly deploy failed" "$name did not build at $short, nothing deployed"
      exit 1
    }
  done 3< <(each_host)

  deploy_all "$sha" || exit 1

  if [[ $DRY_RUN == 0 ]]; then
    sync_lethe || log "lethe sync failed"
    echo "$sha" >"$STATE_DIRECTORY/last-sha"
  fi
  report "Nightly deploy done" "$short: $DEPLOYED"
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
  main "$@"
fi
