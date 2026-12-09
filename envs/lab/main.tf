# The lab: plugs the three modules together.

module "network" {
  source = "../../modules/network"

  name = var.project
}

module "web_server" {
  source = "../../modules/web_server"

  name              = var.project
  enabled           = var.enable_web_server
  vpc_id            = module.network.vpc_id
  subnet_id         = module.network.public_subnet_id
  allowed_http_cidr = var.allowed_http_cidr
}

module "budget" {
  source = "../../modules/budget"

  name        = var.project
  limit_usd   = var.budget_limit_usd
  alert_email = var.alert_email
}
