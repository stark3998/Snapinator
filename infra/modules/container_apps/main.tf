resource "azurerm_log_analytics_workspace" "main" {
  name                = "${var.name}-law"
  resource_group_name = var.resource_group_name
  location            = var.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = var.tags
}

resource "azurerm_container_app_environment" "main" {
  name                       = "${var.name}-env"
  resource_group_name        = var.resource_group_name
  location                   = var.location
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id
  tags                       = var.tags
}

resource "azurerm_container_app" "api" {
  name                         = var.name
  resource_group_name          = var.resource_group_name
  container_app_environment_id = azurerm_container_app_environment.main.id
  revision_mode                = "Single"
  tags                         = var.tags

  identity {
    type         = "UserAssigned"
    identity_ids = [var.aca_identity_id]
  }

  ingress {
    external_enabled = true
    target_port      = 8000
    transport        = "http"
    traffic_weight {
      latest_revision = true
      percentage      = 100
    }
  }

  template {
    min_replicas = 1
    max_replicas = 10

    http_scale_rule {
      name                = "http-concurrency"
      concurrent_requests = 100
    }

    container {
      name   = "api"
      image  = "${var.acr_login_server}/snapinator-api:latest"
      cpu    = 0.5
      memory = "1Gi"

      env {
        name  = "ENVIRONMENT"
        value = "production"
      }
      env {
        name  = "COSMOS_ENDPOINT"
        value = var.cosmos_endpoint
      }
      env {
        name  = "BLOB_ACCOUNT_URL"
        value = var.blob_account_url
      }
      env {
        name        = "REDIS_URL"
        secret_name = "redis-url"
      }
      env {
        name  = "B2C_TENANT_NAME"
        value = var.b2c_tenant_name
      }
      env {
        name        = "B2C_CLIENT_ID"
        secret_name = "b2c-client-id"
      }
      env {
        name  = "NOTIFICATION_HUB_NAME"
        value = var.notification_hub_name
      }
      env {
        name        = "NOTIFICATION_HUB_CONNECTION_STRING"
        secret_name = "notif-hub-connection"
      }
    }
  }

  secret {
    name  = "redis-url"
    value = var.redis_url
  }
  secret {
    name                = "b2c-client-id"
    key_vault_secret_id = "${var.key_vault_id}/secrets/b2c-client-id"
    identity            = var.aca_identity_id
  }
  secret {
    name  = "notif-hub-connection"
    value = var.notification_hub_connection_string
  }
}

output "fqdn" {
  value = azurerm_container_app.api.latest_revision_fqdn
}
