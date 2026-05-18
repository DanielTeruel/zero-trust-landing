variable "project"             { type = string }
variable "environment"         { type = string }
variable "location"            { type = string }
variable "resource_group_name" { type = string }
variable "tenant_id"           { type = string }
variable "db_password"         { 
  type      = string 
  sensitive = true   # no aparece en logs del plan
}