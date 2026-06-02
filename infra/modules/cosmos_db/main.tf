resource "azurerm_cosmosdb_account" "main" {
  name                = var.name
  resource_group_name = var.resource_group_name
  location            = var.location
  offer_type          = "Standard"
  kind                = "GlobalDocumentDB"
  tags                = var.tags

  consistency_policy {
    consistency_level = "Session"
  }

  geo_location {
    location          = var.location
    failover_priority = 0
  }

  backup {
    type = "Continuous"
    tier = "Continuous7Days"
  }

  dynamic "capabilities" {
    for_each = var.environment == "dev" ? [1] : []
    content {
      name = "EnableServerless"
    }
  }
}

resource "azurerm_cosmosdb_sql_database" "snapinator" {
  name                = "snapinator"
  resource_group_name = var.resource_group_name
  account_name        = azurerm_cosmosdb_account.main.name
}

resource "azurerm_cosmosdb_sql_container" "users" {
  name                = "users"
  resource_group_name = var.resource_group_name
  account_name        = azurerm_cosmosdb_account.main.name
  database_name       = azurerm_cosmosdb_sql_database.snapinator.name
  partition_key_paths = ["/id"]

  indexing_policy {
    indexing_mode = "consistent"
    included_path { path = "/email/?" }
    included_path { path = "/display_name/?" }
    excluded_path { path = "/*" }
  }

  unique_key {
    paths = ["/email"]
  }
}

resource "azurerm_cosmosdb_sql_container" "conversations" {
  name                = "conversations"
  resource_group_name = var.resource_group_name
  account_name        = azurerm_cosmosdb_account.main.name
  database_name       = azurerm_cosmosdb_sql_database.snapinator.name
  partition_key_paths = ["/id"]

  indexing_policy {
    indexing_mode = "consistent"
    included_path { path = "/participant_key/?" }
    included_path { path = "/participant_ids/[]/" }
    included_path { path = "/last_message_at/?" }
    excluded_path { path = "/*" }
  }

  unique_key {
    paths = ["/participant_key"]
  }
}

resource "azurerm_cosmosdb_sql_container" "messages" {
  name                = "messages"
  resource_group_name = var.resource_group_name
  account_name        = azurerm_cosmosdb_account.main.name
  database_name       = azurerm_cosmosdb_sql_database.snapinator.name
  partition_key_paths = ["/conversation_id"]

  indexing_policy {
    indexing_mode = "consistent"
    included_path { path = "/sent_at/?" }
    included_path { path = "/sender_id/?" }
    # Explicitly exclude encrypted fields — no value, saves RUs
    excluded_path { path = "/ciphertext_b64/?" }
    excluded_path { path = "/encrypted_aes_key_recipient/?" }
    excluded_path { path = "/sender_ephemeral_pub/?" }
    excluded_path { path = "/*" }
  }
}

resource "azurerm_cosmosdb_sql_role_assignment" "api" {
  resource_group_name = var.resource_group_name
  account_name        = azurerm_cosmosdb_account.main.name
  role_definition_id  = "${azurerm_cosmosdb_account.main.id}/sqlRoleDefinitions/00000000-0000-0000-0000-000000000002"
  principal_id        = var.aca_principal_id
  scope               = azurerm_cosmosdb_account.main.id
}

output "endpoint" {
  value = azurerm_cosmosdb_account.main.endpoint
}
