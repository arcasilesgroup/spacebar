# A small PowerShell script, enough of the language to colour.
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$Text
)

$Limit = 3

function Get-WordCounts {
    param([string]$InputText)

    $counts = @{}
    foreach ($word in $InputText.Split(' ')) {
        $key = $word.ToLower()
        $counts[$key] = 1 + ($counts[$key] ?? 0)
    }
    return $counts
}

Get-WordCounts -InputText $Text | Sort-Object -Property Value -Descending | Select-Object -First $Limit
