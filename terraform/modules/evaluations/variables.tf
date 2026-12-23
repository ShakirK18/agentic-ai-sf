variable "name" {
  description = "Name of the evaluation. Letters, numbers and underscores only, starting with a letter."
  type        = string
}

variable "log_group_name" {
  description = "Log group that holds the agent's traces."
  type        = string
}

variable "service_name" {
  description = "Name of the agent in its traces, as <runtime name>.<endpoint name>."
  type        = string
}

variable "evaluators" {
  description = "Scores to give."
  type        = list(string)
  default = [
    "Builtin.GoalSuccessRate",       # did the user get what they came for?
    "Builtin.Faithfulness",          # does the answer match what the tools returned?
    "Builtin.ToolSelectionAccuracy", # did the agent pick the right tool?
  ]
}

variable "sampling_percentage" {
  description = "Share of conversations to score, from 0.01 to 100."
  type        = number
  default     = 10
}

variable "session_timeout_minutes" {
  description = "Minutes without a message before a conversation counts as finished and is scored."
  type        = number
  default     = 15
}
