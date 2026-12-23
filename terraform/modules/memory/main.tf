################################################################################
# AgentCore Memory
################################################################################
# Short-term: the messages of each conversation
resource "aws_bedrockagentcore_memory" "this" {
  name                  = var.memory_name
  description           = "Conversations and facts, filed per user"
  event_expiry_duration = var.event_expiry_days
}

# Long-term: facts picked out of conversations. {actorId} becomes the user's ID.
# Without it, every user's facts would be filed together.
resource "aws_bedrockagentcore_memory_strategy" "facts" {
  memory_id           = aws_bedrockagentcore_memory.this.id
  name                = "facts"
  type                = "SEMANTIC"
  description         = "Lasting facts a user has mentioned"
  namespace_templates = ["/users/{actorId}/facts/"]
}
