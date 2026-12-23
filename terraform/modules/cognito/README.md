# cognito

Creates a **Cognito user pool** with a hosted sign-in page, an app client for `client/chat.py` and an `admins` group. The runtime and the tool gateway use its `discovery_url` and `client_id` to check users' tokens.

## Usage

```hcl
module "cognito" {
  source = "./modules/cognito"

  name          = "my-agent"
  domain_prefix = "my-agent-${data.aws_caller_identity.current.account_id}"
  callback_urls = ["http://localhost:8765/callback"]
}
```

## Notes

- **Users are created by hand,** so their passwords never enter the Terraform state. See [the deployment guide](../../README.md#3-create-users).
- **Admins:** members of the `admins` group get `cognito:groups: ["admins"]` in their token. The Cedar policy `allow_admin_delete` looks for that.
- **Test sign-in:** `evals/run.py` can sign in with a password through Cognito's admin API. That needs AWS credentials for this account, so it doesn't open a way in for others.
- **No client secret:** a script on a laptop can't keep one, so the client uses PKCE.
- **MFA** is optional. Consider requiring it in production.
- **Destroying** the pool deletes every user.

## Requirements

| Name | Version   |
| ---- | --------- |
| aws  | >= 6.75.0 |

## Resources

| Name                                |
| ----------------------------------- |
| `aws_cognito_user_group.admins`     |
| `aws_cognito_user_pool.this`        |
| `aws_cognito_user_pool_client.chat` |
| `aws_cognito_user_pool_domain.this` |

## Inputs

| Name            | Description                                                                                    | Type           | Default  |
| --------------- | ---------------------------------------------------------------------------------------------- | -------------- | -------- |
| `callback_urls` | Where the browser returns to after sign-in. Must match the client exactly.                     | `list(string)` | required |
| `domain_prefix` | First part of the sign-in page address. Must be unique across all AWS customers in the region. | `string`       | required |
| `name`          | Name of the user pool, and prefix for the app client.                                          | `string`       | required |

## Outputs

| Name            | Description                                                                |
| --------------- | -------------------------------------------------------------------------- |
| `client_id`     | ID of the app client. The runtime and tool gateway accept only its tokens. |
| `discovery_url` | OpenID configuration address, used to check users' tokens.                 |
| `user_pool_id`  | ID of the user pool.                                                       |
