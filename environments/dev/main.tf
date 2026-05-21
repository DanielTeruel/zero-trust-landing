terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
  }
}

provider "azurerm" {
  features {
    key_vault {
      purge_soft_delete_on_destroy = true
    }
  }
}

resource "azurerm_resource_group" "main" {
  name     = "rg-${var.project}-${var.environment}"
  location = var.location

  tags = {
    project     = var.project
    environment = var.environment
    managed_by  = "terraform"
  }
}

module "identity" {
  source = "../../modules/identity"

  project             = var.project
  environment         = var.environment
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  tenant_id           = var.tenant_id
  db_password         = var.db_password
}


# ─── Networking Module ────────────────────────────────────────────────────────
module "networking" {
  source = "../../modules/networking"

  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  vnet_name           = var.vnet_name
  vnet_address_space  = var.vnet_address_space
  subnets             = var.subnets
  tags                = local.tags

  depends_on = [azurerm_resource_group.main]
}

locals {
  tags = {
    project     = "zero-trust-landing"
    environment = "dev"
    managed_by  = "terraform"
  }
}
# pipeline validation test

# pipeline validation test

# retry after identity verification

# ─── Log Analytics Workspace ──────────────────────────────────────────────────
resource "azurerm_log_analytics_workspace" "main" {
  name                = "law-${var.project}-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = 30

  tags = local.tags
}


# ─── Defender for Cloud ───────────────────────────────────────────────────────

# Plan Servers P1 sobre la suscripción
resource "azurerm_security_center_subscription_pricing" "servers" {
  tier          = "Standard"
  resource_type = "VirtualMachines"
  subplan       = "P1"
}

# Conectar el workspace de Log Analytics como destino de datos de Defender
resource "azurerm_security_center_workspace" "main" {
  scope        = "/subscriptions/${var.subscription_id}"
  workspace_id = azurerm_log_analytics_workspace.main.id
}

# ─── Compute Module ───────────────────────────────────────────────────────────
module "compute" {
  source = "../../modules/compute"

  project             = var.project
  environment         = var.environment
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  ssh_public_key      = var.vm_ssh_public_key

  subnet_id           = module.networking.subnet_ids["snet-workloads"]
  managed_identity_id = module.identity.managed_identity_id
  law_id              = azurerm_log_analytics_workspace.main.id
  tags                = local.tags

  depends_on = [module.networking, module.identity]
}

module "monitoring" {
  source = "../../modules/monitoring"

  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  law_id              = azurerm_log_analytics_workspace.main.id
  law_workspace_id    = azurerm_log_analytics_workspace.main.workspace_id
  alert_email         = var.alert_email
  keyvault_id         = module.identity.key_vault_id
  subscription_id     = var.subscription_id
  tags                = local.tags
}
