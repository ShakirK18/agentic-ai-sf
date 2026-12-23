"""Connects to the tool gateway as the user."""

from strands.tools.mcp import MCPClient

from app.config import Config
from app.identity import User


def connect_tools(config: Config, user: User) -> MCPClient:
    # The user's own token goes to the gateway, so Cedar judges the real person and not
    # this agent. Never share one connection between users: the second user would act with
    # the first user's rights.
    return MCPClient(url=config.tool_gateway_url, headers={"Authorization": f"Bearer {user.token}"})


def list_tools(client: MCPClient) -> list:
    """Every tool this user may use. The gateway leaves out the ones they may not."""
    tools, page = [], None
    while True:
        batch = client.list_tools_sync(pagination_token=page)
        tools.extend(batch)
        page = batch.pagination_token
        if not page:
            return tools
