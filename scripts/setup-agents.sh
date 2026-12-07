#!/usr/bin/env bash
# Points the Hermes profiles of team/agents.tsv at this repository and at Slack. Idempotent.
#
# Usage:
#   PIPELINE_SLACK_HUMANS=<MemberID>[,<MemberID>...] PIPELINE_SLACK_CHANNEL=<ChannelID> scripts/setup-agents.sh
#
# Optional:
#   PIPELINE_KEYS_DIR             where secrets live, outside the repository   [~/lab/pipeline-keys]
#   PIPELINE_PROFILE_MAP          agent:hermes-profile pairs when names differ  [] e.g. "architect:arquiteto"
#   PIPELINE_SLACK_BUSINESS_OWNER Slack member id of each role owner            [first of PIPELINE_SLACK_HUMANS]
#   PIPELINE_SLACK_UX_OWNER
#   PIPELINE_SLACK_ARCHITECTURE_OWNER
#
# Secrets expected in $PIPELINE_KEYS_DIR (never in the repository):
#   slack-<agent>.env    SLACK_BOT_TOKEN=xoxb-…  and  SLACK_APP_TOKEN=xapp-…   (one Slack app per agent)
#   slack-pipeline.env   SLACK_BOT_TOKEN=xoxb-…  (the notifier app used by the GitHub workflow; optional here)
#   github.env           GH_TOKEN=…
set -euo pipefail
export PATH="$HOME/.local/bin:$PATH"
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
: "${PIPELINE_SLACK_HUMANS:?set PIPELINE_SLACK_HUMANS to the Slack member ids of the people}"
: "${PIPELINE_SLACK_CHANNEL:?set PIPELINE_SLACK_CHANNEL to the Slack channel id}"
KEYS="${PIPELINE_KEYS_DIR:-$HOME/lab/pipeline-keys}"
FIRST_HUMAN="${PIPELINE_SLACK_HUMANS%%,*}"
tok_of() { grep -m1 "^$2=" "$1" | cut -d= -f2- | tr -d '[:space:]"'"'"; }
slack_uid() { curl -s -m 20 -H "Authorization: Bearer $1" https://slack.com/api/auth.test \
  | python3 -c 'import sys,json; d=json.load(sys.stdin); print(d.get("user_id","") if d.get("ok") else "")'; }
profile_of() { local a="$1" pair; for pair in ${PIPELINE_PROFILE_MAP:-}; do [[ "${pair%%:*}" == "$a" ]] && { echo "${pair#*:}"; return; }; done; echo "$a"; }

mapfile -t ROWS < <(grep -v -E '^\s*(#|$)' "$REPO_DIR/team/agents.tsv")

echo "== 1. Slack identity of each agent =="
declare -A UID_OF HANDLE_OF
BOTS=""
for row in "${ROWS[@]}"; do
  IFS=$'\t' read -r agent handle _ <<<"$row"
  tok="$KEYS/slack-$agent.env"
  [[ -f "$tok" ]] || { echo "  $agent: no tokens ($tok) - skipped"; continue; }
  uid="$(slack_uid "$(tok_of "$tok" SLACK_BOT_TOKEN)")"
  [[ -n "$uid" ]] || { echo "  $agent: token refused by Slack - skipped"; continue; }
  UID_OF[$agent]="$uid"; HANDLE_OF[$agent]="$handle"; BOTS+=",$uid"
  echo "  $agent: @$handle = $uid"
done
if [[ -f "$KEYS/slack-pipeline.env" ]]; then
  nuid="$(slack_uid "$(tok_of "$KEYS/slack-pipeline.env" SLACK_BOT_TOKEN)")"
  [[ -n "$nuid" ]] && { BOTS+=",$nuid"; echo "  notifier app = $nuid"; }
else
  echo "  notifier app: no $KEYS/slack-pipeline.env yet (hold-closed notifications will be ignored)"
fi

echo "== 2. Hermes profiles =="
for row in "${ROWS[@]}"; do
  IFS=$'\t' read -r agent handle _ <<<"$row"
  [[ -n "${UID_OF[$agent]:-}" ]] || continue
  profile="$(profile_of "$agent")"
  home="$HOME/.hermes/profiles/$profile"
  [[ -d "$home" ]] || { echo "  $agent: Hermes profile '$profile' does not exist - skipped"; continue; }

  sed -e "s|{{REPO_DIR}}|$REPO_DIR|g" "$REPO_DIR/agents/$agent/SOUL.md" > "$home/SOUL.md"
  hermes -p "$profile" config set terminal.cwd "$REPO_DIR" >/dev/null

  tok="$KEYS/slack-$agent.env"
  envf="$home/.env"; touch "$envf"; chmod 600 "$envf"
  sed -i -E '/^(SLACK_[A-Z_]+|PIPELINE_KEYS_DIR)=/d; /^# --- (Slack gateway|Pipeline)/d' "$envf"
  cat >> "$envf" <<EOF
# --- Pipeline (written by scripts/setup-agents.sh) ---
SLACK_BOT_TOKEN=$(tok_of "$tok" SLACK_BOT_TOKEN)
SLACK_APP_TOKEN=$(tok_of "$tok" SLACK_APP_TOKEN)
SLACK_ALLOWED_USERS=$PIPELINE_SLACK_HUMANS$BOTS
SLACK_ALLOWED_CHANNELS=$PIPELINE_SLACK_CHANNEL
SLACK_ALLOW_BOTS=mentions
SLACK_HOME_CHANNEL=$PIPELINE_SLACK_CHANNEL
PIPELINE_KEYS_DIR=$KEYS
EOF
  hermes -p "$profile" config set slack.require_mention true >/dev/null
  hermes -p "$profile" config set slack.strict_mention true >/dev/null

  for old in "$home"/plugins/*; do   # earlier lab plugin doing the same job
    [[ "$(basename "$old")" == mencoes-slack ]] && { hermes -p "$profile" plugins disable mencoes-slack >/dev/null 2>&1 || true; rm -rf "$old"; }
  done
  pdir="$home/plugins/slack-mentions"; mkdir -p "$pdir"
  cp "$REPO_DIR/hermes-plugins/slack-mentions/plugin.yaml" "$REPO_DIR/hermes-plugins/slack-mentions/__init__.py" "$pdir/"
  {
    for other in "${ROWS[@]}"; do
      IFS=$'\t' read -r oa oh _ <<<"$other"
      [[ "$oa" != "$agent" && -n "${UID_OF[$oa]:-}" ]] && printf '%s\t%s\n' "$oh" "${UID_OF[$oa]}"
    done
    printf 'BusinessOwner\t%s\n' "${PIPELINE_SLACK_BUSINESS_OWNER:-$FIRST_HUMAN}"
    printf 'UXOwner\t%s\n' "${PIPELINE_SLACK_UX_OWNER:-$FIRST_HUMAN}"
    printf 'ArchitectureOwner\t%s\n' "${PIPELINE_SLACK_ARCHITECTURE_OWNER:-$FIRST_HUMAN}"
  } | python3 -c '
import sys, json
mentions = dict(l.rstrip("\n").split("\t") for l in sys.stdin if l.strip())
json.dump({"mentions": mentions, "self": sys.argv[2], "github_token_file": sys.argv[3]},
          open(sys.argv[1], "w", encoding="utf-8"), indent=2)' "$pdir/config.json" "${UID_OF[$agent]}" "$KEYS/github.env"
  chmod 600 "$pdir/config.json"
  hermes -p "$profile" plugins enable slack-mentions >/dev/null 2>&1 || echo "  $agent: WARNING - could not enable the slack-mentions plugin"
  echo "  $agent: profile '$profile' -> SOUL.md, working directory, Slack and plugin set"
done
echo "== done. Restart the gateway. =="
