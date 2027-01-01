output "env" {
  description = "Merged plaintext config vars of the provisioned addons."
  value       = module.addons.env
}

output "sensitive_env" {
  description = "Merged credential vars of the provisioned addons."
  sensitive   = true
  value       = module.addons.sensitive_env
}

output "clone_resource_ids" {
  description = "Immutable resource id of each clone: it changes only if the cluster is replaced."
  value       = { for k, v in data.aws_rds_cluster.clone : k => v.cluster_resource_id }
}

output "clone_managed_secrets" {
  description = "Whether AWS reports an RDS-managed master secret on each clone."
  value       = { for k, v in data.aws_rds_cluster.clone : k => try(length(v.master_user_secret), 0) > 0 }
}

output "clone_published_secrets" {
  description = "Whether the addon publishes the ARN of the clone's master secret."
  value       = { for k, v in module.clone : k => v.master_user_secret_arn != null }
}
