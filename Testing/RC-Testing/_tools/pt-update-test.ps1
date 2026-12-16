# Updates an existing scripted PractiTest test from a definition JSON (see _data\RC-4.34\pt-update-RT-01.json):
# description, and steps by position: existing steps are changed in place (PUT steps/<id>), extra steps are added at
# the end (POST steps), surplus old steps are deleted. The API cannot reorder steps.
# Dry run by default: reads the test (GET only) and prints old -> new per step. -Commit writes. Never prints the token.
param([Parameter(Mandatory)][string]$Definition, [switch]$Commit)
$ErrorActionPreference = 'Stop'
$base = 'https://eu1-prod-api.practitest.app/api/v2/projects/16733'
$def = Get-Content $Definition -Raw -Encoding UTF8 | ConvertFrom-Json
$line = Get-Content 'C:\Users\herbert.nijkamp\Claude\practitest-access\credentials.env' | Where-Object { $_ -match '^\s*PRACTITEST_TOKEN\s*=' } | Select-Object -First 1
$headers = @{ PTToken = ($line -split '=', 2)[1].Trim().Trim('"').Trim("'"); 'Content-Type' = 'application/json' }
function Invoke-Pt([string]$Method, [string]$Path, $Body) {
    Start-Sleep -Milliseconds 2500
    $p = @{ Uri = "$base/$Path"; Headers = $headers; Method = $Method }
    if ($Body) { $p.Body = [Text.Encoding]::UTF8.GetBytes(($Body | ConvertTo-Json -Depth 10)) }
    Invoke-RestMethod @p
}

$tid = $def.testId
$t = Invoke-Pt Get "tests/$tid.json"
"test $tid '$($t.data.attributes.name)'"
if ($t.data.attributes.description -ne $def.description) {
    "DESCRIPTION old: $($t.data.attributes.description)"
    "DESCRIPTION new: $($def.description)"
    if ($Commit) { $null = Invoke-Pt Put "tests/$tid.json" @{ data = @{ type = 'tests'; attributes = @{ description = $def.description } } }; '  -> updated' }
}
$old = @((Invoke-Pt Get "steps.json?test-ids=$tid&page[size]=100").data | Sort-Object { [int]$_.attributes.position })
$new = @($def.steps)
$add = @()
for ($i = 0; $i -lt [Math]::Max($old.Count, $new.Count); $i++) {
    $n = $i + 1
    if ($i -lt $new.Count) { $d = $new[$i][0]; $e = $new[$i][1] }
    if ($i -lt $old.Count -and $i -lt $new.Count) {
        $o = $old[$i].attributes
        if ($o.description -eq $d -and $o.'expected-results' -eq $e) { "STEP $n unchanged"; continue }
        "STEP $n UPDATE (id $($old[$i].id))"; "   old: $($o.description) => $($o.'expected-results')"; "   new: $d => $e"
        if ($Commit) { $null = Invoke-Pt Put "steps/$($old[$i].id).json" @{ data = @{ type = 'steps'; attributes = @{ name = "Step $n"; description = $d; 'expected-results' = $e } } } }
    } elseif ($i -lt $new.Count) {
        "STEP $n ADD"; "   new: $d => $e"
        $add += [ordered]@{ name = "Step $n"; description = $d; 'expected-results' = $e }
    } else {
        "STEP $n DELETE (id $($old[$i].id)): $($old[$i].attributes.description)"
        if ($Commit) { $null = Invoke-Pt Delete "steps/$($old[$i].id).json" }
    }
}
if ($add.Count -and $Commit) { $null = Invoke-Pt Post 'steps.json' @{ data = @{ type = 'steps'; attributes = @{ 'test-id' = [int]$tid; steps = $add } } }; "  -> added $($add.Count) steps" }
if (-not $Commit) { 'DRY RUN: nothing written. Use -Commit to write.' }
