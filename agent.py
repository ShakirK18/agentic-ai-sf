"""A minimal Strands agent to learn from. It is separate from agents/cost-agent and is not deployed."""

from strands import Agent, tool
from strands.models import BedrockModel
from strands.vended_tools import read, write

@tool
def letter_counter(word: str, letter: str) -> int:
    """
    Count occurrences of a specific letter in a word.

    Args:
        word (str): The input word to search in
        letter (str): The specific letter to count

    Returns:
        int: The number of occurrences of the letter in the word
    """
    if len(letter) != 1:
        raise ValueError("The 'letter' parameter must be a single character")

    return word.lower().count(letter.lower())

# Without these, Strands may call us-west-2 and a model that can run anywhere in the world.
model = BedrockModel(region_name="eu-west-1", model_id="eu.anthropic.claude-sonnet-5-5")

agent = Agent(
    model=model,
    tools=[letter_counter, read, write]
)

agent('How many letter R\'s are in the word "strawberry"? Write the answer to answer.txt.')