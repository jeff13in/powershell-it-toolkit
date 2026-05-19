#Requires -Version 5.1
<#
.SYNOPSIS
    Collects comprehensive system information from local or remote computers.

.DESCRIPTION
    Gathers detailed information including computer name, manufacturer, model,
    OS version, CPU, memory, disk space, network configuration, and last boot time.
    Uses CimSession for efficient batched queries. Useful for inventory management
    and troubleshooting.

.PARAMETER ComputerName
    Target computer(s) to query. Defaults to local computer.

.PARAMETER ExportCSV
    If specified, exports results to CSV file.

.PARAMETER OutputPath
    Path for CSV export. Defaults to current directory with timestamp.

.PARAMETER Credential
    Alternate credentials for remote computer access.

.EXAMPLE
    .\Get-SystemInfo.ps1
    Gets system information from local computer and displays in console.

.EXAMPLE
    .\Get-SystemInfo.ps1 -ComputerName "PC01","PC02" -ExportCSV
    Gets information from multiple computers and exports to CSV.

.EXAMPLE
    Get-ADComputer -Filter * | Select -ExpandProperty Name | .\Get-SystemInfo.ps1 -ExportCSV
    Queries all domain computers and exports results to CSV.

.NOTES
    Author: Jeffin Sam Joji
    Date: May 19, 2026
    Version: 1.1

    Requirements:
    - Administrator privileges for remote computers
    - WinRM enabled for remote queries
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory=$false, ValueFromPipeline=$true)]
    [ValidateNotNullOrEmpty()]
    [string[]]$ComputerName = $env:COMPUTERNAME,

    [Parameter(Mandatory=$false)]
    [switch]$ExportCSV,

    [Parameter(Mandatory=$false)]
    [string]$OutputPath = ".\SystemInfo_$(Get-Date -Format 'yyyyMMdd_HHmmss').csv",

    [Parameter(Mandatory=$false)]
    [System.Management.Automation.PSCredential]$Credential
)

begin {
    Write-Verbose "Starting system information collection..."
    $Results = [System.Collections.Generic.List[PSCustomObject]]::new()
}

process {
    foreach ($Computer in $ComputerName) {
        Write-Host "Querying $Computer..." -ForegroundColor Cyan

        if (-not (Test-Connection -ComputerName $Computer -Count 1 -Quiet)) {
            Write-Warning "$Computer is unreachable"
            $Results.Add([PSCustomObject]@{
                ComputerName     = $Computer;  Manufacturer     = $null; Model            = $null
                SerialNumber     = $null;      OperatingSystem  = $null; OSVersion        = $null
                OSBuild          = $null;      OSInstallDate    = $null; LastBootTime     = $null
                Uptime           = $null;      Processor        = $null; ProcessorCores   = $null
                TotalRAM_GB      = $null;      DiskSize_GB      = $null; DiskFree_GB      = $null
                DiskUsed_Percent = $null;      IPAddress        = $null; MACAddress       = $null
                DefaultGateway   = $null;      DNSServers       = $null; Domain           = $null
                Workgroup        = $null;      UserLoggedIn     = $null
                Status           = 'Unreachable'; ErrorMessage  = 'Host unreachable'
            })
            continue
        }

        $CimSession = $null
        try {
            $SessionParams = @{ ComputerName = $Computer; ErrorAction = 'Stop' }
            if ($Credential) { $SessionParams['Credential'] = $Credential }
            $CimSession = New-CimSession @SessionParams

            $OS        = Get-CimInstance -CimSession $CimSession -ClassName Win32_OperatingSystem                              -ErrorAction Stop
            $CS        = Get-CimInstance -CimSession $CimSession -ClassName Win32_ComputerSystem                               -ErrorAction Stop
            $BIOS      = Get-CimInstance -CimSession $CimSession -ClassName Win32_BIOS                                         -ErrorAction Stop
            $Processor = Get-CimInstance -CimSession $CimSession -ClassName Win32_Processor                                    -ErrorAction Stop | Select-Object -First 1
            $Disk      = Get-CimInstance -CimSession $CimSession -ClassName Win32_LogicalDisk           -Filter "DeviceID='C:'" -ErrorAction Stop
            $Network   = Get-CimInstance -CimSession $CimSession -ClassName Win32_NetworkAdapterConfiguration -Filter 'IPEnabled=True' -ErrorAction Stop | Select-Object -First 1

            $Uptime = (Get-Date) - $OS.LastBootUpTime

            $Results.Add([PSCustomObject]@{
                ComputerName     = $Computer
                Manufacturer     = $CS.Manufacturer
                Model            = $CS.Model
                SerialNumber     = $BIOS.SerialNumber
                OperatingSystem  = $OS.Caption
                OSVersion        = $OS.Version
                OSBuild          = $OS.BuildNumber
                OSInstallDate    = $OS.InstallDate
                LastBootTime     = $OS.LastBootUpTime
                Uptime           = "$($Uptime.Days) days, $($Uptime.Hours) hours"
                Processor        = $Processor.Name
                ProcessorCores   = $Processor.NumberOfCores
                TotalRAM_GB      = [math]::Round($CS.TotalPhysicalMemory / 1GB, 2)
                DiskSize_GB      = [math]::Round($Disk.Size / 1GB, 2)
                DiskFree_GB      = [math]::Round($Disk.FreeSpace / 1GB, 2)
                DiskUsed_Percent = [math]::Round((($Disk.Size - $Disk.FreeSpace) / $Disk.Size) * 100, 2)
                IPAddress        = $Network.IPAddress -join ', '
                MACAddress       = $Network.MACAddress
                DefaultGateway   = $Network.DefaultIPGateway -join ', '
                DNSServers       = $Network.DNSServerSearchOrder -join ', '
                Domain           = $CS.Domain
                Workgroup        = $CS.Workgroup
                UserLoggedIn     = $CS.UserName
                Status           = 'Success'
                ErrorMessage     = ''
            })

            Write-Host "  OS: $($OS.Caption) $($OS.Version)"                                                                        -ForegroundColor Green
            Write-Host "  RAM: $([math]::Round($CS.TotalPhysicalMemory / 1GB, 2)) GB"                                               -ForegroundColor Green
            Write-Host "  Disk: $([math]::Round($Disk.FreeSpace / 1GB, 2)) GB free of $([math]::Round($Disk.Size / 1GB, 2)) GB"    -ForegroundColor Green
            Write-Host "  Uptime: $($Uptime.Days) days"                                                                             -ForegroundColor Green
        }
        catch {
            Write-Error "Failed to query $Computer : $_"
            $Results.Add([PSCustomObject]@{
                ComputerName     = $Computer;  Manufacturer     = $null; Model            = $null
                SerialNumber     = $null;      OperatingSystem  = $null; OSVersion        = $null
                OSBuild          = $null;      OSInstallDate    = $null; LastBootTime     = $null
                Uptime           = $null;      Processor        = $null; ProcessorCores   = $null
                TotalRAM_GB      = $null;      DiskSize_GB      = $null; DiskFree_GB      = $null
                DiskUsed_Percent = $null;      IPAddress        = $null; MACAddress       = $null
                DefaultGateway   = $null;      DNSServers       = $null; Domain           = $null
                Workgroup        = $null;      UserLoggedIn     = $null
                Status           = 'Failed';   ErrorMessage     = $_.Exception.Message
            })
        }
        finally {
            if ($CimSession) { Remove-CimSession -CimSession $CimSession -ErrorAction SilentlyContinue }
        }

        Write-Host ""
    }
}

end {
    if ($ExportCSV) {
        $Results | Export-Csv -Path $OutputPath -NoTypeInformation
        Write-Host "Results exported to: $OutputPath" -ForegroundColor Green
    }

    $Results
}
