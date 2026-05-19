#Requires -Version 5.1
<#
.SYNOPSIS
    Audits local administrator group membership across computers.

.DESCRIPTION
    Identifies all members of the local Administrators group on target computers.
    Critical for security audits to detect unauthorized admin accounts or excessive
    privileges. Flags domain accounts for review.

.PARAMETER ComputerName
    Target computer(s) to query. Defaults to local computer.

.PARAMETER ExportCSV
    If specified, exports results to CSV file.

.PARAMETER OutputPath
    Path for CSV export. Defaults to current directory with timestamp.

.PARAMETER Credential
    Alternate credentials for remote computer access.

.EXAMPLE
    .\Get-LocalAdmins.ps1
    Lists local administrators on current computer.

.EXAMPLE
    .\Get-LocalAdmins.ps1 -ComputerName "PC01","PC02" -ExportCSV
    Audits multiple computers and exports report.

.EXAMPLE
    Get-ADComputer -Filter * | Select -ExpandProperty Name | .\Get-LocalAdmins.ps1 -ExportCSV
    Audits all domain computers for local admin group membership.

.NOTES
    Author: Jeffin Sam Joji
    Date: May 19, 2026
    Version: 1.1

    Security Note: Regular audits help identify privilege creep and
    unauthorized administrative access.

    Note: Uses ADSI WinNT provider. Only direct group members are returned;
    nested group members are not expanded.
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory=$false, ValueFromPipeline=$true)]
    [ValidateNotNullOrEmpty()]
    [string[]]$ComputerName = $env:COMPUTERNAME,

    [Parameter(Mandatory=$false)]
    [switch]$ExportCSV,

    [Parameter(Mandatory=$false)]
    [string]$OutputPath = ".\LocalAdmins_$(Get-Date -Format 'yyyyMMdd_HHmmss').csv",

    [Parameter(Mandatory=$false)]
    [System.Management.Automation.PSCredential]$Credential
)

begin {
    Write-Verbose "Starting local administrator audit..."
    $Results = [System.Collections.Generic.List[PSCustomObject]]::new()
}

process {
    foreach ($Computer in $ComputerName) {
        Write-Host "Auditing local administrators on $Computer..." -ForegroundColor Cyan

        if (-not (Test-Connection -ComputerName $Computer -Count 1 -Quiet)) {
            Write-Warning "$Computer is unreachable"
            $Results.Add([PSCustomObject]@{
                ComputerName  = $Computer; AdminName = $null; AdminType = $null
                AccountType   = $null;     FullPath  = $null; FlagForReview = $null
                Status        = 'Unreachable'; ErrorMessage = 'Host unreachable'
            })
            continue
        }

        try {
            $InvokeParams = @{
                ComputerName = $Computer
                ScriptBlock  = {
                    $Group   = [ADSI]'WinNT://./Administrators,group'
                    $Members = $Group.Invoke('Members')

                    foreach ($Member in $Members) {
                        $MemberPath  = $Member.GetType().InvokeMember('ADsPath', 'GetProperty', $null, $Member, $null)
                        $MemberName  = $Member.GetType().InvokeMember('Name',    'GetProperty', $null, $Member, $null)
                        $MemberClass = $Member.GetType().InvokeMember('Class',   'GetProperty', $null, $Member, $null)

                        $AccountType = if ($MemberPath -like "WinNT://$env:USERDOMAIN/*") {
                            'Domain Account'
                        } else {
                            'Local Account'
                        }

                        [PSCustomObject]@{
                            Name        = $MemberName
                            Path        = $MemberPath
                            Type        = $MemberClass
                            AccountType = $AccountType
                        }
                    }
                }
                ErrorAction  = 'Stop'
            }
            if ($Credential) { $InvokeParams['Credential'] = $Credential }

            $Admins = Invoke-Command @InvokeParams

            foreach ($Admin in $Admins) {
                $Results.Add([PSCustomObject]@{
                    ComputerName  = $Computer
                    AdminName     = $Admin.Name
                    AdminType     = $Admin.Type
                    AccountType   = $Admin.AccountType
                    FullPath      = $Admin.Path
                    FlagForReview = if ($Admin.AccountType -eq 'Domain Account' -and
                                        $Admin.Name -ne 'Domain Admins' -and
                                        $Admin.Name -ne 'Enterprise Admins') { 'Yes' } else { 'No' }
                    Status        = 'Success'
                    ErrorMessage  = ''
                })
            }

            Write-Host "  Found $($Admins.Count) administrator(s)" -ForegroundColor Green

            $DomainUsers = $Admins | Where-Object {
                $_.AccountType -eq 'Domain Account' -and
                $_.Type        -eq 'User' -and
                $_.Name        -ne 'Domain Admins'
            }

            if ($DomainUsers) {
                Write-Host "  WARNING: Found $($DomainUsers.Count) domain user(s) with local admin rights" -ForegroundColor Yellow
            }
        }
        catch {
            Write-Error "Failed to query $Computer : $_"
            $Results.Add([PSCustomObject]@{
                ComputerName  = $Computer; AdminName = $null; AdminType = $null
                AccountType   = $null;     FullPath  = $null; FlagForReview = $null
                Status        = 'Failed'; ErrorMessage = $_.Exception.Message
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

    $Flagged = ($Results | Where-Object { $_.FlagForReview -eq 'Yes' }).Count

    Write-Host "`nSummary:" -ForegroundColor Cyan
    Write-Host "Total administrators found: $($Results.Count)" -ForegroundColor Yellow
    Write-Host "Flagged for review: $Flagged" -ForegroundColor $(if ($Flagged -gt 0) { 'Red' } else { 'Green' })

    $Results
}
