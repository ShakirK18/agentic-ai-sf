"""Settings, all from environment variables that terraform/runtime.tf sets."""

import os
from dataclasses import dataclass


@dataclass(frozen=True)
class Config:
    region: str
    tool_gateway_url: str
    memory_id: str
    memory_facts_namespace: str
    llm_base_url: str
    llm_model_id: str
    llm_max_output_tokens: int
    llm_api_key_secret_arn: str


def load() -> Config:
    # A missing setting raises KeyError at start-up. That's better than a strange
    # failure halfway through a user's question.
    env = os.environ
    return Config(
        region=env.get("AWS_REGION", "eu-west-1"),
        tool_gateway_url=env["TOOL_GATEWAY_URL"],
        memory_id=env["MEMORY_ID"],
        memory_facts_namespace=env["MEMORY_FACTS_NAMESPACE"],
        llm_base_url=env["LLM_BASE_URL"],
        llm_model_id=env["LLM_MODEL_ID"],
        llm_max_output_tokens=int(env.get("LLM_MAX_OUTPUT_TOKENS", "4096")),
        llm_api_key_secret_arn=env["LLM_API_KEY_SECRET_ARN"],
    )
