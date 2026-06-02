resource "azurerm_notification_hub_namespace" "main" {
  name                = var.namespace_name
  resource_group_name = var.resource_group_name
  location            = var.location
  namespace_type      = "NotificationHub"
  sku_name            = var.environment == "prod" ? "Standard" : "Free"
  tags                = var.tags
}

resource "azurerm_notification_hub" "main" {
  name                = var.hub_name
  namespace_name      = azurerm_notification_hub_namespace.main.name
  resource_group_name = var.resource_group_name
  location            = var.location

  apns_credential {
    application_mode = var.environment == "prod" ? "Production" : "Sandbox"
    bundle_id        = "com.snapinator.app"
    key_id           = var.apns_key_id
    team_id          = var.apns_team_id
    token            = var.apns_p8_token
  }
}

output "hub_name" {
  value = azurerm_notification_hub.main.name
}

output "connection_string" {
  value     = azurerm_notification_hub_namespace.main.servicebus_endpoint
  sensitive = true
}
