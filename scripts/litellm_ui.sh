#!/usr/bin/env bash
# Opens a private tunnel to LiteLLM, so that its UI works at http://127.0.0.1:4000/ui.
# Needs the AWS CLI, the Session Manager plugin, jq and a deployed environment.
set -euo pipefail
cd "$(dirname "$0")/../terraform"

config=$(terraform output -json litellm)
export AWS_REGION; AWS_REGION=$(jq -r .region <<<"$config")
cluster=$(jq -r .cluster <<<"$config")
secret=$(jq -r .master_key_secret <<<"$config")

task=$(aws ecs list-tasks --cluster "$cluster" --service-name litellm --desired-status RUNNING \
  --query 'taskArns[0]' --output text)
if [ -z "$task" ] || [ "$task" = None ]; then
  echo "LiteLLM isn't running in $cluster. Look at its logs." >&2
  exit 1
fi
container=$(aws ecs describe-tasks --cluster "$cluster" --tasks "$task" \
  --query "tasks[0].containers[?name=='litellm'].runtimeId | [0]" --output text)

cat <<EOF
LiteLLM UI:  http://127.0.0.1:4000/ui
Username:    admin
Password:    aws secretsmanager get-secret-value --region $AWS_REGION --secret-id $secret --query SecretString --output text

Keep this running while you use the UI. Press Ctrl+C to stop.
EOF

exec aws ssm start-session --target "ecs:${cluster}_${task##*/}_${container}" \
  --document-name AWS-StartPortForwardingSession \
  --parameters portNumber=4000,localPortNumber=4000
