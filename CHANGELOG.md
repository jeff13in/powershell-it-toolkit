# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [1.1.0] - 2026-05-19

### Added
- `#Requires -Version 5.1` header on all five scripts
- `-Credential [PSCredential]` parameter on all scripts for alternate credentials in remote sessions
- `-ComplianceDaysWarning` and `-ComplianceDaysCritical` parameters to `Get-PatchStatus.ps1` — compliance window is now configurable instead of hardcoded
- `[ValidateNotNullOrEmpty()]` on all `$ComputerName` parameters
- `[ValidateRange(1, 99)]` on `Get-DiskSpaceReport.ps1` threshold parameters
- `[ValidateRange(1, 365)]` on `Get-PatchStatus.ps1` compliance day parameters
- `Test-Connection` pre-check in `Get-DiskSpaceReport.ps1` and `Get-InstalledSoftware.ps1` (already present in the other three)
- `Unreachable` status records when `Test-Connection` fails — hosts are now always represented in output and CSV exports
- Guard in `begin` block of `Get-DiskSpaceReport.ps1` to throw if `CriticalThreshold >= WarningThreshold`
- Guard in `begin` block of `Get-PatchStatus.ps1` to throw if `ComplianceDaysWarning >= ComplianceDaysCritical`
- Division-by-zero guard in `Get-DiskSpaceReport.ps1` for drives that report 0 bytes

### Changed
- Replaced `$Results += $object` array concatenation with `[System.Collections.Generic.List[PSCustomObject]]` across all scripts — eliminates O(n²) array rebuilding for large computer sets
- `Get-PatchStatus.ps1`: replaced deprecated `Get-EventLog` with `Get-WinEvent -FilterHashtable` for PowerShell 7 compatibility; property reference updated from `.TimeGenerated` to `.TimeCreated`
- `Get-PatchStatus.ps1`: consolidated three separate `Invoke-Command` round-trips to the same remote host into a single call
- `Get-SystemInfo.ps1`: replaced six individual `Get-CimInstance` calls with a single `New-CimSession`, reused for all queries and cleaned up in a `finally` block
- `Get-InstalledSoftware.ps1`: local/remote detection now uses `[System.Net.Dns]::GetHostName()` with case-normalised comparison, handling FQDNs, `localhost`, and `127.0.0.1`
- `Get-LocalAdmins.ps1`: replaced `-notlike "Domain Admins"` with `-ne "Domain Admins"` — the glob operator was semantically incorrect for exact-string comparison
- `Get-LocalAdmins.ps1`: replaced emoji in `Write-Host` with plain-text `WARNING:` prefix for encoding safety in non-UTF8 terminals and log files
- All scripts: error and unreachable objects now carry `$null` for every numeric/data field so CSV exports have consistent column structure
- All scripts: replaced `return $Results` in `end` blocks with bare pipeline output

### Fixed
- `Get-DiskSpaceReport.ps1`: divide-by-zero exception when a card reader or virtual drive reports `Size = 0`
- `Get-PatchStatus.ps1`: unreachable hosts were silently dropped from results when `continue` was hit after a failed `Test-Connection`
- `Get-SystemInfo.ps1`: same silent-drop issue on unreachable hosts

---

## [1.0.0] - 2026-05-19

### Added
- Initial release of the PowerShell IT Toolkit
- `Get-SystemInfo.ps1` — hardware and OS inventory via CIM
- `Get-DiskSpaceReport.ps1` — disk capacity monitoring with colour-coded output
- `Get-InstalledSoftware.ps1` — software inventory via registry (avoids `Win32_Product`)
- `Get-LocalAdmins.ps1` — local Administrators group audit with privilege flagging
- `Get-PatchStatus.ps1` — Windows Update compliance check with three-method reboot detection
- All scripts: `[CmdletBinding()]`, `begin/process/end` structure, `ValueFromPipeline`, `[PSCustomObject]` output, optional CSV export, colour-coded console output
