"""Connects to LiteLLM, the LLM gateway. The agent has no permission to call Bedrock itself."""

import boto3
from strands.models.anthropic import AnthropicModel

from app.config import Config


def build_model(config: Config) -> AnthropicModel:
    # LiteLLM accepts the Anthropic Messages format, so the normal Anthropic client works.
    secrets = boto3.client("secretsmanager", region_name=config.region)
    api_key = secrets.get_secret_value(SecretId=config.llm_api_key_secret_arn)["SecretString"]
    return AnthropicModel(
        # One retry of 120 seconds each stays inside the 300 seconds that client/chat.py waits.
        client_args={"base_url": config.llm_base_url, "api_key": api_key, "timeout": 120.0, "max_retries": 1},
        model_id=config.llm_model_id,
        max_tokens=config.llm_max_output_tokens,
    )
