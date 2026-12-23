import json

import pytest
from starlette.testclient import TestClient

from app import main

SESSION = {"X-Amzn-Bedrock-AgentCore-Runtime-Session-Id": "s" * 36}


@pytest.fixture
def client():
    return TestClient(main.app)


@pytest.fixture
def ran(monkeypatch):
    calls = []

    def fake(prompt, user, session_id):
        calls.append((prompt, user, session_id))
        return "It cost $9,000.", ["cost-reader___get_costs"]

    monkeypatch.setattr(main, "run_agent", fake)
    return calls


def test_answers(client, ran, headers_for, capsys):
    response = client.post("/invocations", json={"prompt": "October?"}, headers={**SESSION, **headers_for("alice")})
    assert response.status_code == 200
    assert response.json() == {"answer": "It cost $9,000.", "tools_used": ["cost-reader___get_costs"]}

    line = next(json.loads(x) for x in capsys.readouterr().out.splitlines() if "request_finished" in x)
    assert line["user"] == "alice" and line["tools"] == "cost-reader___get_costs"
    assert "October" not in json.dumps(line)


def test_user_id_in_the_body_is_ignored(client, ran, headers_for):
    body = {"prompt": "hi", "user_id": "bob", "actor_id": "bob", "actorId": "bob", "sub": "bob"}
    client.post("/invocations", json=body, headers={**SESSION, **headers_for("alice")})
    [(prompt, user, _)] = ran
    assert user.actor_id == "alice"
    assert prompt == "hi"


def test_user_id_header_is_ignored(client, ran, headers_for):
    extra = {"X-Amzn-Bedrock-AgentCore-Runtime-User-Id": "bob"}
    client.post("/invocations", json={"prompt": "hi"}, headers={**SESSION, **extra, **headers_for("alice")})
    assert ran[0][1].actor_id == "alice"


def test_no_token_is_refused(client, ran):
    assert client.post("/invocations", json={"prompt": "hi"}, headers=SESSION).status_code == 401
    assert ran == []


@pytest.mark.parametrize("body", [{}, {"prompt": " "}, {"prompt": 5}, ["prompt"], {"prompt": "x" * 4001}])
def test_bad_prompts_are_refused(client, ran, headers_for, body):
    assert client.post("/invocations", json=body, headers={**SESSION, **headers_for("alice")}).status_code == 400
    assert ran == []


def test_missing_session_is_refused(client, ran, headers_for):
    assert client.post("/invocations", json={"prompt": "hi"}, headers=headers_for("alice")).status_code == 400


def test_internal_errors_are_logged_but_not_shown_to_the_caller(client, headers_for, monkeypatch, capsys):
    def broken(*args):
        raise RuntimeError("secret internal address")

    monkeypatch.setattr(main, "run_agent", broken)
    response = client.post("/invocations", json={"prompt": "hi"}, headers={**SESSION, **headers_for("alice")})
    assert response.status_code == 500
    assert "secret" not in response.text

    # The alarm counts these lines.
    line = next(json.loads(x) for x in capsys.readouterr().out.splitlines() if '"request_failed"' in x)
    assert line["event"] == "request_failed" and line["error"] == "RuntimeError"
    assert "secret" not in json.dumps(line)


def test_run_agent_end_to_end_with_fakes(monkeypatch, headers_for):
    """Runs the real agent loop: the model asks for a tool, gets a result, then answers."""
    from contextlib import nullcontext

    from strands import tool
    from strands.models.model import Model

    from app.identity import user_from_headers

    @tool
    def get_costs(month: str) -> str:
        """Costs."""
        return "9000"

    class ScriptedModel(Model):
        turn = 0

        def update_config(self, **kw): ...
        def get_config(self):
            return {}

        async def structured_output(self, *a, **k):
            yield {}

        async def stream(self, messages, *args, **kwargs):
            self.turn += 1
            yield {"messageStart": {"role": "assistant"}}
            if self.turn == 1:
                yield {"contentBlockStart": {"start": {"toolUse": {"name": "get_costs", "toolUseId": "1"}}}}
                yield {"contentBlockDelta": {"delta": {"toolUse": {"input": '{"month": "2026-10"}'}}}}
                reason = "tool_use"
            else:
                yield {"contentBlockStart": {"start": {}}}
                yield {"contentBlockDelta": {"delta": {"text": "It cost $9,000."}}}
                reason = "end_turn"
            yield {"contentBlockStop": {}}
            yield {"messageStop": {"stopReason": reason}}

    model = ScriptedModel()
    monkeypatch.setattr(main, "open_memory", lambda *a: nullcontext(None))
    monkeypatch.setattr(main, "connect_tools", lambda *a: nullcontext(None))
    monkeypatch.setattr(main, "list_tools", lambda gateway: [get_costs])
    monkeypatch.setattr(main, "build_model", lambda config: model)

    answer, used = main.run_agent("October?", user_from_headers(headers_for("alice")), "s" * 36)
    assert answer == "It cost $9,000."
    assert used == ["get_costs"]


def test_server_listens_where_runtime_can_reach_it(monkeypatch):
    import runpy

    from bedrock_agentcore.runtime import BedrockAgentCoreApp

    started = {}
    monkeypatch.setattr(BedrockAgentCoreApp, "run", lambda self, **kw: started.update(kw))
    runpy.run_path(main.__file__, run_name="__main__")
    assert started == {"host": "0.0.0.0", "port": 8080}
