"""Cost tool. The numbers are made up and stored below.

To use real data, replace COSTS with a call to Cost Explorer and add
ce:GetCostAndUsage to this Lambda's role. Nothing else on the platform changes.
"""

COSTS = {
    "2026-07": {"Amazon EC2": 4200.00, "Amazon RDS": 1850.00, "Amazon S3": 610.00, "AWS Lambda": 95.00, "Amazon CloudWatch": 240.00},
    "2026-08": {"Amazon EC2": 4350.00, "Amazon RDS": 1850.00, "Amazon S3": 655.00, "AWS Lambda": 110.00, "Amazon CloudWatch": 255.00},
    "2026-09": {"Amazon EC2": 4100.00, "Amazon RDS": 1900.00, "Amazon S3": 700.00, "AWS Lambda": 130.00, "Amazon CloudWatch": 270.00},
    "2026-10": {"Amazon EC2": 5900.00, "Amazon RDS": 1900.00, "Amazon S3": 745.00, "AWS Lambda": 125.00, "Amazon CloudWatch": 330.00},
    "2026-11": {"Amazon EC2": 4400.00, "Amazon RDS": 2300.00, "Amazon S3": 790.00, "AWS Lambda": 140.00, "Amazon CloudWatch": 290.00},
}


def get_costs(month, service=None):
    costs = _month(month)
    if service:
        # Models write service names in different ways, so match loosely.
        costs = {name: usd for name, usd in costs.items() if service.lower() in name.lower()}
        if not costs:
            raise ValueError(f"Unknown service '{service}'. Available: {', '.join(COSTS[month])}")
    return {"month": month, "currency": "USD", "total": sum(costs.values()), "by_service": costs}


def compare_months(earlier_month, later_month):
    earlier, later = _month(earlier_month), _month(later_month)
    return {
        "earlier_month": earlier_month,
        "later_month": later_month,
        "currency": "USD",
        "earlier_total": sum(earlier.values()),
        "later_total": sum(later.values()),
        "total_change": sum(later.values()) - sum(earlier.values()),
        "change_by_service": {name: later[name] - earlier[name] for name in later},
    }


def _month(month):
    if month not in COSTS:
        raise ValueError(f"No data for '{month}'. Available months: {', '.join(COSTS)}")
    return COSTS[month]


TOOLS = {"get_costs": get_costs, "compare_months": compare_months}


def lambda_handler(event, context):
    # One Lambda serves two tools. The gateway sends the tool's name separately from
    # its inputs, as <target>___<tool>.
    name = context.client_context.custom["bedrockAgentCoreToolName"].split("___")[-1]
    if name not in TOOLS:
        return {"error": f"Unknown tool '{name}'"}
    try:
        return TOOLS[name](**event)
    except (TypeError, ValueError) as error:
        # Returned, not raised. The model reads this and can correct itself, for
        # example by choosing a month that exists.
        return {"error": str(error)}
