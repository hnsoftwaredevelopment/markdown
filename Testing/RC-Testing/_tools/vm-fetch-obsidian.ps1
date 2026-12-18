# Fetches documents that Claude on the vacam-ui VM wrote to C:\Users\test\Obsidian-out into this Obsidian vault.
# Run on the laptop with Windows PowerShell 5.1. Uses PowerShell Direct (VM must be running).
# The folder structure under Obsidian-out mirrors the vault (Testing\Ticket-Testing\..., Testing\RC-Testing\...).
# A vault file that is newer than the VM file is never overwritten: it is reported as a conflict.
# Fetched files are moved on the VM to Obsidian-out\_fetched\<timestamp>\ so they are not fetched twice.
# -WhatIf shows what would happen without copying or moving anything.
param([pscredential]$Credential, [string]$VMName = 'vacam-debug-reproduce-machine', [switch]$WhatIf)
$ErrorActionPreference = 'Stop'
$vault = 'C:\DevOps\hnsoftwaredevelopment\Obsidian'
$out = 'C:\Users\test\Obsidian-out'
if (-not $Credential) { $Credential = Get-Credential -UserName 'test' -Message "Login of the VM user on $VMName" }
$s = New-PSSession -VMName $VMName -Credential $Credential
try {
    $files = Invoke-Command -Session $s -ArgumentList $out -ScriptBlock { param($out)
        if (Test-Path $out) {
            Get-ChildItem $out -Recurse -File | Where-Object { $_.FullName -notlike "$out\_fetched\*" } |
                ForEach-Object { [pscustomobject]@{ Rel = $_.FullName.Substring($out.Length + 1); Time = $_.LastWriteTimeUtc } }
        } }
    if (-not $files) { 'Nothing to fetch.'; return }
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'; $done = @()
    foreach ($f in $files) {
        $dest = Join-Path $vault $f.Rel
        if ((Test-Path $dest) -and (Get-Item $dest).LastWriteTimeUtc -gt $f.Time) { "CONFLICT (vault is newer, skipped): $($f.Rel)"; continue }
        $verb = if (Test-Path $dest) { 'UPDATE' } else { 'NEW' }
        "$verb $($f.Rel)"
        if ($WhatIf) { continue }
        New-Item -ItemType Directory -Force (Split-Path $dest) | Out-Null
        Copy-Item -FromSession $s -Path (Join-Path $out $f.Rel) -Destination $dest -Force
        $done += $f.Rel
    }
    if ($done) {
        Invoke-Command -Session $s -ArgumentList $out, $stamp, $done -ScriptBlock { param($out, $stamp, $done)
            foreach ($r in $done) { $t = Join-Path "$out\_fetched\$stamp" $r; New-Item -ItemType Directory -Force (Split-Path $t) | Out-Null; Move-Item (Join-Path $out $r) $t } }
        "Fetched $($done.Count) file(s); moved on the VM to $out\_fetched\$stamp"
    }
} finally { Remove-PSSession $s }
