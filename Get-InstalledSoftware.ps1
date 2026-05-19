#Requires -Version 5.1
<#
.SYNOPSIS
    Retrieves list of installed software from local or remote computers.

.DESCRIPTION
    Queries registry to get a comprehensive list of installed applications with
    version numbers, publisher, and install date. Useful for software inventory
    audits and compliance checking.

.PARAMETER ComputerName
    Target computer(s) to query. Defaults to local computer.

.PARAMETER ExportCSV
    If specified, exports results to CSV file.

.PARAMETER OutputPath
    Path for CSV export. Defaults to current directory with timestamp.

.PARAMETER Credential
    Alternate credentials for remote computer access.

.EXAMPLE
    .\Get-InstalledSoftware.ps1
    Lists all installed software on local computer.

.EXAMPLE
    .\Get-InstalledSoftware.ps1 -ComputerName "PC01" -ExportCSV
    Gets installed software from PC01 and exports to CSV.

.EXAMPLE
    .\Get-InstalledSoftware.ps1 | Where-Object {$_.Publisher -like "*Microsoft*"}
    Filters to show only Microsoft products.

.NOTES
    Author: Jeffin Sam Joji
    Date: May 19, 2026
    Version: 1.1

    Note: Uses registry method for performance. Win32_Product triggers MSI reconfiguration
    and is intentionally avoided.
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory=$false, ValueFromPipeline=$true)]
    [ValidateNotNullOrEmpty()]
    [string[]]$ComputerName = $env:COMPUTERNAME,

    [Parameter(Mandatory=$false)]
    [switch]$ExportCSV,

    [Parameter(Mandatory=$false)]
    [string]$OutputPath = ".\InstalledSoftware_$(Get-Date -Format 'yyyyMMdd_HHmmss').csv",

    [Parameter(Mandatory=$false)]
    [System.Management.Automation.PSCredential]$Credential
)

begin {
    Write-Verbose "Starting software inventory collection..."
    $AllResults    = [System.Collections.Generic.List[PSCustomObject]]::new()
    $LocalHostName = [System.Net.Dns]::GetHostName().ToUpper()
}

process {
    foreach ($Computer in $ComputerName) {
        Write-Host "Querying installed software on $Computer..." -ForegroundColor Cyan

        if (-not (Test-Connection -ComputerName $Computer -Count 1 -Quiet)) {
            Write-Warning "$Computer is unreachable"
            continue
        }

        try {
            $RegistryPaths = @(
                'SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
                'SOFTWARE\Wow6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
            )

            $IsLocal = ($Computer.ToUpper() -eq $LocalHostName) -or
                       ($Computer.ToUpper() -eq $env:COMPUTERNAME.ToUpper()) -or
                       ($Computer -eq 'localhost') -or ($Computer -eq '127.0.0.1')

            $Software = [System.Collections.Generic.List[object]]::new()

            foreach ($Path in $RegistryPaths) {
                try {
                    if ($IsLocal) {
                        $Items = Get-ItemProperty "HKLM:\$Path" -ErrorAction SilentlyContinue
                    }
                    else {
                        $InvokeParams = @{
                            ComputerName = $Computer
                            ScriptBlock  = {
                                param($RegPath)
                                Get-ItemProperty "HKLM:\$RegPath" -ErrorAction SilentlyContinue
                            }
                            ArgumentList = $Path
                            ErrorAction  = 'Stop'
                        }
                        if ($Credential) { $InvokeParams['Credential'] = $Credential }
                        $Items = Invoke-Command @InvokeParams
                    }
                    if ($Items) { foreach ($Item in $Items) { $Software.Add($Item) } }
                }
                catch {
                    Write-Verbose "Could not access registry path $Path on $Computer : $_"
                }
            }

            $Results = $Software |
                Where-Object { $_.DisplayName -and -not $_.SystemComponent } |
                Select-Object @{N='ComputerName';E={$Computer}},
                              DisplayName,
                              DisplayVersion,
                              Publisher,
                              @{N='InstallDate';E={
                                  if ($_.InstallDate) {
                                      try { [datetime]::ParseExact($_.InstallDate, 'yyyyMMdd', $null).ToString('yyyy-MM-dd') }
                                      catch { $_.InstallDate }
                                  }
                              }},
                              InstallLocation,
                              UninstallString |
                Sort-Object DisplayName -Unique

            foreach ($Entry in $Results) { $AllResults.Add($Entry) }
            Write-Host "  Found $($Results.Count) installed applications" -ForegroundColor Green
        }
        catch {
            Write-Error "Failed to query $Computer : $_"
        }

        Write-Host ""
    }
}

end {
    if ($ExportCSV) {
        $AllResults | Export-Csv -Path $OutputPath -NoTypeInformation
        Write-Host "Results exported to: $OutputPath" -ForegroundColor Green
    }

    Write-Host "`nSummary:" -ForegroundColor Cyan
    Write-Host "Total applications found: $($AllResults.Count)" -ForegroundColor Yellow

    $AllResults
}
