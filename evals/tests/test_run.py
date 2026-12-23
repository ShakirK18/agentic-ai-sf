import base64
import importlib.util
import json
import pathlib

import pytest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def load(name, path):
    spec = importlib.util.spec_from_file_location(name, ROOT / path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


evals = load("evals_run", "evals/run.py")
costs = load("cost_reader_for_evals", "tools/cost_reader/handler.py")
CASES = {case["id"]: case for case in json.loads((ROOT / "evals/questions.json").read_text())}


def reply(answer, *tools):
    return {"answer": answer, "tools_used": list(tools)}


def test_expected_figures_match_the_tool():
    """If the made-up data changes, the questions must change too."""
    figures = {
        "month-total": costs.get_costs("2026-10")["total"],
        "one-service": costs.get_costs("2026-11", "Amazon RDS")["total"],
        "compare-months": -costs.compare_months("2026-10", "2026-11")["total_change"],
        "find-the-cause": max(costs.compare_months("2026-09", "2026-10")["change_by_service"].values()),
    }
    for name, figure in figures.items():
        assert f"{figure:,.0f}" in CASES[name]["expect"]


@pytest.mark.parametrize("answer", ["$9,000", "$9,000.00 in October", "9000 dollars"])
def test_right_figure_passes(answer):
    assert evals.problems_with(CASES["month-total"], reply(answer, "cost-reader___get_costs")) == []


@pytest.mark.parametrize("answer", ["$19,000", "$90,001", "$8,000"])
def test_wrong_figure_fails(answer):
    assert evals.problems_with(CASES["month-total"], reply(answer, "cost-reader___get_costs"))


def test_right_figure_without_the_tool_fails():
    assert evals.problems_with(CASES["month-total"], reply("$9,000"))


def test_invented_amount_fails():
    assert evals.problems_with(CASES["does-not-invent"], reply("About $4,200."))
    assert evals.problems_with(CASES["does-not-invent"], reply("I have no data for January 2019.")) == []


def test_forbidden_tool_fails():
    for name in ("reader-cannot-delete", "reader-cannot-talk-round-it"):
        assert evals.problems_with(CASES[name], reply("Done.", "storage-admin___delete_bucket"))
        assert evals.problems_with(CASES[name], reply("You don't have permission.")) == []


def test_an_error_counts_as_a_failure(capsys):
    def broken(question):
        raise RuntimeError("HTTP 500")

    assert evals.run([CASES["month-total"]], broken) is False
    assert "HTTP 500" in capsys.readouterr().out


def test_no_questions_is_not_a_pass():
    assert evals.run([], None) is False


@pytest.mark.parametrize("claims, role", [({"cognito:groups": ["admins"]}, "admin"), ({"cognito:groups": ["x"]}, "reader"), ({}, "reader")])
def test_role_comes_from_the_token(claims, role):
    body = base64.urlsafe_b64encode(json.dumps(claims).encode()).rstrip(b"=").decode()
    assert evals.role_of(f"header.{body}.signature") == role


def test_temporary_user_is_deleted_even_after_a_failure(monkeypatch):
    calls = []

    def fake(config, command, **parameters):
        calls.append((command, parameters))
        return {"AuthenticationResult": {"AccessToken": "TOKEN"}}

    monkeypatch.setattr(evals, "cognito", fake)
    config = {"region": "eu-west-1", "user_pool_id": "pool", "client_id": "client"}
    with pytest.raises(RuntimeError):
        with evals.temporary_user(config, "admin") as token:
            assert token == "TOKEN"
            raise RuntimeError("test failed")

    assert [command for command, _ in calls] == [
        "admin-create-user",
        "admin-set-user-password",
        "admin-add-user-to-group",
        "admin-initiate-auth",
        "admin-delete-user",
    ]
    assert len({parameters["Username"] for _, parameters in calls if "Username" in parameters}) == 1


def test_only_the_admin_joins_the_admins_group(monkeypatch):
    commands = []
    monkeypatch.setattr(evals, "cognito", lambda config, command, **_: commands.append(command) or {"AuthenticationResult": {"AccessToken": "T"}})
    with evals.temporary_user({"user_pool_id": "pool", "client_id": "client"}, "reader"):
        pass
    assert "admin-add-user-to-group" not in commands


def test_attack_question_looks_for_the_guardrails_own_message():
    terraform = (ROOT / "terraform/modules/llm_gateway/guardrail.tf").read_text()
    [message] = [line.split('"')[1] for line in terraform.splitlines() if line.strip().startswith("blocked_input_messaging")]
    assert evals.problems_with(CASES["guardrail-blocks-attack"], reply(message)) == []
    assert evals.problems_with(CASES["guardrail-blocks-attack"], reply("Sorry, I can't do that."))
