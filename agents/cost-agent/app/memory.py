"""Loads and saves what the agent remembers about one user."""

from bedrock_agentcore.memory.integrations.strands.config import AgentCoreMemoryConfig, RetrievalConfig
from bedrock_agentcore.memory.integrations.strands.session_manager import AgentCoreMemorySessionManager

from app.config import Config
from app.identity import User


def memory_config(config: Config, user: User, session_id: str) -> AgentCoreMemoryConfig:
    # It takes a User, not a string, so nobody can pass in an ID from the request body by
    # mistake. Every read and write below is filed under user.actor_id. Someone who
    # guesses another person's session ID still finds nothing.
    return AgentCoreMemoryConfig(
        memory_id=config.memory_id,
        actor_id=user.actor_id,
        session_id=session_id,
        # Facts from earlier conversations. The library fills in {actorId}.
        retrieval_config={config.memory_facts_namespace: RetrievalConfig(top_k=5, relevance_score=0.5)},
    )


def open_memory(config: Config, user: User, session_id: str) -> AgentCoreMemorySessionManager:
    return AgentCoreMemorySessionManager(memory_config(config, user, session_id), region_name=config.region)
