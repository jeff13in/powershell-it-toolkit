# PowerShell IT Toolkit

> Production-ready PowerShell scripts for Windows endpoint administration, security auditing, and patch compliance.

---

## Table of Contents

- [Overview](#overview)
- [Scripts](#scripts)
- [Requirements](#requirements)
- [Installation](#installation)
- [Usage](#usage)
- [Output Reference](#output-reference)
- [Best Practices](#best-practices)
- [Roadmap](#roadmap)
- [Author](#author)
- [License](#license)

---

## Overview

A collection of five production-ready PowerShell scripts covering the core pillars of Windows endpoint operations: **system inventory**, **patch compliance**, **security auditing**, and **capacity management**. Every script supports both local and remote computers, accepts pipeline input from Active Directory, and exports structured CSV output for reporting.

---

## Scripts

| Script | Category | Description |
|--------|----------|-------------|
| [`Get-SystemInfo.ps1`](#get-systeminfops1) | Inventory | Hardware, OS, network, and uptime snapshot |
| [`Get-DiskSpaceReport.ps1`](#get-diskspacereportps1) | Capacity | Drive utilisation with configurable thresholds |
| [`Get-InstalledSoftware.ps1`](#get-installedsoftwareps1) | Inventory | Full software inventory via registry |
| [`Get-LocalAdmins.ps1`](#get-localadminsps1) | Security | Local Administrators group audit |
| [`Get-PatchStatus.ps1`](#get-patchstatusps1) | Compliance | Windows Update status and pending reboots |

All scripts share a consistent interface:

```powershell
-ComputerName <string[]>    # One or more targets; accepts pipeline input
-ExportCSV                  # Write results to a timestamped CSV
-OutputPath <string>        # Override the default CSV path
-Credential <PSCredential>  # Alternate credentials for remote access
-Verbose                    # Show detailed progress
```

---

## Requirements

| Requirement | Details |
|-------------|---------|
| PowerShell | 5.1 or later |
| Privileges | Local Administrator on each target |
| Remote access | WinRM enabled on target computers |
| Network | ICMP (ping) and WinRM (TCP 5985/5986) to targets |
| Optional | ActiveDirectory module for AD-based pipelines |

---

## Installation

1. **Clone the repository:**

   ```powershell
   git clone https://github.com/jeff13in/powershell-it-toolkit.git
   cd powershell-it-toolkit
   ```

2. **Unblock scripts** if downloaded from the internet:

   ```powershell
   Get-ChildItem -Path . -Filter *.ps1 | Unblock-File
   ```

3. **Verify execution policy** allows local scripts:

   ```powershell
   Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser
   ```

No external modules or dependencies required beyond standard Windows PowerShell.

---

## Usage

### Get-SystemInfo.ps1

Collects hardware model, serial number, OS version, CPU, RAM, C: drive usage, network configuration, and uptime.

```powershell
# Local computer
.\Get-SystemInfo.ps1

# Multiple remote computers
.\Get-SystemInfo.ps1 -ComputerName "PC01","PC02"

# Export to CSV
.\Get-SystemInfo.ps1 -ComputerName "PC01" -ExportCSV

# Alternate credentials
.\Get-SystemInfo.ps1 -ComputerName "PC01" -Credential (Get-Credential)

# All domain computers
Get-ADComputer -Filter * |
    Select-Object -ExpandProperty Name |
    .\Get-SystemInfo.ps1 -ExportCSV
```

---

### Get-DiskSpaceReport.ps1

Scans all fixed drives and flags drives below configurable free-space thresholds. Defaults: Warning at 20%, Critical at 10%.

```powershell
# Local check with defaults
.\Get-DiskSpaceReport.ps1

# Custom thresholds
.\Get-DiskSpaceReport.ps1 -WarningThreshold 25 -CriticalThreshold 15

# Remote computers with CSV export
.\Get-DiskSpaceReport.ps1 -ComputerName "PC01","PC02" -ExportCSV

# All domain computers
Get-ADComputer -Filter * |
    Select-Object -ExpandProperty Name |
    .\Get-DiskSpaceReport.ps1 -WarningThreshold 30 -ExportCSV
```

---

### Get-InstalledSoftware.ps1

Queries both 32-bit and 64-bit Uninstall registry keys. Faster and safer than `Win32_Product`, which triggers MSI reconfiguration.

```powershell
# Local inventory
.\Get-InstalledSoftware.ps1

# Filter by publisher
.\Get-InstalledSoftware.ps1 | Where-Object { $_.Publisher -like "*Microsoft*" }

# Remote with CSV
.\Get-InstalledSoftware.ps1 -ComputerName "PC01" -ExportCSV

# Find a specific application across the domain
Get-ADComputer -Filter * |
    Select-Object -ExpandProperty Name |
    .\Get-InstalledSoftware.ps1 |
    Where-Object { $_.DisplayName -like "*Chrome*" }
```

---

### Get-LocalAdmins.ps1

Enumerates the local Administrators group and flags domain user accounts that are not `Domain Admins` or `Enterprise Admins` for privilege review.

```powershell
# Local audit
.\Get-LocalAdmins.ps1

# Multiple computers with CSV
.\Get-LocalAdmins.ps1 -ComputerName "PC01","PC02" -ExportCSV

# Full domain privilege audit
Get-ADComputer -Filter * |
    Select-Object -ExpandProperty Name |
    .\Get-LocalAdmins.ps1 -ExportCSV

# Show only flagged accounts
.\Get-LocalAdmins.ps1 -ComputerName "PC01" |
    Where-Object { $_.FlagForReview -eq "Yes" }
```

---

### Get-PatchStatus.ps1

Reports last update install date, Windows Update service status, pending reboot indicators (file rename, CBS, WU), and compliance status against configurable day thresholds.

```powershell
# Local check
.\Get-PatchStatus.ps1

# Custom compliance windows
.\Get-PatchStatus.ps1 -ComplianceDaysWarning 14 -ComplianceDaysCritical 30

# Remote compliance report
.\Get-PatchStatus.ps1 -ComputerName "PC01","PC02" -ExportCSV

# All domain computers
Get-ADComputer -Filter * |
    Select-Object -ExpandProperty Name |
    .\Get-PatchStatus.ps1 -ExportCSV

# Show non-compliant machines only
.\Get-PatchStatus.ps1 -ComputerName "PC01" |
    Where-Object { $_.ComplianceStatus -eq "Non-Compliant" }
```

---

## Output Reference

Every script emits `[PSCustomObject]` records to the pipeline with a consistent `Status` field:

| Status | Meaning |
|--------|---------|
| `Success` | Query completed successfully |
| `Unreachable` | Host did not respond to ping pre-check |
| `Failed` | Query failed; details in `ErrorMessage` |

All numeric fields are `$null` on `Unreachable` and `Failed` records, so CSV exports have consistent column structure regardless of connectivity.

### Sample console output

```
Checking patch status on PC01...
  Last Update: 12 days ago
  Compliance: Compliant
  Pending Reboot: False
  WU Service: Running

Summary:
Compliant: 1
Warning: 0
Non-Compliant: 0
```

---

## Best Practices

| Frequency | Script | Purpose |
|-----------|--------|---------|
| Weekly | `Get-PatchStatus.ps1` | Patch compliance monitoring |
| Weekly | `Get-DiskSpaceReport.ps1` | Proactive capacity management |
| Monthly | `Get-LocalAdmins.ps1` | Privilege creep detection |
| On-demand | `Get-SystemInfo.ps1` | Incident baseline collection |
| On-demand | `Get-InstalledSoftware.ps1` | Unauthorized application detection |

For executive reporting, always use `-ExportCSV` and import the output into Excel or Power BI.

---

## Roadmap

**Phase 2 (Planned)**
- User onboarding and offboarding automation
- Group Policy compliance reporting
- Security baseline configuration scripts
- Automated remediation for common findings

**Phase 3 (Future)**
- HTML report generation
- Email alerting for critical thresholds
- Scheduled task templates for unattended runs
- Ticketing system integration

---

## Author

**Jeffin Sam Joji**
Computer Science (Honours) — Brock University

- Email: ejffinsam14@gmail.com
- GitHub: [github.com/jeff13in](https://github.com/jeff13in)
- LinkedIn: [linkedin.com/in/jeffin-sam-joji](https://linkedin.com/in/jeffin-sam-joji)

*Developed as part of infrastructure skills preparation for a Technical Analyst role at Niagara Health, demonstrating PowerShell automation proficiency for endpoint operations.*

---

## License

This project is licensed under the MIT License — see [LICENSE](LICENSE) for details.
