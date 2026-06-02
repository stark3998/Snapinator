variable "location" {
  type        = string
  description = "Primary Azure region"
  default     = "eastus2"
}

variable "environment" {
  type        = string
  description = "Deployment environment (dev, prod)"
  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment must be 'dev' or 'prod'"
  }
}

variable "b2c_tenant_name" {
  type        = string
  description = "Azure AD B2C tenant name (without .onmicrosoft.com)"
}

variable "apns_key_id" {
  type      = string
  sensitive = true
}

variable "apns_team_id" {
  type      = string
  sensitive = true
}

variable "apns_p8_token" {
  type      = string
  sensitive = true
  description = "Contents of the .p8 key file from Apple Developer"
}

variable "vapid_public_key" {
  type      = string
  sensitive = true
}

variable "vapid_private_key" {
  type      = string
  sensitive = true
}

variable "google_client_id" {
  type      = string
  sensitive = true
}

variable "google_client_secret" {
  type      = string
  sensitive = true
}
