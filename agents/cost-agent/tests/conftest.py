import jwt
import pytest


@pytest.fixture(autouse=True)
def environment(monkeypatch):
    for name, value in {
        "AWS_REGION": "eu-west-1",
        "AWS_ACCESS_KEY_ID": "test",
        "AWS_SECRET_ACCESS_KEY": "test",
        "AWS_SESSION_TOKEN": "test-session",
        "AWS_EC2_METADATA_DISABLED": "true",
        # Never read the developer's own AWS settings.
        "AWS_CONFIG_FILE": "/dev/null",
        "AWS_SHARED_CREDENTIALS_FILE": "/dev/null",
        "TOOL_GATEWAY_URL": "https://tools.example/mcp",
        "MEMORY_ID": "memory-1234567890",
        "MEMORY_FACTS_NAMESPACE": "/users/{actorId}/facts/",
        "LLM_BASE_URL": "http://llm.example",
        "LLM_MODEL_ID": "claude-sonnet",
        "LLM_API_KEY_SECRET_ARN": "arn:secret",
    }.items():
        monkeypatch.setenv(name, value)
    monkeypatch.delenv("AWS_PROFILE", raising=False)


@pytest.fixture
def headers_for():
    def make(subject, **claims):
        token = jwt.encode({"sub": subject, **claims}, "a-test-key-that-is-long-enough-for-hs256", algorithm="HS256")
        return {"Authorization": f"Bearer {token}"}

    return make
