locals {
  prefix = "snapinator-${var.environment}"
  tags = {
    app         = "snapinator"
    environment = var.environment
    managed_by  = "terraform"
  }
}

resource "azurerm_resource_group" "main" {
  name     = "${local.prefix}-rg"
  location = var.location
  tags     = local.tags
}

resource "azurerm_user_assigned_identity" "aca" {
  name                = "${local.prefix}-aca-identity"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

module "container_registry" {
  source              = "./modules/container_registry"
  name                = replace("${local.prefix}acr", "-", "")
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  aca_principal_id    = azurerm_user_assigned_identity.aca.principal_id
  tags                = local.tags
}

module "key_vault" {
  source              = "./modules/key_vault"
  name                = "${local.prefix}-kv"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  aca_principal_id    = azurerm_user_assigned_identity.aca.principal_id
  tags                = local.tags

  secrets = {
    apns-key-id        = var.apns_key_id
    apns-team-id       = var.apns_team_id
    apns-p8-token      = var.apns_p8_token
    vapid-public-key   = var.vapid_public_key
    vapid-private-key  = var.vapid_private_key
    google-client-id   = var.google_client_id
    google-client-secret = var.google_client_secret
  }
}

module "cosmos_db" {
  source              = "./modules/cosmos_db"
  name                = "${local.prefix}-cosmos"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  aca_principal_id    = azurerm_user_assigned_identity.aca.principal_id
  environment         = var.environment
  tags                = local.tags
}

module "blob_storage" {
  source              = "./modules/blob_storage"
  name                = replace("${local.prefix}storage", "-", "")
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  aca_principal_id    = azurerm_user_assigned_identity.aca.principal_id
  environment         = var.environment
  tags                = local.tags
}

module "redis" {
  source              = "./modules/redis"
  name                = "${local.prefix}-redis"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  environment         = var.environment
  tags                = local.tags
}

module "notification_hubs" {
  source              = "./modules/notification_hubs"
  namespace_name      = "${local.prefix}-notif-ns"
  hub_name            = "${local.prefix}-hub"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  environment         = var.environment
  apns_key_id         = var.apns_key_id
  apns_team_id        = var.apns_team_id
  apns_p8_token       = var.apns_p8_token
  tags                = local.tags
}

module "container_apps" {
  source              = "./modules/container_apps"
  name                = "${local.prefix}-api"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  aca_identity_id     = azurerm_user_assigned_identity.aca.id
  acr_login_server    = module.container_registry.login_server
  cosmos_endpoint     = module.cosmos_db.endpoint
  blob_account_url    = module.blob_storage.account_url
  redis_url           = module.redis.connection_string
  notification_hub_name              = module.notification_hubs.hub_name
  notification_hub_connection_string = module.notification_hubs.connection_string
  b2c_tenant_name     = var.b2c_tenant_name
  key_vault_id        = module.key_vault.id
  tags                = local.tags
}
