#!/usr/bin/env bash
# Public checksum monitor (ADR-0017 §4). Every line of release-log/*.sha256 must match what the
# public Maven host serves, and no line may ever have been removed.
#
#   check-release-log.sh check --results <file> [--base-url <url>] [--seed-mismatch]
#   check-release-log.sh report <results file>        (needs gh, GH_TOKEN, GH_REPO)
set -euo pipefail

BASE_URL=https://maven.of-fair.com
RESULTS=""
SEED=no
LINE_RE='^[0-9a-f]{64}  [A-Za-z0-9._/-]+$'

hash_of() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  else
    shasum -a 256 "$1" | awk '{print $1}'
  fi
}

finding() {
  echo "$*" >>"$RESULTS"
  echo "$*" >&2
}

fetch() { # fetch <path> <file>: prints the HTTP status, returns curl's status
  local proto='=https'
  case "$BASE_URL" in http://127.0.0.1:* | http://127.0.0.1) proto='=http' ;; esac
  curl --silent --show-error --fail --proto "$proto" --tlsv1.2 --max-redirs 0 --max-time 60 \
    --max-filesize 100M --retry 3 --retry-all-errors ${CHECK_RETRY_DELAY:+--retry-delay "$CHECK_RETRY_DELAY"} \
    -o "$2" -w '%{http_code}' "$BASE_URL/$1"
}

check_history() {
  local history
  if [ "$(git rev-parse --is-shallow-repository 2>/dev/null)" != false ]; then
    finding "MALFORMED history: a full git clone is required"
    return
  fi
  history=$(git log -m -p --text --no-textconv --no-ext-diff --no-renames --format= -- release-log/) || {
    finding "MALFORMED history: git log failed"
    return
  }
  printf '%s\n' "$history" | { grep -E '^-[0-9a-f]{64}  ' || true; } | sort -u >"$TMP/removed"
  local line
  while IFS= read -r line; do
    finding "REMOVED ${line#-}"
  done <"$TMP/removed"
}

cmd_check() {
  local file line hash path status code seeded=no total=0
  : >"$RESULTS"
  case "$BASE_URL" in
    https://* | http://127.0.0.1:* | http://127.0.0.1) ;;
    *)
      finding "MALFORMED base URL: $BASE_URL"
      return 1
      ;;
  esac
  check_history
  # finding() appends to $RESULTS, never to the file being read.
  # shellcheck disable=SC2094
  for file in release-log/*.sha256; do
    [ -f "$file" ] || continue
    while IFS= read -r line || [ -n "$line" ]; do
      case "$line" in '' | '#'*) continue ;; esac
      path=${line#*  }
      if ! [[ $line =~ $LINE_RE ]] || [[ $path == *..* ]] || [[ $path == /* ]]; then
        finding "MALFORMED $file: $line"
        continue
      fi
      hash=${line%%  *}
      total=$((total + 1))
      local label=MISMATCH
      if [ "$SEED" = yes ] && [ "$seeded" = no ] && [ "$file" = release-log/canary.sha256 ]; then
        seeded=yes label=SEEDED
        case "$hash" in 0*) hash="1${hash#?}" ;; *) hash="0${hash#?}" ;; esac
      fi
      status=0
      code=$(fetch "$path" "$TMP/object" </dev/null) || status=$?
      case "$code" in
        404 | 410) finding "MISSING $path" ;;
        200)
          if [ "$status" -ne 0 ]; then
            finding "UNREACHABLE $path (curl $status)"
          elif [ "$(hash_of "$TMP/object")" != "$hash" ]; then
            finding "$label $path"
          fi
          ;;
        *) finding "UNREACHABLE $path (HTTP $code, curl $status)" ;;
      esac
    done <"$file"
  done
  [ "$total" -gt 0 ] || finding "MALFORMED the release log has no entry"
  if [ "$SEED" = yes ] && [ "$seeded" = no ]; then
    finding "MALFORMED no canary entry to seed"
  fi
  [ ! -s "$RESULTS" ] || return 1
  echo "release log check: $total entries match"
}

# Opens or comments on one issue per label. A mismatch never folds into another label's issue.
report_label() { # report_label <label> <title> <finding pattern>
  local label=$1 title=$2 number body="$TMP/body"
  grep -E "^($3) " "$RESULTS" >"$TMP/matched" || return 0
  {
    [ -z "${MONITOR_OWNER_LOGIN:-}" ] || printf '@%s\n\n' "$MONITOR_OWNER_LOGIN"
    printf 'Run: %s\n\n```\n' "${RUN_URL:-unknown}"
    # Log lines are untrusted text: without backticks none can close the fence.
    head -n 50 "$TMP/matched" | tr -d '`'
    printf '```\n\nIncident procedure: docs/ops/android-sdk-incident-poisoned-version.md.\n'
  } >"$body"
  gh label create "$label" --force >/dev/null
  number=$(gh issue list --state open --label "$label" --limit 1 --json number --jq '.[0].number // empty')
  if [ -n "$number" ]; then
    gh issue comment "$number" --body-file "$body"
  elif [ -z "${MONITOR_OWNER_LOGIN:-}" ] ||
    ! gh issue create --title "$title" --label "$label" --body-file "$body" --assignee "$MONITOR_OWNER_LOGIN"; then
    gh issue create --title "$title" --label "$label" --body-file "$body"
  fi
}

cmd_report() {
  RESULTS=$1
  if [ ! -s "$RESULTS" ]; then
    RESULTS="$TMP/results"
    echo "UNREACHABLE the monitor failed without a finding" >"$RESULTS"
  fi
  report_label checksum-mismatch "Release log check failed: possible poisoned artifact" 'MISMATCH|MISSING|REMOVED|MALFORMED'
  report_label unreachable "Release log check: artifacts unreachable" 'UNREACHABLE'
  report_label seeded-test "[seeded test] checksum mismatch" 'SEEDED'
}

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
command=${1:-}
[ "$#" -gt 0 ] && shift
case "$command" in
  check)
    while [ "$#" -gt 0 ]; do
      case "$1" in
        --results) RESULTS=$2; shift 2 ;;
        --base-url) BASE_URL=${2%/}; shift 2 ;;
        --seed-mismatch) SEED=yes; shift ;;
        *) echo "unknown argument: $1" >&2; exit 2 ;;
      esac
    done
    [ -n "$RESULTS" ] || RESULTS="$TMP/results"
    cmd_check
    ;;
  report)
    [ "$#" -eq 1 ] || { echo "usage: check-release-log.sh report <results file>" >&2; exit 2; }
    cmd_report "$1"
    ;;
  *)
    echo "usage: check-release-log.sh check|report" >&2
    exit 2
    ;;
esac
