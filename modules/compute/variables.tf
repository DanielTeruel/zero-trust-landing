variable "project"             { type = string }
variable "environment"         { type = string }
variable "location"            { type = string }
variable "resource_group_name" { type = string }

variable "subnet_id" {
  description = "ID de la subnet donde desplegar la VM"
  type        = string
}

variable "managed_identity_id" {
  description = "Resource ID de la User Assigned Managed Identity"
  type        = string
}

variable "law_id" {
  description = "Resource ID del Log Analytics Workspace"
  type        = string
}

variable "admin_username" {
  description = "Usuario administrador de la VM (sin password)"
  type        = string
  default     = "azureadmin"
}

variable "vm_size" {
  type    = string
  default = "Standard_D2s_v3"
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "ssh_public_key" {
  description = "Public SSH key for VM admin user"
  type        = string
}

