![Zero-Trust Landing Zone Banner](./docs/cover.png)

![Status](https://img.shields.io/badge/Status-Complete-green)
![Terraform](https://img.shields.io/badge/IaC-Terraform%20Modular-7B42BC?logo=terraform)
![Azure](https://img.shields.io/badge/Azure-francecentral-0078D4?logo=microsoft-azure)
![CI/CD](https://img.shields.io/badge/CI%2FCD-GitLab%20Pipelines-FC6D26?logo=gitlab)
![AZ-104](https://img.shields.io/badge/Microsoft-AZ--104%20Certified-0078D4?logo=microsoft)
![License](https://img.shields.io/badge/License-MIT-lightgrey)

# Zero-Trust Landing Zone — Azure Security Lab

End-to-end Zero Trust architecture on Azure built as a hands-on security portfolio project — modular Terraform IaC, GitLab CI/CD pipeline, identity-first access control, network segmentation, and automated KQL-based threat detection.

## Overview

I designed and deployed a complete Zero Trust environment on Azure from scratch using **Terraform modular IaC** — covering identity with Managed Identity and Key Vault RBAC, network segmentation with VNet/NSGs and DenyAll baselines, a hardened Linux VM with encryption at host, full observability via Log Analytics and Defender for Cloud, and automated security alerting with three KQL scheduled query rules.

The entire infrastructure is reproducible from a single `terraform apply` and was deployed through a **GitLab CI/CD pipeline** with validate → plan → manual apply stages.

## Architecture

| Component | Resource | Config |
|---|---|---|
| Resource Group | `rg-ztl-dev` | francecentral |
| Identity | `mi-ztl-dev` User Assigned Managed Identity | Key Vault Secrets User role |
| Key Vault | `kv-ztl-dev` | RBAC enabled, purge protection, soft delete 7d |
| Secret | `db-password` | Accessible only via Managed Identity |
| VNet | `vnet-ztl-dev` 10.0.0.0/16 | 3 subnets |
| NSGs | Per subnet | DenyAll inbound + outbound baseline |
| VM | `vm-ztl-dev` Ubuntu 22.04 B2ms | SSH key only, encryption_at_host, AMA installed |
| Log Analytics | `law-ztl-dev` | 30d retention, Defender for Cloud connected |
| Defender for Cloud | Servers P1 | Connected to LAW |
| Alert Rules | 3 KQL scheduled queries | Brute force, Key Vault ops, NSG changes |
| CI/CD | GitLab Pipeline | validate → plan → apply (manual on main) |
| Terraform state | Azure Blob Storage | `rg-tfstate-ztl` |

### Network Segmentation

| Subnet | CIDR | Service Endpoints |
|---|---|---|
| snet-workloads | 10.0.1.0/24 | Microsoft.KeyVault, Microsoft.Storage |
| snet-private-endpoints | 10.0.2.0/24 | — |
| snet-management | 10.0.3.0/24 | — |

## Repository Structure

| Path | Contents |
|---|---|
| [environments/dev](./environments/dev/) | Root Terraform config — provider, modules, LAW, Defender |
| [modules/identity](./modules/identity/) | Managed Identity, Key Vault, RBAC role assignments |
| [modules/networking](./modules/networking/) | VNet, subnets, NSGs with DenyAll baseline, associations |
| [modules/compute](./modules/compute/) | Linux VM, NIC, AMA extension, encryption at host |
| [modules/monitoring](./modules/monitoring/) | Action Group, 3 KQL alert rules, Diagnostic Settings |
| [docs](./docs/) | Architecture decisions, KQL queries |

## Security Controls Implemented

### Identity & Access
- User Assigned Managed Identity with least-privilege RBAC (`Key Vault Secrets User` only)
- Key Vault with RBAC authorization mode — no legacy access policies
- Purge protection enabled — accidental deletion cannot be reversed without retention period
- Entra ID Conditional Access: MFA required + geo-blocking

### Network
- VNet segmented into workloads, private-endpoints and management subnets
- NSG DenyAll inbound and outbound on every subnet as Zero Trust baseline
- Service Endpoints scoped to Key Vault and Storage on workloads subnet only

### Compute
- SSH key authentication only — password auth disabled
- `encryption_at_host = true` — covers OS disk, data disk and cache
- Azure Monitor Agent (AMA) installed — logs shipped to LAW

### Observability & Threat Detection
Three KQL scheduled query rules active in Azure Monitor:

| Alert | Table | Trigger |
|---|---|---|
| Brute Force Login | SigninLogs | 5+ failed logins same user/IP in 10 min |
| Key Vault Sensitive Ops | AzureDiagnostics | SecretSet / SecretDelete / SecretPurge / VaultPatch |
| NSG Rule Change | AzureActivity | write or delete on NETWORKSECURITYGROUPS |

Diagnostic Settings configured for Key Vault, Entra ID SigninLogs/AuditLogs and subscription Activity Log → all flowing to LAW.

## CI/CD Pipeline (GitLab)
validate → plan → apply (manual gate on main)

- Terraform image `hashicorp/terraform:1.8.0`
- Credentials injected via GitLab CI/CD variables (`ARM_CLIENT_ID`, `ARM_CLIENT_SECRET`, `ARM_SUBSCRIPTION_ID`, `ARM_TENANT_ID`)
- No secrets in code or `.tfvars` files — all sensitive variables marked `sensitive = true` in Terraform
- `tfplan.binary` artifact passed from plan to apply stage

## Key Design Decisions

**Why User Assigned Managed Identity instead of Service Principal with secrets?**
Managed Identity eliminates credential rotation entirely. No client secrets, no expiry, no leakage risk. The VM authenticates to Key Vault via its assigned identity — zero secrets in code or environment variables.

**Why RBAC on Key Vault instead of Access Policies?**
Access Policies are legacy and vault-scoped — they cannot be audited via Azure Policy as cleanly. RBAC uses standard Azure role assignments, visible in IAM, auditable in AzureActivity logs, and consistent with least-privilege across all Azure resources.

**Why DenyAll outbound on NSGs?**
True Zero Trust networking baseline — nothing leaves a subnet unless explicitly permitted. In a production scenario, allowlist rules would be added per workload need (HTTPS to specific endpoints, etc.). The lab intentionally keeps the baseline strict.

**Why `encryption_at_host` instead of Customer Managed Keys (CMK)?**
CMK via Disk Encryption Set requires additional Key Vault key permissions and a registered feature flag — viable in production but adds complexity beyond the lab scope. `encryption_at_host` covers OS disk, data disk and cache with platform-managed keys and requires no external DES resource.

**Why three separate Diagnostic Settings?**
Each log source (Key Vault, Entra ID, Activity Log) has a different resource scope and category set. Combining them is not possible — each requires its own `azurerm_monitor_diagnostic_setting` or `azurerm_monitor_aad_diagnostic_setting` resource.

## Real Incidents Debugged During Build

These are production-equivalent problems encountered and resolved during the lab:

| Problem | Root Cause | Fix |
|---|---|---|
| `terraform apply` fails on Key Vault secret | Operator missing `Key Vault Secrets Officer` role | Added role assignment for Terraform SP before secret resource |
| VM provisioning fails with EncryptionAtHost error | Feature not registered on subscription | `az feature register --namespace Microsoft.Compute --name EncryptionAtHost` + provider re-register |
| AMA extension failing silently | NSG DenyAll blocking outbound to Azure Monitor endpoints | Confirmed expected in lab — AMA requires outbound allowlist in production |
| Purge protection conflict on re-deploy | KV soft-deleted but purge protection prevents immediate recreate | `purge_soft_delete_on_destroy = true` in provider features block |
| GitLab pipeline auth failure | ARM_CLIENT_SECRET missing from CI/CD variables | Added all four ARM_ vars to GitLab project settings |

## What I Built

- Modular Terraform IaC — 4 modules (identity, networking, compute, monitoring) composable per environment
- Zero Trust network baseline — DenyAll NSGs, subnet segmentation, Service Endpoints
- Hardened Linux VM — no password auth, encryption at host, AMA telemetry
- Key Vault with RBAC and Managed Identity — no secrets in code, no manual rotation
- Conditional Access policy — MFA + geo-blocking via Entra ID
- Defender for Cloud P1 connected to Log Analytics
- Three KQL scheduled alert rules covering brute force, KV ops and NSG changes
- Diagnostic Settings for all relevant log sources → LAW
- GitLab CI/CD pipeline with manual apply gate on main branch

## Technologies

**Azure:** Entra ID, Conditional Access, Managed Identity, Key Vault, VNet, NSG, Linux VM, Azure Monitor Agent, Log Analytics Workspace, Defender for Cloud, Azure Monitor, Scheduled Query Rules, Diagnostic Settings, Azure Activity Log

**IaC:** Terraform 1.8, modular structure, remote state in Azure Blob Storage

**CI/CD:** GitLab CI/CD, hashicorp/terraform Docker image, artifact passing between stages

**Query Language:** KQL (SigninLogs, AzureDiagnostics, AzureActivity)

**Certification:** Microsoft Certified: Azure Administrator Associate (AZ-104)

## Status

- [x] Resource Group and tagging strategy
- [x] Managed Identity with least-privilege Key Vault RBAC
- [x] Key Vault — RBAC mode, purge protection, secret provisioned
- [x] VNet with 3 subnets and Service Endpoints
- [x] NSGs — DenyAll inbound + outbound baseline on all subnets
- [x] Linux VM — SSH only, encryption at host, AMA installed
- [x] Log Analytics Workspace — 30d retention
- [x] Defender for Cloud Servers P1 connected to LAW
- [x] Diagnostic Settings — Key Vault, Entra ID, Activity Log → LAW
- [x] KQL Alert Rule 1 — Brute force login detection
- [x] KQL Alert Rule 2 — Key Vault sensitive operations
- [x] KQL Alert Rule 3 — NSG rule modifications
- [x] GitLab CI/CD pipeline — validate → plan → apply (manual gate)
- [x] Terraform remote state in Azure Blob Storage
- [x] Documentation — design decisions and incident log

---

## Contact

[![LinkedIn](https://img.shields.io/badge/LinkedIn-Connect-0077B5?logo=linkedin)](https://www.linkedin.com/in/dteruelt/)
[![GitHub](https://img.shields.io/badge/GitHub-Profile-181717?logo=github)](https://github.com/DanielTeruel)
