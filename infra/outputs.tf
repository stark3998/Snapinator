output "api_fqdn" {
  value = module.container_apps.fqdn
}

output "acr_login_server" {
  value = module.container_registry.login_server
}

output "cosmos_endpoint" {
  value = module.cosmos_db.endpoint
}

output "blob_account_url" {
  value = module.blob_storage.account_url
}
