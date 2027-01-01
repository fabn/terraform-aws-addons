variable "name" {
  description = "Stack name for the e2e run. Override to avoid collisions between concurrent runs."
  type        = string
  default     = "aws-addons-e2e"
}

variable "clones" {
  description = "Clones of the stack's MySQL cluster, by suffix; the value turns manage_master_user_password on."
  type        = map(bool)
  default     = {}
}
