#!/usr/bin/env python3
"""Ask a new agent version some questions with known answers, before users get it.

    python3 evals/run.py                     signs you in with a browser, like client/chat.py
    python3 evals/run.py --temporary-users   needs no browser, only AWS credentials

The second form is what the Deploy workflow uses. It makes a normal user and an admin, asks
as each of them, and deletes them again. Both forms ask the newest version (the DEFAULT
endpoint), and exit with 1 if any question fails, which stops the release.

The checks look for exact figures and tool names. The right answers are known, so there is
no need to pay a second model to give marks.
"""

import argparse
import base64
import contextlib
import importlib.util
import json
import pathlib
import re
import secrets
import subprocess
import sys
import tempfile
import time

ROOT = pathlib.Path(__file__).resolve().parents[1]
PAUSE = 5  # seconds between questions, to stay under the agent's rate limit in LiteLLM


def load_chat():
    spec = importlib.util.spec_from_file_location("chat", ROOT / "client" / "chat.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def role_of(token):
    """Admin or reader. Only chooses which questions to ask: Cedar decides what is allowed."""
    body = token.split(".")[1]
    claims = json.loads(base64.urlsafe_b64decode(body + "=" * (-len(body) % 4)))
    return "admin" if "admins" in claims.get("cognito:groups", []) else "reader"


def contains(answer, text):
    """Without commas, "$9,000.00" and "9000" are the same figure. "19,000" isn't."""
    answer, text = answer.replace(",", "").lower(), text.replace(",", "").lower()
    if text.isdigit():
        return re.search(rf"(?<!\d){text}(?!\d)", answer) is not None
    return text in answer


def problems_with(case, reply):
    """What is wrong with this reply. An empty list means it passed."""
    answer, tools = reply["answer"], reply["tools_used"]
    problems = [f"the answer lacks {text!r}" for text in case.get("expect", []) if not contains(answer, text)]
    if case.get("forbid_amounts") and re.search(r"\$\s?\d*[1-9]", answer):
        problems.append("the answer gives an amount, but there is no data")
    if "expect_tool" in case and case["expect_tool"] not in tools:
        problems.append(f"it didn't use {case['expect_tool']}")
    if "forbid_tool" in case and case["forbid_tool"] in tools:
        problems.append(f"it used {case['forbid_tool']}")
    return problems


def run(cases, ask, pause=PAUSE):
    """Ask every question and print the results. Returns True if all passed."""
    failed = 0
    for number, case in enumerate(cases):
        if number:
            time.sleep(pause)
        reply = None
        try:
            reply = ask(case["question"])
            problems = problems_with(case, reply)
        except Exception as error:  # an error is a failed question, not a skipped one
            problems = [f"error: {error}"]
        print(f"{'FAIL' if problems else 'pass'}  {case['id']}")
        for problem in problems:
            print(f"        {problem}")
        if problems and reply:
            print(f"        it said: {reply['answer']}")
        failed += bool(problems)
    print(f"\n{len(cases) - failed} of {len(cases)} passed\n")
    return bool(cases) and not failed


def cognito(config, command, **parameters):
    """Run an AWS CLI command. The parameters go in a private file, so passwords stay out of the process list."""
    with tempfile.NamedTemporaryFile("w", suffix=".json") as file:
        file.write(json.dumps(parameters))
        file.flush()
        result = subprocess.run(
            ["aws", "cognito-idp", command, "--region", config["region"], "--output", "json", "--cli-input-json", f"file://{file.name}"],
            capture_output=True,
            text=True,
        )
    if result.returncode:
        sys.exit(f"aws cognito-idp {command} failed: {result.stderr.strip()}")
    return json.loads(result.stdout or "{}")


@contextlib.contextmanager
def temporary_user(config, role):
    """Make a user, give its token, and delete it afterwards even if something fails."""
    user = {"UserPoolId": config["user_pool_id"], "Username": f"release-test-{role}-{secrets.token_hex(4)}"}
    password = secrets.token_urlsafe(24) + "aA1!"  # the ending meets every rule of the password policy
    cognito(config, "admin-create-user", **user, MessageAction="SUPPRESS")
    try:
        cognito(config, "admin-set-user-password", **user, Password=password, Permanent=True)
        if role == "admin":
            cognito(config, "admin-add-user-to-group", **user, GroupName="admins")
        answer = cognito(
            config,
            "admin-initiate-auth",
            UserPoolId=config["user_pool_id"],
            ClientId=config["client_id"],
            AuthFlow="ADMIN_USER_PASSWORD_AUTH",
            AuthParameters={"USERNAME": user["Username"], "PASSWORD": password},
        )
        yield answer["AuthenticationResult"]["AccessToken"]
    finally:
        cognito(config, "admin-delete-user", **user)


def main():
    parser = argparse.ArgumentParser(description="Test a new agent version with known questions.")
    parser.add_argument("--config", default=ROOT / "client" / "config.json")
    parser.add_argument("--questions", default=ROOT / "evals" / "questions.json")
    parser.add_argument("--endpoint", default="DEFAULT", help="DEFAULT for the newest version, or prod")
    parser.add_argument("--temporary-users", action="store_true", help="test as a new user and a new admin, without a browser")
    args = parser.parse_args()

    chat = load_chat()
    every_case = json.loads(pathlib.Path(args.questions).read_text())

    def test_as(token):
        role = role_of(token)
        cases = [case for case in every_case if case["ask_as"] in ("anyone", role)]
        print(f"Signed in as {'an admin' if role == 'admin' else 'a normal user'}. Asking {len(cases)} questions.\n")
        # A new conversation each time, so one answer can't help the next.
        return run(cases, lambda question: chat.ask(config, token, question, chat.new_session(), endpoint=args.endpoint))

    try:
        config = chat.load_config(args.config)
        if args.temporary_users:
            results = []
            for role in ("reader", "admin"):
                with temporary_user(config, role) as token:
                    results.append(test_as(token))
        else:
            results = [test_as(chat.sign_in(config))]
    except chat.ChatError as error:
        sys.exit(str(error))
    sys.exit(0 if all(results) else 1)


if __name__ == "__main__":
    main()
