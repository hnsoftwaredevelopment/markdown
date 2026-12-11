# Creates scripted agent tests and test sets in PractiTest from a definition JSON (see _data\RC-4.34\pt-tests-V630.json).
# Dry run by default: prints the payloads (never the token). -Commit writes them.
# Token: C:\Users\herbert.nijkamp\Claude\practitest-access\credentials.env (PRACTITEST_TOKEN). Rate limit: 30 calls/min.
param([Parameter(Mandatory)][string]$Definition, [switch]$Commit, [string]$OutFile)
$ErrorActionPreference = 'Stop'
$base = 'https://eu1-prod-api.practitest.app/api/v2/projects/16733'
$def = Get-Content $Definition -Raw | ConvertFrom-Json
$fieldTestType = '---f-85196'; $fieldMachine = '---f-83396'
$testType = @('Release Candidate', 'Automated')

function New-TestPayload($t) {
    $pre = if ($t.precondition) { $t.precondition } else { $def.precondition }
    $steps = @(); $i = 1
    foreach ($s in $t.steps) { $steps += [ordered]@{ name = "Step $i"; description = $s[0]; 'expected-results' = $s[1] }; $i++ }
    [ordered]@{ data = [ordered]@{ type = 'tests'
            attributes = [ordered]@{ name = $t.name; description = $t.description; preconditions = $pre; 'test-type' = 'ScriptedTest'; priority = '3-normal'; status = 'Ready'
                'custom-fields' = [ordered]@{ $fieldTestType = $testType; $fieldMachine = @($def.machine) } }
            steps = [ordered]@{ data = $steps } } }
}

$headers = $null
if ($Commit) {
    $line = Get-Content 'C:\Users\herbert.nijkamp\Claude\practitest-access\credentials.env' | Where-Object { $_ -match '^\s*PRACTITEST_TOKEN\s*=' } | Select-Object -First 1
    $headers = @{ PTToken = ($line -split '=', 2)[1].Trim().Trim('"').Trim("'"); 'Content-Type' = 'application/json' }
}
function Invoke-PtPost([string]$Path, $Body) {
    Start-Sleep -Milliseconds 2500
    $json = $Body | ConvertTo-Json -Depth 10
    Invoke-RestMethod -Uri "$base/$Path" -Headers $headers -Method Post -Body ([Text.Encoding]::UTF8.GetBytes($json))
}

$ids = @{}; $log = [System.Collections.Generic.List[object]]::new()
foreach ($t in $def.tests) {
    $p = New-TestPayload $t
    if ($Commit) { $r = Invoke-PtPost 'tests.json' $p; $ids[$t.key] = $r.data.id; "created test $($t.key) id $($r.data.id): $($t.name)" }
    else { "DRY test $($t.key): $($t.name) ($($t.steps.Count) steps)"; $log.Add($p) }
}
foreach ($s in $def.sets) {
    $sp = [ordered]@{ data = [ordered]@{ type = 'sets'; attributes = [ordered]@{ name = $s.name; priority = '3-normal'
                'custom-fields' = [ordered]@{ $fieldTestType = $testType; $fieldMachine = @($def.machine) } } } }
    if ($Commit) {
        $r = Invoke-PtPost 'sets.json' $sp; $setId = $r.data.id; "created set '$($s.name)' id $setId"
        $inst = @($s.tests | ForEach-Object { [ordered]@{ type = 'instances'; attributes = [ordered]@{ 'set-id' = [int]$setId; 'test-id' = [int]$ids[$_] } } })
        $r2 = Invoke-PtPost 'instances.json' ([ordered]@{ data = $inst }); "  added $(@($r2.data).Count) instances"
    } else { "DRY set '$($s.name)': $($s.tests -join ', ')"; $log.Add($sp) }
}
if ($OutFile -and -not $Commit) { $log | ConvertTo-Json -Depth 10 | Set-Content $OutFile -Encoding utf8; "payloads written to $OutFile" }
if ($Commit -and $OutFile) { $ids | ConvertTo-Json | Set-Content $OutFile -Encoding utf8 }
