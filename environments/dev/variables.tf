variable "project" {
  type    = string
  default = "ztl"
}

variable "environment" {
  type    = string
  default = "dev"
}

variable "location" {
  type    = string
  default = "francecentral"
}

variable "tenant_id" {
  type      = string
  sensitive = true
}

variable "db_password" {
  type      = string
  sensitive = true
}

# ─── Networking ───────────────────────────────────────────────────────────────
variable "vnet_name" {
  description = "Name of the VNet"
  type        = string
  default     = "vnet-ztl-dev"
}

variable "vnet_address_space" {
  description = "VNet address space"
  type        = list(string)
  default     = ["10.0.0.0/16"]
}

variable "subnets" {
  description = "Subnet definitions"
  type = map(object({
    address_prefix    = string
    service_endpoints = list(string)
  }))
  default = {
    snet-workloads = {
      address_prefix    = "10.0.1.0/24"
      service_endpoints = ["Microsoft.KeyVault", "Microsoft.Storage"]
    }
    snet-private-endpoints = {
      address_prefix    = "10.0.2.0/24"
      service_endpoints = []
    }
    snet-management = {
      address_prefix    = "10.0.3.0/24"
      service_endpoints = []
    }
  }
}

variable "subscription_id" {
  description = "Azure Subscription ID"
  type        = string
  sensitive   = true
}

variable "vm_ssh_public_key" {
  description = "Public SSH key for VM admin user"
  type        = string
}


variable "alert_email" {
  description = "Email para notificaciones de alertas de seguridad"
  type        = string
}
