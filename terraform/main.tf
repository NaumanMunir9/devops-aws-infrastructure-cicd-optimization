module "networking" {
  source = "./modules/networking"

  project_name       = var.project_name
  environment        = var.environment
  vpc_cidr           = var.vpc_cidr
  availability_zones = var.availability_zones
  tags               = var.tags
}

module "ecs" {
  source = "./modules/ecs"

  project_name      = var.project_name
  environment       = var.environment
  vpc_id            = module.networking.vpc_id
  private_subnet_ids = module.networking.private_subnet_ids
  public_subnet_ids  = module.networking.public_subnet_ids
  container_image   = var.container_image
  container_port    = var.container_port
  container_cpu     = var.container_cpu
  container_memory  = var.container_memory
  desired_count     = var.desired_count
  health_check_path = var.health_check_path
  db_endpoint       = module.networking.db_endpoint
  db_name           = var.db_name
  db_username       = var.db_username
  db_password       = var.db_password
  tags              = var.tags
}

module "monitoring" {
  source = "./modules/monitoring"

  project_name        = var.project_name
  environment         = var.environment
  ecs_cluster_name    = module.ecs.cluster_name
  ecs_service_name    = module.ecs.service_name
  alb_arn_suffix      = module.ecs.alb_arn_suffix
  target_group_arn_suffix = module.ecs.target_group_arn_suffix
  alarm_email         = var.alarm_email
  cpu_alarm_threshold = var.cpu_alarm_threshold
  alb_5xx_threshold   = var.alb_5xx_threshold
  tags                = var.tags
}
