terraform {
  backend "azurerm" {
    resource_group_name  = "rg-tfstate-ztl"
    storage_account_name = "satfstateztl"
    container_name       = "tfstate"
    key                  = "dev.terraform.tfstate"
  }
}