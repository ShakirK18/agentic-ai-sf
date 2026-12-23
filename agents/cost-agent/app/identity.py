"""Works out who the user is. This file is what keeps users' memories apart.

The rule: the user ID comes only from the token, never from the request body. Anyone can
type any user ID into a request body. Nobody can change a token without breaking its
signature.
"""

import hashlib
import re
from dataclasses import dataclass, field

import jwt


class NotSignedIn(Exception):
    """The request has no usable token."""


@dataclass(frozen=True)
class User:
    actor_id: str
    # repr=False keeps the token out of logs and error messages.
    token: str = field(repr=False)


def user_from_headers(headers: dict[str, str] | None) -> User:
    header = next((value for name, value in (headers or {}).items() if name.lower() == "authorization"), "")
    scheme, _, token = header.partition(" ")
    if scheme.lower() != "bearer" or not token:
        raise NotSignedIn("No bearer token")

    try:
        # The signature is not checked again here. AgentCore Runtime already checked it,
        # and this container can only be reached through Runtime. It also has no internet
        # route to fetch the signing keys. NEVER copy this line into a service that
        # callers can reach directly.
        claims = jwt.decode(token, options={"verify_signature": False})
    except jwt.InvalidTokenError as error:
        raise NotSignedIn("Token can't be read") from error

    subject = claims.get("sub")
    if not isinstance(subject, str) or not subject:
        raise NotSignedIn("Token has no sub claim")
    return User(actor_id=_actor_id(subject), token=token)


def _actor_id(subject: str) -> str:
    """Turn the token's subject into an ID that is safe to use in a memory path.

    Cognito's subject is a UUID and passes through unchanged. Other providers may use an
    email address, which is personal data, or characters such as "/" that would change
    where memories are filed. Those are hashed.
    """
    if re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_-]{0,127}", subject):
        return subject
    return "h-" + hashlib.sha256(subject.encode()).hexdigest()
