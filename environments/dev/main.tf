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
