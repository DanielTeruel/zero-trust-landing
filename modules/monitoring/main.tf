# -------------------------------------------------------
# Action Group — canal de notificación compartido
# -------------------------------------------------------
resource "azurerm_monitor_action_group" "main" {
  name                = "ag-ztl-dev"
  resource_group_name = var.resource_group_name
  short_name          = "ztl-alerts"

  email_receiver {
    name          = "admin-email"
    email_address = var.alert_email
  }

  tags = var.tags
}

# -------------------------------------------------------
# Alert Rule 1 — Failed Logins (Brute Force)
# Tabla: SigninLogs · ventana 10 min · umbral 5 fallos
# -------------------------------------------------------
resource "azurerm_monitor_scheduled_query_rules_alert_v2" "failed_logins" {
  name                = "ZTL-FailedLogins-BruteForce"
  resource_group_name = var.resource_group_name
  location            = var.location

  description = "Detecta 5+ intentos de login fallido en 10 min para el mismo usuario/IP"
  severity    = 2
  enabled     = true

  scopes = [var.law_id]

  evaluation_frequency = "PT5M"   # evalúa cada 5 min
  window_duration      = "PT10M"  # mira los últimos 10 min

  criteria {
    query = <<-QUERY
      SigninLogs
      | where TimeGenerated >= ago(10m)
      | where ResultType != "0"
      | where ResultType != "50140"
      | where ResultType != "50058"
      | summarize FailedCount = count()
          by UserPrincipalName,
             IPAddress,
             bin(TimeGenerated, 10m)
      | where FailedCount >= 5
      | project TimeGenerated, UserPrincipalName, IPAddress, FailedCount
    QUERY

    time_aggregation_method = "Count"
    threshold               = 1
    operator                = "GreaterThanOrEqual"

    failing_periods {
      minimum_failing_periods_to_trigger_alert = 1
      number_of_evaluation_periods             = 1
    }
  }

  action {
    action_groups = [azurerm_monitor_action_group.main.id]
  }

  tags = var.tags
}

# -------------------------------------------------------
# Alert Rule 2 — Key Vault: operaciones sensibles
# Tabla: AzureDiagnostics · cualquier SecretSet/Delete/Purge
# -------------------------------------------------------
resource "azurerm_monitor_scheduled_query_rules_alert_v2" "keyvault_sensitive_ops" {
  name                = "ZTL-KeyVault-SensitiveOps"
  resource_group_name = var.resource_group_name
  location            = var.location

  description = "Detecta operaciones sensibles en Key Vault: SecretSet, SecretDelete, SecretPurge, VaultPatch"
  severity    = 1
  enabled     = true

  scopes = [var.law_id]

  evaluation_frequency = "PT5M"
  window_duration      = "PT5M"

  criteria {
    query = <<-QUERY
      AzureDiagnostics
      | where ResourceType == "VAULTS"
      | where OperationName in (
          "SecretSet",
          "SecretDelete",
          "SecretPurge",
          "VaultPatch",
          "SecretBackup"
      )
      | project TimeGenerated,
                OperationName,
                ResultSignature,
                CallerIPAddress,
                ResourceId
    QUERY

    time_aggregation_method = "Count"
    threshold               = 1
    operator                = "GreaterThanOrEqual"

    failing_periods {
      minimum_failing_periods_to_trigger_alert = 1
      number_of_evaluation_periods             = 1
    }
  }

  action {
    action_groups = [azurerm_monitor_action_group.main.id]
  }

  tags = var.tags
}

# -------------------------------------------------------
# Alert Rule 3 — NSG: modificaciones de reglas
# Tabla: AzureActivity · write/delete en NETWORKSECURITYGROUPS
# -------------------------------------------------------
resource "azurerm_monitor_scheduled_query_rules_alert_v2" "nsg_rule_change" {
  name                = "ZTL-NSG-RuleChange"
  resource_group_name = var.resource_group_name
  location            = var.location

  description = "Detecta creación o eliminación de reglas en los NSGs del lab"
  severity    = 2
  enabled     = true

  scopes = [var.law_id]

  evaluation_frequency = "PT5M"
  window_duration      = "PT5M"

  criteria {
    query = <<-QUERY
      AzureActivity
      | where CategoryValue == "Administrative"
      | where ResourceProviderValue == "MICROSOFT.NETWORK"
      | where OperationNameValue contains "NETWORKSECURITYGROUPS"
      | where OperationNameValue has_any ("write", "delete")
      | where ActivityStatusValue in ("Success", "Failure")
      | project TimeGenerated,
                OperationNameValue,
                ActivityStatusValue,
                Caller,
                CallerIpAddress,
                ResourceGroup,
                Resource
    QUERY

    time_aggregation_method = "Count"
    threshold               = 1
    operator                = "GreaterThanOrEqual"

    failing_periods {
      minimum_failing_periods_to_trigger_alert = 1
      number_of_evaluation_periods             = 1
    }
  }

  action {
    action_groups = [azurerm_monitor_action_group.main.id]
  }

  tags = var.tags
}

# -------------------------------------------------------
# Diagnostic Setting — Key Vault → LAW
# -------------------------------------------------------

resource "azurerm_monitor_diagnostic_setting" "keyvault" {
  name                       = "ds-kv-ztl-dev"
  target_resource_id         = var.keyvault_id
  log_analytics_workspace_id = var.law_id

  enabled_log {
    category = "AuditEvent"
  }

  metric {
    category = "AllMetrics"
    enabled  = false
  }
}

# -------------------------------------------------------
# Diagnostic Setting — Entra ID SigninLogs → LAW
# Requiere azurerm_aad_diagnostic_setting (preview)
# -------------------------------------------------------
resource "azurerm_monitor_aad_diagnostic_setting" "entra" {
  name                       = "ds-entra-ztl-dev"
  log_analytics_workspace_id = var.law_id

  enabled_log {
    category = "SignInLogs"
    retention_policy {
      enabled = false
      days    = 0
    }
  }

  enabled_log {
    category = "AuditLogs"
    retention_policy {
      enabled = false
      days    = 0
    }
  }
}

# -------------------------------------------------------
# Diagnostic Setting — AzureActivity (suscripción) → LAW
# -------------------------------------------------------
resource "azurerm_monitor_diagnostic_setting" "activity_log" {
  name                       = "ds-activity-ztl-dev"
  target_resource_id         = "/subscriptions/${var.subscription_id}"
  log_analytics_workspace_id = var.law_id

  enabled_log { category = "Administrative" }
  enabled_log { category = "Security" }
  enabled_log { category = "Alert" }
  enabled_log { category = "Policy" }

  metric {
    category = "AllMetrics"
    enabled  = false
  }
}