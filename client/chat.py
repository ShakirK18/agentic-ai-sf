#!/usr/bin/env python3
"""Sign in and chat with an agent. Needs only Python: nothing to install.

    python3 client/chat.py

It works with any OpenID Connect provider. Your password goes to the sign-in page in the
browser, never to this script. The token is kept in memory and is gone when you quit.
"""

import argparse
import base64
import hashlib
import http.client
import http.server
import json
import pathlib
import secrets
import sys
import threading
import urllib.error
import urllib.parse
import urllib.request
import uuid
import webbrowser

# Must match callback_urls in terraform/cognito.tf exactly, or sign-in fails with "redirect_mismatch".
CALLBACK = "http://localhost:8765/callback"

# URLError, timeouts and dropped connections. urllib doesn't wrap all of them in URLError.
NETWORK_ERRORS = (OSError, http.client.HTTPException)


class ChatError(Exception):
    """Something the user can act on."""


def sign_in(config):
    """Authorization code flow with PKCE. Returns an access token."""
    try:
        with urllib.request.urlopen(config["discovery_url"], timeout=30) as response:
            provider = json.load(response)
    except NETWORK_ERRORS as error:
        raise ChatError(f"Could not reach the sign-in service: {error}") from error

    # PKCE: we send a hash of a random value now and the value itself later. Someone who
    # steals the code from the browser can't use it without that value.
    verifier = secrets.token_urlsafe(64)
    challenge = base64.urlsafe_b64encode(hashlib.sha256(verifier.encode()).digest()).rstrip(b"=").decode()
    # Proves that the answer belongs to the sign-in we started.
    state = secrets.token_urlsafe(32)

    address = (
        provider["authorization_endpoint"]
        + "?"
        + urllib.parse.urlencode(
            {
                "response_type": "code",
                "client_id": config["client_id"],
                "redirect_uri": CALLBACK,
                "scope": config["scopes"],
                "state": state,
                "code_challenge": challenge,
                "code_challenge_method": "S256",
            }
        )
    )
    code = read_code(sign_in_with_browser(address), state)

    form = urllib.parse.urlencode(
        {
            "grant_type": "authorization_code",
            "client_id": config["client_id"],
            "code": code,
            "redirect_uri": CALLBACK,
            "code_verifier": verifier,
        }
    ).encode()
    try:
        with urllib.request.urlopen(provider["token_endpoint"], data=form, timeout=30) as response:
            # The access token, not the ID token. Runtime refuses ID tokens.
            return json.load(response)["access_token"]
    except urllib.error.HTTPError as error:
        raise ChatError(f"Sign-in failed: {error.read().decode(errors='replace')}") from error
    except NETWORK_ERRORS as error:
        raise ChatError(f"Could not reach the sign-in service: {error}") from error


def sign_in_with_browser(address):
    """Open the sign-in page, and run a tiny web server until it sends the browser back to us."""
    received = {}
    finished = threading.Event()

    class Handler(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            url = urllib.parse.urlparse(self.path)
            if url.path != "/callback":  # Browsers also ask for /favicon.ico.
                self.send_error(404)
                return
            received.update(urllib.parse.parse_qsl(url.query))
            self.send_response(200)
            self.send_header("Content-Type", "text/plain")
            self.end_headers()
            self.wfile.write(b"You can close this tab and return to the terminal.")
            finished.set()

        def log_message(self, *args):
            pass  # The default would print the sign-in code.

    # 127.0.0.1 only, so other machines on the network can't connect.
    # One thread per connection, because browsers open spare connections that stay silent.
    try:
        server = http.server.ThreadingHTTPServer(("127.0.0.1", 8765), Handler)
    except OSError as error:
        raise ChatError(f"Port 8765 is needed for sign-in but can't be used: {error}") from error
    with server:
        # Listen first, then open the browser. If already signed in, it comes back at once.
        threading.Thread(target=server.serve_forever, daemon=True).start()
        print(f"Opening your browser to sign in. If nothing happens, open this address:\n\n{address}\n")
        webbrowser.open(address)
        finished.wait()
        server.shutdown()
    return received


def read_code(received, expected_state):
    if "error" in received:
        raise ChatError(f"Sign-in failed: {received.get('error_description', received['error'])}")
    if not secrets.compare_digest(received.get("state", ""), expected_state):
        raise ChatError("The sign-in answer doesn't match our request. Please try again.")
    return received["code"]


def new_session():
    # AgentCore needs at least 33 characters. A UUID has 36.
    return str(uuid.uuid4())


def ask(config, token, prompt, session_id, agent="cost-agent", endpoint="prod"):
    """Send one question. Returns {"answer": ..., "tools_used": [...]}."""
    # The ARN goes in the path, so its ":" and "/" must be encoded.
    arn = urllib.parse.quote(config["agents"][agent], safe="")
    request = urllib.request.Request(
        f"https://bedrock-agentcore.{config['region']}.amazonaws.com/runtimes/{arn}/invocations?qualifier={endpoint}",
        data=json.dumps({"prompt": prompt}).encode(),
        headers={
            "Authorization": f"Bearer {token}",
            "Content-Type": "application/json",
            "Accept": "application/json",
            "X-Amzn-Bedrock-AgentCore-Runtime-Session-Id": session_id,
        },
    )
    try:
        with urllib.request.urlopen(request, timeout=300) as response:
            return json.load(response)
    except urllib.error.HTTPError as error:
        detail = error.read().decode(errors="replace")
        hint = {401: " (your sign-in may have expired: restart the script)", 403: " (this user or app isn't allowed)"}
        raise ChatError(f"HTTP {error.code}{hint.get(error.code, '')}: {detail}") from error
    except NETWORK_ERRORS as error:
        raise ChatError(f"Could not reach the agent: {error}") from error


def load_config(path):
    try:
        return json.loads(pathlib.Path(path).read_text())
    except (FileNotFoundError, json.JSONDecodeError):
        raise ChatError(f"{path} is missing or not valid. Create it with:\n  terraform -chdir=terraform output -json client_config > client/config.json") from None


def main():
    here = pathlib.Path(__file__).parent
    parser = argparse.ArgumentParser(description="Sign in and chat with an agent.")
    parser.add_argument("--config", default=here / "config.json")
    parser.add_argument("--agent", default="cost-agent")
    parser.add_argument("--endpoint", default="prod", help="prod, or DEFAULT for the newest version")
    args = parser.parse_args()

    config = load_config(args.config)
    if args.agent not in config["agents"]:
        raise ChatError(f"Unknown agent '{args.agent}'. Available: {', '.join(config['agents'])}")
    token = sign_in(config)
    session = new_session()
    print("Signed in. Type a question, /new for a new conversation, or /quit.\n")

    while True:
        try:
            prompt = input("you> ").strip()
        except (EOFError, KeyboardInterrupt):
            print()
            return
        if prompt == "/quit":
            return
        if prompt == "/new":
            session = new_session()
            print("Started a new conversation.\n")
        elif prompt:
            try:
                reply = ask(config, token, prompt, session, args.agent, args.endpoint)
                print(f"\nagent> {reply['answer']}")
                print(f"       [tools: {', '.join(reply['tools_used']) or 'none'}]\n")
            except ChatError as error:
                print(f"\nerror> {error}\n")


if __name__ == "__main__":
    try:
        main()
    except ChatError as problem:
        sys.exit(str(problem))
