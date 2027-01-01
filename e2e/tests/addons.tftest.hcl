# =============================================================================
# E2E: real AWS apply of the full addon stack
# =============================================================================
# No mocks: this provisions Aurora Serverless v2 + two ElastiCache clusters,
# asserts the env contract against real endpoints, then clones the database. The
# test framework destroys everything at the end of the run.

run "provisions_the_stack" {
  command = apply

  assert {
    condition     = endswith(output.env.MYSQL_HOST, ".rds.amazonaws.com")
    error_message = "MYSQL_HOST should be a real RDS endpoint"
  }

  assert {
    condition     = !can(output.env.REDIS_URL) && startswith(nonsensitive(output.sensitive_env.REDIS_URL), "rediss://:") && endswith(nonsensitive(output.sensitive_env.REDIS_URL), ":6379")
    error_message = "the authenticated redis addon should publish a credentialed rediss:// URL in sensitive_env alone"
  }

  assert {
    condition     = endswith(output.env.MEMCACHED_SERVERS, ":11211") && !strcontains(output.env.MEMCACHED_SERVERS, "://")
    error_message = "MEMCACHED_SERVERS should be a scheme-less host:port node list"
  }

  assert {
    condition     = startswith(output.sensitive_env.DATABASE_URL, "mysql2://app:")
    error_message = "DATABASE_URL should embed the generated credentials"
  }
}

# A mocked plan cannot check any of this: no restore API takes the parameter, so
# it only works because the provider follows the restore with a modification.
run "clones_the_database" {
  command = apply

  variables {
    clones = { managed = true, inherited = false }
  }

  assert {
    condition     = output.clone_managed_secrets.managed
    error_message = "RDS should manage the master password of a clone created with manage_master_user_password"
  }

  assert {
    condition     = !output.clone_managed_secrets.inherited
    error_message = "a clone should keep the source's master password unless asked otherwise"
  }

  assert {
    condition     = output.clone_published_secrets.managed
    error_message = "master_user_secret_arn should be published in the apply that creates the clone"
  }
}

run "hands_the_password_of_an_existing_clone_to_rds" {
  command = apply

  variables {
    clones = { managed = true, inherited = true }
  }

  assert {
    condition     = output.clone_managed_secrets.inherited
    error_message = "turning manage_master_user_password on should create the secret on an existing clone"
  }

  assert {
    condition     = output.clone_resource_ids == run.clones_the_database.clone_resource_ids
    error_message = "turning manage_master_user_password on should not replace the clone"
  }
}

# The apply that turns it on creates the secret but still outputs a null ARN.
run "publishes_the_secret_of_an_existing_clone" {
  command = apply

  variables {
    clones = { managed = true, inherited = true }
  }

  assert {
    condition     = output.clone_published_secrets.inherited
    error_message = "master_user_secret_arn should be published in the apply after the one that turns it on"
  }
}
