import pytest

from app.identity import NotSignedIn, user_from_headers


def test_user_id_is_the_sub_claim(headers_for):
    assert user_from_headers(headers_for("alice-id")).actor_id == "alice-id"


def test_header_name_can_be_any_case(headers_for):
    value = headers_for("alice-id")["Authorization"]
    assert user_from_headers({"authorization": value}).actor_id == "alice-id"


@pytest.mark.parametrize("headers", [None, {}, {"Authorization": "Basic abc"}, {"Authorization": "Bearer "}, {"Authorization": "Bearer junk"}])
def test_no_usable_token_is_refused(headers):
    with pytest.raises(NotSignedIn):
        user_from_headers(headers)


@pytest.mark.parametrize("subject", ["", None, 7])
def test_missing_or_odd_sub_is_refused(headers_for, subject):
    import base64
    import json

    # Built by hand, because the library refuses to create such a token.
    def part(data):
        return base64.urlsafe_b64encode(json.dumps(data).encode()).rstrip(b"=").decode()

    token = f"{part({'alg': 'HS256'})}.{part({'sub': subject})}.x"
    with pytest.raises(NotSignedIn):
        user_from_headers({"Authorization": f"Bearer {token}"})


@pytest.mark.parametrize("subject", ["person@example.com", "bob/facts/../alice", "{actorId}", "a b"])
def test_unsafe_ids_are_hashed(headers_for, subject):
    actor = user_from_headers(headers_for(subject)).actor_id
    assert actor.startswith("h-") and len(actor) == 66
    assert subject not in actor


def test_token_is_not_printed(headers_for):
    user = user_from_headers(headers_for("alice-id"))
    assert user.token not in repr(user)
