# Read-only: a PractiTest test with its steps, or the instances of a set. Never prints the token.
param([string]$TestId, [string]$SetId)
$ErrorActionPreference = 'Stop'
$base = 'https://eu1-prod-api.practitest.app/api/v2/projects/16733'
$line = Get-Content 'C:\Users\herbert.nijkamp\Claude\practitest-access\credentials.env' | Where-Object { $_ -match '^\s*PRACTITEST_TOKEN\s*=' } | Select-Object -First 1
$headers = @{ PTToken = ($line -split '=', 2)[1].Trim().Trim('"').Trim("'") }
if ($TestId) {
  $t = Invoke-RestMethod -Uri "$base/tests/$TestId.json" -Headers $headers
  "test $TestId '$($t.data.attributes.name)' steps-count=$($t.data.attributes.'steps-count')"
  "description: $($t.data.attributes.description)"
  "preconditions: $($t.data.attributes.preconditions)"
  Start-Sleep -Milliseconds 2500
  $s = Invoke-RestMethod -Uri "$base/steps.json?test-ids=$TestId&page[size]=100" -Headers $headers
  foreach ($st in $s.data) { "step id $($st.id) pos $($st.attributes.position): $($st.attributes.description) => $($st.attributes.'expected-results')" }
}
if ($SetId) {
  $i = Invoke-RestMethod -Uri "$base/instances.json?set-ids=$SetId" -Headers $headers
  foreach ($x in $i.data) { "instance $($x.id): test $($x.attributes.'test-id') '$($x.attributes.name)' params=$($x.attributes.parameters | ConvertTo-Json -Compress)" }
}
