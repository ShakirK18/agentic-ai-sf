import http.client
import importlib.util
import io
import json
import pathlib
import socket
import sys
import threading
import urllib.error
import urllib.parse
import urllib.request

import pytest

spec = importlib.util.spec_from_file_location("chat", pathlib.Path(__file__).parents[1] / "chat.py")
chat = importlib.util.module_from_spec(spec)
spec.loader.exec_module(chat)

CONFIG = {
    "region": "eu-west-1",
    "agents": {"cost-agent": "arn:aws:bedrock-agentcore:eu-west-1:111122223333:runtime/abc-123"},
    "discovery_url": "https://idp.example/.well-known/openid-configuration",
    "client_id": "client-1",
    "scopes": "openid profile",
}


def test_question_is_sent_correctly(monkeypatch):
    sent = {}

    def fake(request, timeout):
        sent["request"] = request
        return io.BytesIO(b'{"answer": "hi", "tools_used": []}')

    monkeypatch.setattr(urllib.request, "urlopen", fake)
    session = chat.new_session()
    assert chat.ask(CONFIG, "token-1", "hello", session)["answer"] == "hi"

    request = sent["request"]
    assert "runtime%2Fabc-123/invocations?qualifier=prod" in request.full_url
    assert request.get_header("Authorization") == "Bearer token-1"
    assert json.loads(request.data) == {"prompt": "hello"}
    assert len(session) >= 33


def test_errors_are_readable(monkeypatch):
    def fake(request, timeout):
        raise urllib.error.HTTPError("https://x", 401, "no", {}, io.BytesIO(b"expired"))

    monkeypatch.setattr(urllib.request, "urlopen", fake)
    with pytest.raises(chat.ChatError, match="401.*restart"):
        chat.ask(CONFIG, "t", "hello", chat.new_session())


def test_wrong_state_is_refused():
    with pytest.raises(chat.ChatError, match="match"):
        chat.read_code({"code": "c", "state": "other"}, "expected")


def test_provider_error_is_shown():
    with pytest.raises(chat.ChatError, match="not allowed"):
        chat.read_code({"error": "x", "error_description": "not allowed"}, "s")


def test_whole_sign_in(monkeypatch):
    """A fake browser and a fake provider around the real local callback server."""
    real_open = urllib.request.urlopen
    asked = {}

    def browser(address):
        query = dict(urllib.parse.parse_qsl(urllib.parse.urlparse(address).query))
        asked.update(query)
        back = chat.CALLBACK + "?" + urllib.parse.urlencode({"code": "the-code", "state": query["state"]})
        threading.Thread(target=lambda: real_open(back.replace("localhost", "127.0.0.1"), timeout=5).read()).start()

    def provider(url, data=None, timeout=None):
        if url == CONFIG["discovery_url"]:
            return io.BytesIO(json.dumps({"authorization_endpoint": "https://idp.example/auth", "token_endpoint": "https://idp.example/token"}).encode())
        asked["form"] = dict(urllib.parse.parse_qsl(data.decode()))
        return io.BytesIO(b'{"access_token": "ACCESS", "id_token": "ID"}')

    monkeypatch.setattr(chat.webbrowser, "open", browser)
    monkeypatch.setattr(urllib.request, "urlopen", provider)
    assert chat.sign_in(CONFIG) == "ACCESS"

    import base64
    import hashlib

    hashed = base64.urlsafe_b64encode(hashlib.sha256(asked["form"]["code_verifier"].encode()).digest()).rstrip(b"=").decode()
    assert asked["code_challenge"] == hashed and asked["code_challenge_method"] == "S256"
    assert asked["form"]["code"] == "the-code"


@pytest.mark.parametrize("problem", [http.client.RemoteDisconnected("closed"), ConnectionResetError(), urllib.error.URLError("offline")])
def test_network_problems_are_readable(monkeypatch, problem):
    def fake(*args, **kwargs):
        raise problem

    monkeypatch.setattr(urllib.request, "urlopen", fake)
    with pytest.raises(chat.ChatError, match="Could not reach the agent"):
        chat.ask(CONFIG, "t", "hello", chat.new_session())
    with pytest.raises(chat.ChatError, match="Could not reach the sign-in service"):
        chat.sign_in(CONFIG)


def test_silent_connection_does_not_block_sign_in(monkeypatch):
    """Browsers open spare connections. The answer also arrives before open() returns."""
    spare = []

    def browser(address):
        spare.append(socket.create_connection(("127.0.0.1", 8765)))
        urllib.request.urlopen("http://127.0.0.1:8765/callback?code=c&state=s", timeout=5).read()

    monkeypatch.setattr(chat.webbrowser, "open", browser)
    assert chat.sign_in_with_browser("https://idp.example") == {"code": "c", "state": "s"}
    spare[0].close()


def test_port_in_use_is_readable(monkeypatch):
    monkeypatch.setattr(chat.webbrowser, "open", lambda address: pytest.fail("browser opened too early"))
    with socket.create_server(("127.0.0.1", 8765)):
        with pytest.raises(chat.ChatError, match="8765"):
            chat.sign_in_with_browser("https://idp.example")


@pytest.mark.parametrize("content", [None, "", "{"])
def test_missing_or_broken_config_says_how_to_create_it(tmp_path, content):
    path = tmp_path / "config.json"
    if content is not None:
        path.write_text(content)
    with pytest.raises(chat.ChatError, match="terraform"):
        chat.load_config(path)


def test_unknown_agent_is_refused_before_sign_in(tmp_path, monkeypatch):
    path = tmp_path / "config.json"
    path.write_text(json.dumps(CONFIG))
    monkeypatch.setattr(sys, "argv", ["chat.py", "--config", str(path), "--agent", "typo"])
    monkeypatch.setattr(chat, "sign_in", lambda config: pytest.fail("signed in first"))
    with pytest.raises(chat.ChatError, match="cost-agent"):
        chat.main()
