# Managed Identity
resource "azurerm_user_assigned_identity" "main" {
  name                = "mi-${var.project}-${var.environment}"
  resource_group_name = var.resource_group_name
  location            = var.location
}

# Key Vault
resource "azurerm_key_vault" "main" {
  name                        = "kv-${var.project}-${var.environment}"
  location                    = var.location
  resource_group_name         = var.resource_group_name
  tenant_id                   = var.tenant_id
  sku_name                    = "standard"
  purge_protection_enabled    = true
  soft_delete_retention_days  = 7

  # Sin access policies — usamos RBAC
  enable_rbac_authorization   = true
}

# Permiso: la Managed Identity puede leer secretos
resource "azurerm_role_assignment" "mi_keyvault" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.main.principal_id
}

# Secreto de ejemplo
resource "azurerm_key_vault_secret" "db_password" {
  name         = "db-password"
  value        = var.db_password
  key_vault_id = azurerm_key_vault.main.id
}

# Obtiene el objeto ID de quien ejecuta Terraform (tú, localmente)
data "azurerm_client_config" "current" {}

# Tu usuario también puede gestionar secretos (necesario para el terraform apply)
resource "azurerm_role_assignment" "terraform_operator" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = data.azurerm_client_config.current.object_id

  lifecycle {
    ignore_changes        = all
    create_before_destroy = false
  }
}

resource "azurerm_role_assignment" "terraform_operator" {
  name                 = "5db84a34-5bdf-474b-8696-44a7a4d43771"
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = data.azurerm_client_config.current.object_id
}