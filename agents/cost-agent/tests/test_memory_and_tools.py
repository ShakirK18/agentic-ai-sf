"""Users must never share memory or rights."""

from app import config as settings
from app.identity import user_from_headers
from app.memory import memory_config, open_memory
from app.tools import connect_tools

SESSION = "the-same-session-id-for-both-users-0001"


def test_two_users_with_the_same_session_id_stay_apart(headers_for):
    config = settings.load()
    alice, bob = (memory_config(config, user_from_headers(headers_for(name)), SESSION) for name in ("alice", "bob"))
    assert (alice.actor_id, alice.session_id) != (bob.actor_id, bob.session_id)
    [namespace] = alice.retrieval_config
    assert namespace.format(actorId=alice.actor_id) == "/users/alice/facts/"
    assert namespace.format(actorId=bob.actor_id) == "/users/bob/facts/"


def test_every_call_to_memory_names_the_right_user(headers_for, monkeypatch):
    """Uses the real library with a recorder in place of AWS."""
    from botocore.client import BaseClient

    calls = []

    def record(self, operation, parameters):
        calls.append((operation, parameters))
        if operation == "CreateEvent":
            return {"event": {"eventId": "e1"}}
        return {"events": [], "memoryRecordSummaries": []}

    monkeypatch.setattr(BaseClient, "_make_api_call", record)
    open_memory(settings.load(), user_from_headers(headers_for("alice")), SESSION)

    written = {p["actorId"] for op, p in calls if op == "CreateEvent"}
    assert written == {"alice"}
    # The library also looks for records in its own older format, filed under the
    # session ID. That is never another user's ID.
    assert {p["actorId"] for _, p in calls} <= {"alice", f"session_{SESSION}"}


def test_gateway_receives_the_users_own_token(headers_for, monkeypatch):
    seen = []
    monkeypatch.setattr("app.tools.MCPClient", lambda **kw: seen.append(kw))
    for name in ("alice", "bob"):
        connect_tools(settings.load(), user_from_headers(headers_for(name)))
    assert [call["headers"] for call in seen] == [headers_for("alice"), headers_for("bob")]
