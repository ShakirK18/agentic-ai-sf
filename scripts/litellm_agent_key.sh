#!/usr/bin/env bash
# Registers the agent's key in LiteLLM, with its limits. Run it once after the first
# deployment, and again to change the limits or after making a new key.
# Needs the tunnel from litellm_ui.sh, open in another terminal.
set -euo pipefail

limits='{
  "models": ["claude-sonnet"],
  "rpm_limit": 30,
  "tpm_limit": 100000,
  "max_budget": 5,
  "budget_duration": "1d"
}'

url=http://127.0.0.1:4000
cd "$(dirname "$0")/../terraform"
config=$(terraform output -json litellm)

secret() {
  aws secretsmanager get-secret-value --region "$(jq -r .region <<<"$config")" \
    --secret-id "$(jq -r ".$1" <<<"$config")" --query SecretString --output text
}
master_key=$(secret master_key_secret)
agent_key=$(secret agent_key_secret)

# Sends JSON from standard input, and prints the HTTP status. The keys are passed through
# pipes, not as arguments, so that other programs on this computer can't see them.
call() {
  curl --silent --show-error --output "$answer" --write-out '%{http_code}' --json @- \
    --config <(printf 'header = "Authorization: Bearer %s"\n' "$master_key") "$url$1"
}
answer=$(mktemp)
trap 'rm -f "$answer"' EXIT

body() { AGENT_KEY="$agent_key" jq -n --argjson limits "$limits" '$limits + {key: env.AGENT_KEY}'; }

status=$(body | call /key/update)
if [ "$status" != 200 ]; then
  # Not registered yet. Remove an older key with the same name first, if there is one.
  echo '{"key_aliases": ["cost-agent"]}' | call /key/delete >/dev/null
  status=$(body | jq '. + {key_alias: "cost-agent"}' | call /key/generate)
fi

if [ "$status" != 200 ]; then
  echo "LiteLLM answered with HTTP $status:" >&2
  jq -r '.error.message // .' "$answer" >&2
  exit 1
fi
echo "The agent's key is ready. Limits:"
jq . <<<"$limits"
