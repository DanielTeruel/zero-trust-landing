variable "resource_group_name" {
  description = "Nombre del resource group donde se crean las alertas"
  type        = string
}

variable "location" {
  description = "Región Azure"
  type        = string
}

variable "law_id" {
  description = "Resource ID del Log Analytics Workspace"
  type        = string
}

variable "law_workspace_id" {
  description = "Workspace ID (GUID) del Log Analytics Workspace"
  type        = string
}

variable "alert_email" {
  description = "Email para recibir notificaciones de alertas"
  type        = string
}

variable "tags" {
  description = "Tags comunes del proyecto"
  type        = map(string)
  default     = {}
}

variable "keyvault_id" {
  description = "Resource ID del Key Vault"
  type        = string
}

variable "subscription_id" {
  description = "Azure Subscription ID"
  type        = string
}