permit(
  principal is AgentCore::OAuthUser,
  action == AgentCore::Action::"storage-admin___delete_bucket",
  resource == AgentCore::Gateway::"${gateway_arn}"
)
when {
  principal.hasTag("cognito:groups") &&
  principal.getTag("cognito:groups") like "*\"admins\"*"
};
