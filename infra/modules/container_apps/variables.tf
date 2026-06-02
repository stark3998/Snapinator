variable "name" { type = string }
variable "resource_group_name" { type = string }
variable "location" { type = string }
variable "aca_identity_id" { type = string }
variable "acr_login_server" { type = string }
variable "cosmos_endpoint" { type = string }
variable "blob_account_url" { type = string }
variable "redis_url" { type = string; sensitive = true }
variable "notification_hub_name" { type = string }
variable "notification_hub_connection_string" { type = string; sensitive = true }
variable "b2c_tenant_name" { type = string }
variable "key_vault_id" { type = string }
variable "tags" { type = map(string) }
