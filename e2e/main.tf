# E2E harness: provisions the full addon stack (mini sizes, ephemeral
# lifecycle) in the account's default VPC. Run via `terraform -chdir=e2e
# test`, which applies and destroys automatically. Requires real AWS
# credentials — see .github/workflows/e2e.yml.

data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

module "addons" {
  source = "./.."

  name = var.name

  addons = {
    mysql = { size = "mini" }
    # TLS and AUTH on, because that is the half of the redis addon a mocked plan
    # cannot check: the token's length and alphabet, and encryption in transit on
    # the smallest node type, are only ever accepted or rejected by AWS itself.
    redis = {
      size                       = "mini"
      transit_encryption_enabled = true
      auth_token_enabled         = true
    }
    memcached = { size = "mini" }
  }

  vpc_id              = data.aws_vpc.default.id
  subnet_ids          = data.aws_subnets.default.ids
  allowed_cidr_blocks = [data.aws_vpc.default.cidr_block]

  # Ephemeral lifecycle: no monitoring, no deletion protection, no final
  # snapshot — the whole point is destroying it right after.
  production_grade = false

  tags = {
    Component = "e2e"
  }
}

# Clones of the stack's database. The suite adds them in a later run, once the
# source exists.
module "clone" {
  source   = "./../modules/mysql"
  for_each = var.clones

  name                        = "${var.name}-clone-${each.key}"
  clone_from                  = { source_cluster_identifier = module.addons.mysql.cluster_identifier }
  manage_master_user_password = each.value

  vpc_id     = data.aws_vpc.default.id
  subnet_ids = data.aws_subnets.default.ids

  enhanced_monitoring  = false
  performance_insights = false
  deletion_protection  = false
  skip_final_snapshot  = true

  tags = {
    Component = "e2e"
  }
}

# Read back from AWS, so the assertions do not rely on what Terraform planned.
data "aws_rds_cluster" "clone" {
  for_each = var.clones

  cluster_identifier = module.clone[each.key].cluster_identifier

  depends_on = [module.clone]
}
