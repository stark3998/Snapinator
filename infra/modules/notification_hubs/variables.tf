variable "namespace_name" { type = string }
variable "hub_name" { type = string }
variable "resource_group_name" { type = string }
variable "location" { type = string }
variable "environment" { type = string }
variable "apns_key_id" { type = string; sensitive = true }
variable "apns_team_id" { type = string; sensitive = true }
variable "apns_p8_token" { type = string; sensitive = true }
variable "tags" { type = map(string) }
