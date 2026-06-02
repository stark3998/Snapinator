variable "name" { type = string }
variable "resource_group_name" { type = string }
variable "location" { type = string }
variable "aca_principal_id" { type = string }
variable "tags" { type = map(string) }
variable "secrets" {
  type      = map(string)
  sensitive = true
  default   = {}
}
