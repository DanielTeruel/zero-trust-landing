output "action_group_id" {
  description = "Resource ID del Action Group creado"
  value       = azurerm_monitor_action_group.main.id
}

output "alert_failed_logins_id" {
  description = "Resource ID de la alerta de brute force"
  value       = azurerm_monitor_scheduled_query_rules_alert_v2.failed_logins.id
}

output "alert_keyvault_id" {
  description = "Resource ID de la alerta de Key Vault"
  value       = azurerm_monitor_scheduled_query_rules_alert_v2.keyvault_sensitive_ops.id
}

output "alert_nsg_id" {
  description = "Resource ID de la alerta de NSG"
  value       = azurerm_monitor_scheduled_query_rules_alert_v2.nsg_rule_change.id
}
