# ─── NIC ──────────────────────────────────────────────────────────────────────
resource "azurerm_network_interface" "main" {
  name                = "nic-vm-${var.project}-${var.environment}"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = var.tags

  ip_configuration {
    name                          = "internal"
    subnet_id                     = var.subnet_id
    private_ip_address_allocation = "Dynamic"
  }
}

# ─── Disk Encryption Set ──────────────────────────────────────────────────────
# Cifrado del disco OS con clave gestionada por Azure (Platform-managed key).
# Para CMK (Customer Managed Key) via Key Vault se haría con azurerm_key_vault_key
# + azurerm_disk_encryption_set, pero requiere permisos adicionales en KV.
# En este lab usamos EncryptionAtHost que no requiere DES externo.

# ─── Virtual Machine ──────────────────────────────────────────────────────────
resource "azurerm_linux_virtual_machine" "main" {
  name                = "vm-${var.project}-${var.environment}"
  location            = var.location
  resource_group_name = var.resource_group_name
  size                = var.vm_size
  admin_username      = var.admin_username
  tags                = var.tags

  # Sin password — solo login por SSH key o AAD
  disable_password_authentication = true

  # Encriptación a nivel de host (cubre disco OS, datos y caché)
  encryption_at_host_enabled = true

  network_interface_ids = [azurerm_network_interface.main.id]

  # User Assigned Managed Identity asignada
  identity {
    type         = "UserAssigned"
    identity_ids = [var.managed_identity_id]
  }

  admin_ssh_key {
    username   = var.admin_username
    public_key = file("${path.module}/ssh_key.pub")
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
    # disk_encryption_set_id aquí si usáramos CMK
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts-gen2"
    version   = "latest"
  }
}

# ─── AAD Login Extension ──────────────────────────────────────────────────────
# Permite hacer `az ssh vm` autenticado con Entra ID en lugar de clave SSH
resource "azurerm_virtual_machine_extension" "aad_login" {
  name                       = "AADSSHLoginForLinux"
  virtual_machine_id         = azurerm_linux_virtual_machine.main.id
  publisher                  = "Microsoft.Azure.ActiveDirectory"
  type                       = "AADSSHLoginForLinux"
  type_handler_version       = "1.0"
  auto_upgrade_minor_version = true
  tags                       = var.tags
}

# ─── Azure Monitor Agent (AMA) ────────────────────────────────────────────────
resource "azurerm_virtual_machine_extension" "ama" {
  name                       = "AzureMonitorLinuxAgent"
  virtual_machine_id         = azurerm_linux_virtual_machine.main.id
  publisher                  = "Microsoft.Azure.Monitor"
  type                       = "AzureMonitorLinuxAgent"
  type_handler_version       = "1.0"
  auto_upgrade_minor_version = true
  tags                       = var.tags

  settings = jsonencode({
    workspaceId = var.law_id
  })
}