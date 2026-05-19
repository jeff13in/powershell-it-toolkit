#Requires -Version 5.1
<#
.SYNOPSIS
    Checks Windows Update status and identifies missing patches.

.DESCRIPTION
    Queries Windows Update to determine last update install date, pending reboot
    status, and Windows Update service state. Essential for patch compliance auditing.

.PARAMETER ComputerName
    Target computer(s) to query. Defaults to local computer.

.PARAMETER ComplianceDaysWarning
    Days since last update before a host is flagged as Warning. Default is 30.

.PARAMETER ComplianceDaysCritical
    Days since last update before a host is flagged as Non-Compliant. Default is 60.
    Must be greater than ComplianceDaysWarning.

.PARAMETER ExportCSV
    If specified, exports results to CSV file.

.PARAMETER OutputPath
    Path for CSV export. Defaults to current directory with timestamp.

.PARAMETER Credential
    Alternate credentials for remote computer access.

.EXAMPLE
    .\Get-PatchStatus.ps1
    Checks patch status on local computer.

.EXAMPLE
    .\Get-PatchStatus.ps1 -ComputerName "PC01","PC02" -ExportCSV
    Checks multiple computers and exports compliance report.

.EXAMPLE
    Get-ADComputer -Filter * | Select -ExpandProperty Name | .\Get-PatchStatus.ps1 -ExportCSV
    Checks all domain computers and generates compliance report.

.NOTES
    Author: Jeffin Sam Joji
    Date: May 19, 2026
    Version: 1.1

    Requirements:
    - Administrator privileges
    - Windows Update service accessible
    - WinRM enabled for remote queries
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory=$false, ValueFromPipeline=$true)]
    [ValidateNotNullOrEmpty()]
    [string[]]$ComputerName = $env:COMPUTERNAME,

    [Parameter(Mandatory=$false)]
    [ValidateRange(1, 365)]
    [int]$ComplianceDaysWarning = 30,

    [Parameter(Mandatory=$false)]
    [ValidateRange(1, 365)]
    [int]$ComplianceDaysCritical = 60,

    [Parameter(Mandatory=$false)]
    [switch]$ExportCSV,

    [Parameter(Mandatory=$false)]
    [string]$OutputPath = ".\PatchStatus_$(Get-Date -Format 'yyyyMMdd_HHmmss').csv",

    [Parameter(Mandatory=$false)]
    [System.Management.Automation.PSCredential]$Credential
)

begin {
    if ($ComplianceDaysWarning -ge $ComplianceDaysCritical) {
        throw "ComplianceDaysWarning ($ComplianceDaysWarning) must be less than ComplianceDaysCritical ($ComplianceDaysCritical)."
    }
    Write-Verbose "Starting Windows Update status check..."
    $Results = [System.Collections.Generic.List[PSCustomObject]]::new()
}

process {
    foreach ($Computer in $ComputerName) {
        Write-Host "Checking patch status on $Computer..." -ForegroundColor Cyan

        if (-not (Test-Connection -ComputerName $Computer -Count 1 -Quiet)) {
            Write-Warning "$Computer is unreachable"
            $Results.Add([PSCustomObject]@{
                ComputerName        = $Computer; LastUpdateInstalled  = $null
                DaysSinceLastUpdate = $null;     ComplianceStatus     = $null
                WUServiceStatus     = $null;     WUServiceStartType   = $null
                PendingReboot       = $null;     RebootReasons        = $null
                LastBootTime        = $null;     DaysSinceLastBoot    = $null
                OSVersion           = $null;     OSBuild              = $null
                Status              = 'Unreachable'; ErrorMessage     = 'Host unreachable'
            })
            continue
        }

        try {
            $WUService = Get-Service -Name wuauserv -ComputerName $Computer -ErrorAction Stop

            $LastUpdate = Get-WinEvent -ComputerName $Computer -FilterHashtable @{
                LogName      = 'System'
                Id           = 19
                ProviderName = 'Microsoft-Windows-WindowsUpdateClient'
            } -MaxEvents 1 -ErrorAction SilentlyContinue

            # Gather all reboot indicators in a single remote call to reduce round-trips
            $InvokeParams = @{
                ComputerName = $Computer
                ScriptBlock  = {
                    @{
                        PendingFileRename = Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' `
                                               -Name PendingFileRenameOperations -ErrorAction SilentlyContinue
                        CBSReboot         = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending' `
                                               -ErrorAction SilentlyContinue
                        WUReboot          = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired' `
                                               -ErrorAction SilentlyContinue
                    }
                }
                ErrorAction  = 'Stop'
            }
            if ($Credential) { $InvokeParams['Credential'] = $Credential }
            $RebootInfo = Invoke-Command @InvokeParams

            $PendingReboot = $false
            $RebootReasons = [System.Collections.Generic.List[string]]::new()

            if ($RebootInfo.PendingFileRename) { $PendingReboot = $true; $RebootReasons.Add('Pending File Rename') }
            if ($RebootInfo.CBSReboot)         { $PendingReboot = $true; $RebootReasons.Add('Component Based Servicing') }
            if ($RebootInfo.WUReboot)          { $PendingReboot = $true; $RebootReasons.Add('Windows Update') }

            $CimParams = @{ ClassName = 'Win32_OperatingSystem'; ComputerName = $Computer; ErrorAction = 'Stop' }
            if ($Credential) { $CimParams['Credential'] = $Credential }
            $OS = Get-CimInstance @CimParams

            $LastBoot            = $OS.LastBootUpTime
            $DaysSinceLastBoot   = ((Get-Date) - $LastBoot).Days
            $ComplianceStatus    = 'Unknown'
            $DaysSinceLastUpdate = 'N/A'

            if ($LastUpdate) {
                $DaysSinceLastUpdate = ((Get-Date) - $LastUpdate.TimeCreated).Days
                $ComplianceStatus    = if ($DaysSinceLastUpdate -le $ComplianceDaysWarning) { 'Compliant' }
                                       elseif ($DaysSinceLastUpdate -le $ComplianceDaysCritical) { 'Warning' }
                                       else { 'Non-Compliant' }
            }

            $Results.Add([PSCustomObject]@{
                ComputerName        = $Computer
                LastUpdateInstalled = if ($LastUpdate) { $LastUpdate.TimeCreated } else { 'Unknown' }
                DaysSinceLastUpdate = $DaysSinceLastUpdate
                ComplianceStatus    = $ComplianceStatus
                WUServiceStatus     = $WUService.Status
                WUServiceStartType  = $WUService.StartType
                PendingReboot       = $PendingReboot
                RebootReasons       = $RebootReasons -join '; '
                LastBootTime        = $LastBoot
                DaysSinceLastBoot   = $DaysSinceLastBoot
                OSVersion           = $OS.Caption
                OSBuild             = $OS.BuildNumber
                Status              = 'Success'
                ErrorMessage        = ''
            })

            Write-Host "  Last Update: $DaysSinceLastUpdate days ago" -ForegroundColor $(if ($ComplianceStatus -eq 'Compliant') { 'Green' } else { 'Yellow' })
            Write-Host "  Compliance: $ComplianceStatus"              -ForegroundColor $(if ($ComplianceStatus -eq 'Compliant') { 'Green' } elseif ($ComplianceStatus -eq 'Warning') { 'Yellow' } else { 'Red' })
            Write-Host "  Pending Reboot: $PendingReboot"             -ForegroundColor $(if ($PendingReboot) { 'Yellow' } else { 'Green' })
            Write-Host "  WU Service: $($WUService.Status)"           -ForegroundColor $(if ($WUService.Status -eq 'Running') { 'Green' } else { 'Red' })
        }
        catch {
            Write-Error "Failed to query $Computer : $_"
            $Results.Add([PSCustomObject]@{
                ComputerName        = $Computer; LastUpdateInstalled  = $null
                DaysSinceLastUpdate = $null;     ComplianceStatus     = $null
                WUServiceStatus     = $null;     WUServiceStartType   = $null
                PendingReboot       = $null;     RebootReasons        = $null
                LastBootTime        = $null;     DaysSinceLastBoot    = $null
                OSVersion           = $null;     OSBuild              = $null
                Status              = 'Failed';  ErrorMessage         = $_.Exception.Message
            })
        }

        Write-Host ""
    }
}

end {
    if ($ExportCSV) {
        $Results | Export-Csv -Path $OutputPath -NoTypeInformation
        Write-Host "Results exported to: $OutputPath" -ForegroundColor Green
    }

    Write-Host "`nSummary:" -ForegroundColor Cyan
    $Compliant    = ($Results | Where-Object { $_.ComplianceStatus -eq 'Compliant' }).Count
    $Warning      = ($Results | Where-Object { $_.ComplianceStatus -eq 'Warning' }).Count
    $NonCompliant = ($Results | Where-Object { $_.ComplianceStatus -eq 'Non-Compliant' }).Count

    Write-Host "Compliant: $Compliant"        -ForegroundColor Green
    Write-Host "Warning: $Warning"            -ForegroundColor Yellow
    Write-Host "Non-Compliant: $NonCompliant" -ForegroundColor Red

    $Results
}
