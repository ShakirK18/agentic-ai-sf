#!/usr/bin/env bash
# Run once for each environment, as an AWS administrator: scripts/setup_github.sh test
# Creates the state bucket and a role that this repo's GitHub Actions can use without a
# stored AWS key. It is safe to run again. AWS CloudShell has everything it needs.
set -euo pipefail

environment=${1:?Name the environment, for example: scripts/setup_github.sh test}
cd "$(dirname "$0")/../environments"

# The numbers are GitHub's permanent IDs for the owner and the repo, so nobody can get in by
# reusing the names. They come from https://api.github.com/repos/ShakirK18/agentic-ai-sf
subject="repo:ShakirK18@67796671/agentic-ai-sf@1505447753:environment:$environment"
role="github-deploy-cost-agent-$environment"

setting() { sed -n "s/^$1 *= *\"\([^\"]*\)\".*/\1/p" "$environment.tfbackend"; }
bucket=$(setting bucket)
region=$(setting region)
if [[ $bucket == CHANGE-ME* ]]; then
  echo "Set 'bucket' in environments/$environment.tfbackend to a name of your choice first." >&2
  exit 1
fi
account=$(aws sts get-caller-identity --query Account --output text)

# head-bucket also fails for someone else's bucket. Creating it then fails too, with a clear message.
if ! aws s3api head-bucket --bucket "$bucket" --expected-bucket-owner "$account" 2>/dev/null; then
  aws s3api create-bucket --bucket "$bucket" --region "$region" \
    --create-bucket-configuration "LocationConstraint=$region" >/dev/null
  aws s3api put-bucket-versioning --bucket "$bucket" --versioning-configuration Status=Enabled
  echo "Created the state bucket $bucket"
fi

provider="arn:aws:iam::$account:oidc-provider/token.actions.githubusercontent.com"
if ! aws iam get-open-id-connect-provider --open-id-connect-provider-arn "$provider" >/dev/null 2>&1; then
  aws iam create-open-id-connect-provider --url https://token.actions.githubusercontent.com \
    --client-id-list sts.amazonaws.com >/dev/null
  echo "Allowed GitHub Actions to sign in to this account"
fi

# Only jobs in this repo that use this GitHub environment can take the role
trust=$(cat <<JSON
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Principal": { "Federated": "$provider" },
    "Action": "sts:AssumeRoleWithWebIdentity",
    "Condition": { "StringEquals": {
      "token.actions.githubusercontent.com:aud": "sts.amazonaws.com",
      "token.actions.githubusercontent.com:sub": "$subject"
    } }
  }]
}
JSON
)
if aws iam get-role --role-name "$role" >/dev/null 2>&1; then
  aws iam update-assume-role-policy --role-name "$role" --policy-document "$trust"
else
  aws iam create-role --role-name "$role" --assume-role-policy-document "$trust" \
    --max-session-duration 7200 >/dev/null
fi

# Everything except IAM, plus IAM for roles whose names start with cost-agent or cost_agent
aws iam attach-role-policy --role-name "$role" --policy-arn arn:aws:iam::aws:policy/PowerUserAccess
aws iam put-role-policy --role-name "$role" --policy-name manage-cost-agent-roles --policy-document "$(cat <<JSON
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Action": [
      "iam:CreateRole", "iam:DeleteRole", "iam:GetRole", "iam:UpdateRole", "iam:UpdateRoleDescription",
      "iam:UpdateAssumeRolePolicy", "iam:PassRole", "iam:TagRole", "iam:UntagRole", "iam:ListRoleTags",
      "iam:PutRolePolicy", "iam:GetRolePolicy", "iam:DeleteRolePolicy", "iam:ListRolePolicies",
      "iam:ListAttachedRolePolicies", "iam:ListInstanceProfilesForRole"
    ],
    "Resource": ["arn:aws:iam::$account:role/cost-agent-*", "arn:aws:iam::$account:role/cost_agent_*"]
  }]
}
JSON
)"

echo "Ready. In GitHub, add this to the '$environment' environment as the secret AWS_DEPLOY_ROLE_ARN:"
echo "arn:aws:iam::$account:role/$role"
