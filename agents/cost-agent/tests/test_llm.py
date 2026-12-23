import asyncio
import http.server
import json
import threading

import boto3
import pytest

from app import config as settings
from app.llm import build_model


def test_requests_go_to_litellm_with_the_key_from_secrets_manager(monkeypatch):
    """Runs the whole client against a small local server, to catch wiring mistakes."""
    seen = {}

    class Secrets:
        def get_secret_value(self, SecretId):
            assert SecretId == "arn:secret"
            return {"SecretString": "sk-test"}

    class LiteLlm(http.server.BaseHTTPRequestHandler):
        def do_POST(self):
            body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
            seen.update(path=self.path, key=self.headers["Authorization"], model=body["model"])
            answer = json.dumps({"type": "error", "error": {"type": "invalid_request_error", "message": "stop here"}}).encode()
            self.send_response(400)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(answer)))
            self.end_headers()
            self.wfile.write(answer)

        def log_message(self, *args):
            pass

    monkeypatch.setattr(boto3, "client", lambda *args, **kwargs: Secrets())
    with http.server.HTTPServer(("127.0.0.1", 0), LiteLlm) as server:
        threading.Thread(target=server.serve_forever, daemon=True).start()
        monkeypatch.setenv("LLM_BASE_URL", f"http://127.0.0.1:{server.server_port}")
        model = build_model(settings.load())

        async def call():
            async for _ in model.stream([{"role": "user", "content": [{"text": "hi"}]}]):
                pass

        with pytest.raises(Exception, match="stop here"):
            asyncio.run(call())
        server.shutdown()

    assert seen == {"path": "/v1/messages", "key": "Bearer sk-test", "model": "claude-sonnet"}
