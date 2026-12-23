import importlib.util
import pathlib
from types import SimpleNamespace

import pytest

TOOLS = pathlib.Path(__file__).parents[1]


def load(folder):
    spec = importlib.util.spec_from_file_location(folder, TOOLS / folder / "handler.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def called_as(tool):
    """The context object the gateway sends."""
    return SimpleNamespace(client_context=SimpleNamespace(custom={"bedrockAgentCoreToolName": tool}))


costs = load("cost_reader")
delete = load("delete_bucket")


def test_total_is_the_sum_of_the_services():
    result = costs.lambda_handler({"month": "2026-10"}, called_as("cost-reader___get_costs"))
    assert result["total"] == 9000.0 == sum(result["by_service"].values())


def test_one_service():
    result = costs.lambda_handler({"month": "2026-11", "service": "rds"}, called_as("cost-reader___get_costs"))
    assert result["by_service"] == {"Amazon RDS": 2300.0}


def test_compare_months():
    event = {"earlier_month": "2026-09", "later_month": "2026-10"}
    result = costs.lambda_handler(event, called_as("cost-reader___compare_months"))
    assert result["total_change"] == 1900.0
    assert result["change_by_service"]["Amazon EC2"] == 1800.0


@pytest.mark.parametrize(
    "event, hint",
    [({"month": "1999-01"}, "2026-11"), ({"month": "2026-11", "service": "x"}, "Amazon EC2"), ({}, "month")],
)
def test_mistakes_come_back_as_advice(event, hint):
    assert hint in costs.lambda_handler(event, called_as("cost-reader___get_costs"))["error"]


def test_unknown_tool():
    assert "error" in costs.lambda_handler({}, called_as("cost-reader___other"))


def test_delete_only_pretends():
    result = delete.lambda_handler({"bucket_name": "logs"}, None)
    assert result["simulated"] is True
    source = (TOOLS / "delete_bucket" / "handler.py").read_text()
    # No AWS library is even loaded.
    assert "import" not in [line.split(" ")[0] for line in source.splitlines()]


def test_delete_needs_a_name():
    assert "error" in delete.lambda_handler({}, None)
