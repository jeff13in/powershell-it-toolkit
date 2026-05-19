#Requires -Version 5.1
<#
.SYNOPSIS
    Monitors disk space usage and generates capacity reports.

.DESCRIPTION
    Scans all logical drives on target computers and reports size, free space,
    and usage percentage. Highlights drives below specified threshold for
    proactive capacity management.

.PARAMETER ComputerName
    Target computer(s) to query. Defaults to local computer.

.PARAMETER WarningThreshold
    Percentage of free space below which a drive is flagged as Warning. Default is 20%.

.PARAMETER CriticalThreshold
    Percentage of free space below which a drive is flagged as Critical. Default is 10%.
    Must be less than WarningThreshold.

.PARAMETER ExportCSV
    If specified, exports results to CSV file.

.PARAMETER OutputPath
    Path for CSV export. Defaults to current directory with timestamp.

.PARAMETER Credential
    Alternate credentials for remote computer access.

.EXAMPLE
    .\Get-DiskSpaceReport.ps1
    Checks disk space on local computer.

.EXAMPLE
    .\Get-DiskSpaceReport.ps1 -ComputerName "PC01","PC02" -WarningThreshold 30
    Checks multiple computers with 30% warning threshold.

.EXAMPLE
    Get-ADComputer -Filter * | Select -ExpandProperty Name | .\Get-DiskSpaceReport.ps1 -ExportCSV
    Generates capacity report for all domain computers.

.NOTES
    Author: Jeffin Sam Joji
    Date: May 19, 2026
    Version: 1.1

    Best Practice: Run weekly to identify capacity issues before they impact operations.
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory=$false, ValueFromPipeline=$true)]
    [ValidateNotNullOrEmpty()]
    [string[]]$ComputerName = $env:COMPUTERNAME,

    [Parameter(Mandatory=$false)]
    [ValidateRange(1, 99)]
    [int]$WarningThreshold = 20,

    [Parameter(Mandatory=$false)]
    [ValidateRange(1, 99)]
    [int]$CriticalThreshold = 10,

    [Parameter(Mandatory=$false)]
    [switch]$ExportCSV,

    [Parameter(Mandatory=$false)]
    [string]$OutputPath = ".\DiskSpaceReport_$(Get-Date -Format 'yyyyMMdd_HHmmss').csv",

    [Parameter(Mandatory=$false)]
    [System.Management.Automation.PSCredential]$Credential
)

begin {
    if ($CriticalThreshold -ge $WarningThreshold) {
        throw "CriticalThreshold ($CriticalThreshold) must be less than WarningThreshold ($WarningThreshold)."
    }
    Write-Verbose "Starting disk space inventory..."
    $Results = [System.Collections.Generic.List[PSCustomObject]]::new()
}

process {
    foreach ($Computer in $ComputerName) {
        Write-Host "Checking disk space on $Computer..." -ForegroundColor Cyan

        if (-not (Test-Connection -ComputerName $Computer -Count 1 -Quiet)) {
            Write-Warning "$Computer is unreachable"
            $Results.Add([PSCustomObject]@{
                ComputerName = $Computer; Drive = $null; VolumeName = $null
                TotalSize_GB = $null; UsedSpace_GB = $null; FreeSpace_GB = $null
                PercentUsed  = $null; PercentFree = $null
                Status       = 'Unreachable'; FileSystem = $null; ErrorMessage = 'Host unreachable'
            })
            continue
        }

        try {
            $CimParams = @{
                ClassName    = 'Win32_LogicalDisk'
                ComputerName = $Computer
                Filter       = 'DriveType=3'
                ErrorAction  = 'Stop'
            }
            if ($Credential) { $CimParams['Credential'] = $Credential }

            $Disks = Get-CimInstance @CimParams

            foreach ($Disk in $Disks) {
                if ($Disk.Size -eq 0) {
                    Write-Warning "  $($Disk.DeviceID) on $Computer reports 0 bytes total — skipping"
                    continue
                }

                $SizeGB      = [math]::Round($Disk.Size / 1GB, 2)
                $FreeGB      = [math]::Round($Disk.FreeSpace / 1GB, 2)
                $UsedGB      = $SizeGB - $FreeGB
                $PercentFree = [math]::Round(($Disk.FreeSpace / $Disk.Size) * 100, 2)
                $PercentUsed = 100 - $PercentFree

                $Status = if ($PercentFree -le $CriticalThreshold) { 'Critical' }
                          elseif ($PercentFree -le $WarningThreshold) { 'Warning' }
                          else { 'Healthy' }

                $Results.Add([PSCustomObject]@{
                    ComputerName = $Computer
                    Drive        = $Disk.DeviceID
                    VolumeName   = $Disk.VolumeName
                    TotalSize_GB = $SizeGB
                    UsedSpace_GB = $UsedGB
                    FreeSpace_GB = $FreeGB
                    PercentUsed  = $PercentUsed
                    PercentFree  = $PercentFree
                    Status       = $Status
                    FileSystem   = $Disk.FileSystem
                    ErrorMessage = ''
                })

                $Color = switch ($Status) {
                    'Critical' { 'Red' }
                    'Warning'  { 'Yellow' }
                    default    { 'Green' }
                }
                Write-Host "  $($Disk.DeviceID) - $FreeGB GB free of $SizeGB GB ($PercentFree% free) - $Status" -ForegroundColor $Color
            }
        }
        catch {
            Write-Error "Failed to query $Computer : $_"
            $Results.Add([PSCustomObject]@{
                ComputerName = $Computer; Drive = $null; VolumeName = $null
                TotalSize_GB = $null; UsedSpace_GB = $null; FreeSpace_GB = $null
                PercentUsed  = $null; PercentFree = $null
                Status       = 'Failed'; FileSystem = $null; ErrorMessage = $_.Exception.Message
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
    $Critical = ($Results | Where-Object { $_.Status -eq 'Critical' }).Count
    $Warning  = ($Results | Where-Object { $_.Status -eq 'Warning' }).Count
    $Healthy  = ($Results | Where-Object { $_.Status -eq 'Healthy' }).Count

    Write-Host "Critical: $Critical" -ForegroundColor $(if ($Critical -gt 0) { 'Red' }    else { 'Gray' })
    Write-Host "Warning: $Warning"   -ForegroundColor $(if ($Warning -gt 0)  { 'Yellow' } else { 'Gray' })
    Write-Host "Healthy: $Healthy"   -ForegroundColor Green

    $Results
}
