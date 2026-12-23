permit(
  principal is AgentCore::OAuthUser,
  action in [
    AgentCore::Action::"cost-reader___get_costs",
    AgentCore::Action::"cost-reader___compare_months"
  ],
  resource == AgentCore::Gateway::"${gateway_arn}"
);
