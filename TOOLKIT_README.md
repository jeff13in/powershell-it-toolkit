# PowerShell Endpoint Management Toolkit

> Production-ready PowerShell scripts for Windows endpoint administration

## Overview

This toolkit provides a collection of professional PowerShell scripts designed for common IT operations tasks including system inventory, patch compliance, security auditing, and capacity management. Each script follows Microsoft PowerShell best practices with comprehensive help, parameter validation, error handling, and structured output.

## Available Scripts

### System Inventory

**Get-SystemInfo.ps1**
- Collects comprehensive system information: hardware, OS, network, uptime
- Supports local and remote computers
- CSV export for reporting
- **Use Cases**: Asset inventory, troubleshooting baseline, hardware audits

```powershell
# Example usage
.\Get-SystemInfo.ps1
.\Get-SystemInfo.ps1 -ComputerName "PC01","PC02" -ExportCSV
```

**Get-InstalledSoftware.ps1**
- Queries registry for complete software inventory
- Includes version numbers, publisher, install dates
- Fast registry method (faster than Win32_Product)
- **Use Cases**: Software license audits, unauthorized app detection, version compliance

```powershell
# Example usage
.\Get-InstalledSoftware.ps1 | Where-Object {$_.Publisher -like "*Microsoft*"}
.\Get-InstalledSoftware.ps1 -ComputerName "PC01" -ExportCSV
```

### Patch Management

**Get-PatchStatus.ps1**
- Checks Windows Update compliance status
- Identifies pending reboots and their causes
- Reports last update date and service status
- Compliance thresholds: <30 days = Compliant, 30-60 = Warning, >60 = Non-Compliant
- **Use Cases**: Patch compliance reporting, vulnerability management, SLA monitoring

```powershell
# Example usage
.\Get-PatchStatus.ps1
.\Get-PatchStatus.ps1 -ComputerName (Get-ADComputer -Filter *).Name -ExportCSV
```

### Security Auditing

**Get-LocalAdmins.ps1**
- Audits local Administrators group membership
- Flags domain user accounts with local admin rights
- Identifies excessive privilege for review
- **Use Cases**: Privilege escalation detection, least privilege enforcement, SOX compliance

```powershell
# Example usage
.\Get-LocalAdmins.ps1
.\Get-LocalAdmins.ps1 -ComputerName "PC01","PC02" -ExportCSV
```

### Capacity Management

**Get-DiskSpaceReport.ps1**
- Monitors all logical drives across computers
- Configurable warning and critical thresholds
- Color-coded alerts for capacity issues
- **Use Cases**: Proactive capacity planning, storage optimization, preventing disk full incidents

```powershell
# Example usage
.\Get-DiskSpaceReport.ps1 -WarningThreshold 30 -CriticalThreshold 15
.\Get-DiskSpaceReport.ps1 -ComputerName (Get-ADComputer -Filter *).Name -ExportCSV
```

## Features

All scripts include:

✅ **Comprehensive Help** - Full comment-based help with synopsis, description, parameters, and examples  
✅ **Parameter Validation** - Type checking, mandatory flags, default values  
✅ **Error Handling** - Try/catch blocks with meaningful error messages  
✅ **Pipeline Support** - Accept computer names via pipeline from AD queries  
✅ **CSV Export** - Optional structured output for reporting and analysis  
✅ **Color-Coded Output** - Visual status indicators for quick scanning  
✅ **Local & Remote** - Query local computer or remote systems via CIM/WMI  
✅ **Structured Results** - PSCustomObject output for further processing  

## Installation

```powershell
# Clone repository
git clone https://github.com/jeff13in/powershell-endpoint-toolkit.git
cd powershell-endpoint-toolkit

# No installation required - scripts are ready to run
# Optional: Add directory to $env:PATH for system-wide access
```

## Requirements

- **PowerShell 5.1** or later (Windows PowerShell)
- **Administrator privileges** for most operations
- **WinRM enabled** for remote computer queries
- **Network connectivity** to target computers

## Usage Patterns

### Single Computer

```powershell
.\Get-SystemInfo.ps1
.\Get-PatchStatus.ps1
.\Get-LocalAdmins.ps1
```

### Multiple Specific Computers

```powershell
$Computers = "PC01","PC02","PC03"
$Computers | .\Get-SystemInfo.ps1 -ExportCSV
```

### All Domain Computers

```powershell
# Requires Active Directory module
Get-ADComputer -Filter * | 
    Select-Object -ExpandProperty Name | 
    .\Get-PatchStatus.ps1 -ExportCSV
```

### Filtered Computer Sets

```powershell
# All Windows 11 computers
Get-ADComputer -Filter {OperatingSystem -like "*Windows 11*"} | 
    Select-Object -ExpandProperty Name |
    .\Get-InstalledSoftware.ps1 -ExportCSV

# Computers from specific OU
Get-ADComputer -SearchBase "OU=Workstations,DC=corp,DC=local" -Filter * |
    Select-Object -ExpandProperty Name |
    .\Get-DiskSpaceReport.ps1 -ExportCSV
```

## Output Examples

### Console Output (Interactive)
```
Querying PC01...
  OS: Microsoft Windows 11 Pro 10.0.22631
  RAM: 16 GB
  Disk: 245.89 GB free of 476.21 GB
  Uptime: 7 days

Summary:
Total applications found: 127
```

### CSV Export (Reporting)
```csv
ComputerName,OperatingSystem,OSVersion,TotalRAM_GB,DiskFree_GB,Uptime
PC01,Windows 11 Pro,10.0.22631,16,245.89,7 days
PC02,Windows 11 Pro,10.0.22631,32,1024.45,14 days
```

## Best Practices

**Daily Operations**:
- Run `Get-PatchStatus.ps1` weekly for compliance monitoring
- Run `Get-DiskSpaceReport.ps1` weekly for capacity planning
- Run `Get-LocalAdmins.ps1` monthly for security audits

**Troubleshooting**:
- Use `Get-SystemInfo.ps1` as first step to gather baseline data
- Compare `Get-InstalledSoftware.ps1` results to detect unauthorized apps

**Reporting**:
- Always use `-ExportCSV` for executive reporting
- Import CSV into Excel/Power BI for visualization
- Combine results with other data sources for comprehensive dashboards

## Alignment with IT Operations

These scripts directly support:

- **Endpoint Management**: System inventory, software tracking, capacity monitoring
- **Patch Compliance**: Windows Update status, missing patches, reboot tracking
- **Security Operations**: Admin privilege audits, unauthorized software detection
- **Service Desk**: Rapid information gathering for incident response
- **Reporting**: Automated compliance reporting for management and auditors

## Roadmap

**Phase 2 (Planned)**:
- User management automation (onboarding, offboarding)
- Group Policy reporting scripts
- Security baseline configuration scripts
- Automated remediation scripts

**Phase 3 (Future)**:
- Integration with ticketing systems
- Scheduled task templates for automation
- HTML report generation
- Email alerting for critical findings

## Contributing

This is a personal learning project. Feedback and suggestions welcome via GitHub issues.

## License

MIT License - Free to use and modify

## Author

**Jeffin Sam Joji**  
Computer Science (Honours) | Brock University  
Graduating April 2026

📧 ejffinsam14@gmail.com  
🔗 [LinkedIn](https://linkedin.com/in/jeffin-sam-joji)  
💻 [GitHub](https://github.com/jeff13in)  
🌐 [Portfolio](https://github.com/jeff13in/niagara-health-preparation)

---

**Project Purpose**: Developed as part of infrastructure skills preparation for Technical Analyst role at Niagara Health, demonstrating PowerShell automation proficiency for endpoint operations.

**Last Updated**: May 19, 2026  
**Version**: 1.0  
**Scripts Completed**: 5 of 20 (target)
