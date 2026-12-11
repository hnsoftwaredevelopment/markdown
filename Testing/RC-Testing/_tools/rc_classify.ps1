# PowerShell port of rc_classify.py (classify + areas), for laptops without Python.
# Usage: .\rc_classify.ps1 -Commits commits.txt -Numstat numstat.txt -Out analysis.json [-Machine V630]
param([Parameter(Mandatory)][string]$Commits, [Parameter(Mandatory)][string]$Numstat, [Parameter(Mandatory)][string]$Out, [string]$Machine = '', [switch]$Mk2)  # -Mk2: V630-MK2 uses Drill_V2, count it for V630
$ALL = @('V630', 'V631', 'V633', 'VB Standard', 'WB Standard + Probe Truck', 'VB 1040/1250')
$DRILL = @('V630', 'V631', 'V633')
$SAW = @('VB Standard', 'WB Standard + Probe Truck', 'VB 1040/1250')
$TESTRX = '^(docs/|\.github/|vacam/Tests/|twincat/test/|twincat/UnitTest|twincat/BDD|twincat/TestDriver|twincat/src/UnitTest)'
$RULES = @(
  @('fabricator|/Fab[A-Z]|FabXml|V912|V35X|V353|LARS|V807|V808|V80x|V623|Transport_V623|Laser|Plasma|Robot|Manipulator|ProfileCutter|Punch|Shear|ShotBlaster|PaintDry|CuttingUnit|V310|V325|V304|V303|V210|NozzleHandler|GasController|ChainLifter|Trolley|MoveableScanner|AutomaticPlateMeasurer|Chiller|LoadingCrane|InterpolationManager|KinematicTransformation|Machine\.Robotics|Machine\.Plates|WeldAssemblies|PathValidation|ImprintUnit|MovableConveyor', @(), 'Out of scope'),
  @($TESTRX, @(), 'Test/Docs/Build'),
  @('TranslationResources|\.resx$|phrase', $ALL, 'Translations / UI text'),
  @('ProbeTruck|V100StandAlone', @('WB Standard + Probe Truck'), 'Probe truck / standalone saw'),
  @('SawFixedRotatableTable|VB_?Standard', @('VB Standard', 'WB Standard + Probe Truck'), 'Saw (fixed rotatable table)'),
  @('Saw/OldStyle|E_SawType|VBS?1x50|VB1[0-9]50', @('VB 1040/1250'), 'Saw (VB1050/1250 old style)'),
  @('Saw|SawBand|ShortPieceRemover', $SAW, 'Saw shared'),
  @('V630', @('V630'), 'Drill V630'),
  @('V631', @('V631'), 'Drill V631'),
  @('V633|Suhner', @('V633'), 'Drill V633'),
  @('Main Objects/Drill_V2|ToolClamp', $(if ($Mk2) { @('V630', 'V631', 'V633') } else { @('V631', 'V633') }), 'Drill V2 (V631/V633)'),
  @('Main Objects/Drill/|DrillZone|DrillChanger|Drill', $DRILL, 'Drill shared'),
  @('twincat/src/.*(Safety|DoorControl|SystemControl|Collision)|vacam/.*Collision', $ALL, 'Safety / collision'),
  @('twincat/src/-MAIN/ApplicationConfiguration|MachineHardCoded|_Global Variables|Migrat|Upgrade|VacamInstaller|Voortman\.Backups|Voortman\.Settings|VersionCheck|MachineConfiguration', $ALL, 'Configuration / upgrade'),
  @('Transport|Conveyor|RollerConveyor|MaterialClamp|Clamp|MeasureUnit|MeasureRoll|DisplacementSensor|Carriage', $ALL, 'Material transport / measuring'),
  @('CycleList|Cyclelist|Command|Interpreter|ProcessController|Automatic', $ALL, 'Cycle list / process control'),
  @('^twincat/src/|^twincat/MachineControl', $ALL, 'PLC core'),
  @('^vacam/', $ALL, 'VACAM application')
)
$OUTPREFIX = @('FAB', 'MCPL', 'V35X', 'V353', 'SYS', 'DEVOPS', 'TST')
$MSPEC = @('Probe truck / standalone saw', 'Saw (fixed rotatable table)', 'Saw (VB1050/1250 old style)', 'Saw shared', 'Drill V630', 'Drill V631', 'Drill V633', 'Drill V2 (V631/V633)', 'Drill shared')
$HIGH = @('Safety / collision', 'Configuration / upgrade', 'Cycle list / process control')
$KEYRX = '\b(BT1|BT2|SWMS|TST|FAB|V35X|MCPL|SYS|DEVOPS)-\d+\b'
function Classify([string]$p) { foreach ($r in $RULES) { if ($p -match $r[0]) { return , @($r[1], $r[2]) } }; return , @(@(), 'Other') }

$churn = @{}
foreach ($l in [IO.File]::ReadLines($Numstat)) { $pp = $l.Split("`t"); if ($pp.Count -eq 3) { $a = 0; $d = 0; [void][int]::TryParse($pp[0], [ref]$a); [void][int]::TryParse($pp[1], [ref]$d); $churn[$pp[2]] = $a + $d } }
$list = [System.Collections.Generic.List[object]]::new(); $cur = $null
foreach ($l in [IO.File]::ReadLines($Commits)) {
  if ($l.StartsWith('@@@')) { $x = $l.Substring(3).Split('|', 5); $cur = [ordered]@{ hash = $x[0]; short = $x[1]; date = $x[2]; author = $x[3]; subject = $x[4]; files = [System.Collections.Generic.List[string]]::new() }; $list.Add($cur) }
  elseif ($l.Trim() -and $cur) { $cur.files.Add($l.Trim()) }
}
$areas = @{}; $relevant = [System.Collections.Generic.List[object]]::new()
foreach ($c in $list) {
  $keys = @([regex]::Matches($c.subject, $KEYRX, 'IgnoreCase') | ForEach-Object { $_.Value.ToUpper() } | Sort-Object -Unique)
  $other = $keys.Count -gt 0 -and -not ($keys | Where-Object { $OUTPREFIX -notcontains $_.Split('-')[0] })
  $cm = @{}; $ca = @{}
  foreach ($f in $c.files) {
    $r = Classify $f; $ms = $r[0]; $area = $r[1]
    if (-not $ms -or $ms.Count -eq 0) { continue }
    if ($other -and $MSPEC -notcontains $area) { continue }
    if ($Machine -and $ms -notcontains $Machine) { continue }
    foreach ($m in $ms) { $cm[$m] = 1 }; $ca[$area] = 1
    if (-not $areas[$area]) { $areas[$area] = @{ commits = @{}; files = @{}; machines = @{}; tickets = @{}; churn = 0 } }
    $A = $areas[$area]; $A.commits[$c.short] = 1; foreach ($m in $ms) { $A.machines[$m] = 1 }; foreach ($k in $keys) { $A.tickets[$k] = 1 }
    if (-not $A.files[$f]) { $A.files[$f] = $churn[$f]; $A.churn += [int]$churn[$f] }
  }
  if ($cm.Count) { $relevant.Add([ordered]@{ short = $c.short; date = $c.date.Substring(0, 10); author = $c.author; subject = $c.subject; tickets = $keys; areas = @($ca.Keys | Sort-Object); files = $c.files.Count }) }
}
$res = foreach ($k in $areas.Keys) {
  $A = $areas[$k]; $n = $A.commits.Count
  $impact = 2; if ($HIGH -contains $k) { $impact = 3 }; if ($A.machines.Count -eq 1) { $impact -= 1 }
  $like = 1; if ($n -ge 10 -or $A.churn -ge 2000) { $like = 3 } elseif ($n -ge 3 -or $A.churn -ge 300) { $like = 2 }
  $score = $impact * $like; $risk = 'Low'; if ($score -ge 6) { $risk = 'High' } elseif ($score -ge 3) { $risk = 'Medium' }
  [ordered]@{ area = $k; risk = $risk; score = $score; commits = $n; files = $A.files.Count; churn = $A.churn; machines = @($A.machines.Keys | Sort-Object); tickets = @($A.tickets.Keys | Sort-Object)
    top_files = @($A.files.GetEnumerator() | Sort-Object { - [int]$_.Value } | Select-Object -First 12 | ForEach-Object { "$($_.Key) ($($_.Value))" }) }
}
$result = [ordered]@{ total_commits = $list.Count; relevant_commits = $relevant.Count; machine = $Machine; areas = @($res | Sort-Object { - $_.score }, { - $_.commits }); commits = $relevant }
$result | ConvertTo-Json -Depth 6 | Set-Content $Out -Encoding utf8
"total $($list.Count), relevant $($relevant.Count)"
foreach ($a in $result.areas) { '{0,-32} {1,-6} commits {2,4} files {3,4} churn {4,7} tickets {5}' -f $a.area, $a.risk, $a.commits, $a.files, $a.churn, $a.tickets.Count }

