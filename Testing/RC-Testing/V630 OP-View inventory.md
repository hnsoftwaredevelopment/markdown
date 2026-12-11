# V630 OP-View inventory (hand functions)

Basis for the scripted, automated RC tests in PractiTest (Test type: Automated + Release Candidate).

- Date: 2026-12-09
- VACAM: 4.34.0-RC.2612081552, no TwinCAT, no VASIM. Checked again on 4.34.0-RC.2612091231 (identical) and 4.33.31 (only difference: Store tool change position S-Axis enabled on 4.33.31, SWMS-11376). Raw lists: `_data\RC-4.34\opv-*.txt`
- Backup: `C:\Backups\V630\20250018_V630-MK2_260610_095852.zip` (Edibo NV, 20250018 V630-MK2, made with VACAM 4.31.0)
- User level: Config engineer (code = month x year + day + machine number)
- Method: navigate by clicking the machine drawing (Machine > Manual), read the right-hand panel with UI Automation, all groups expanded

Notation: `[Button]`, `[Button(x)]` = disabled, `<input>` = input field, `{Group}` = group box.

## Notes

- This V630-MK2 has **no swarf conveyor**. The machine configuration has no swarf/chip conveyor object. The guide point "Test manual functions Swarf conveyor" does not apply to this backup.
- SawZone and LayoutMarkingZone exist in the configuration but are hidden.
- Config engineer adds to the drill units: Material measurement info (DU1 only) and Drill unit service options. Operator level shows these groups empty.
- Calibration and Diagnostics groups of the NC axes stay empty, also as Config engineer (probably needs TwinCAT).
- "Go to position > Start" is disabled on all axes: reference points not valid.
- Warning "67 object(s) disabled" after the Config login (no TwinCAT).
- Missing pictures in the machine drawing (red texts): caused by the TwinCAT reinstall, a picture folder still has to be copied (Confluence page). Not an RC finding.

## Machine (root)

- General: [Properties] [Go to rest] [Reference run]
- Settings: [Clamp pressure settings]
- Safety: [Visualization] [3D visualization]

## Drilling zone

- General: [Properties] [Go to rest]
- Safety: [Write dimensions to disk]

### Drilling unit 1, 2, 3

| Group | Functions | DU1 | DU2 | DU3 |
|---|---|---|---|---|
| General | [Properties] [Go to rest] | x | x | x |
| Material measurement info | [Measure profile height] | x | | |
| Current tool info | [Tool info] | x | x | x |
| Manual control, axis control | Y, Z, S, Xd axis: [-] [+] | x | x | x |
| Manual control, tool functions | [Store] [Get tool] [Measure drill length] [Spindle orientation] [Go to lubrication position] | x | x | x |
| Drill unit service options | [Cyclic change] `<input>`, [Store tool change position S-Axis(x)] | x | x | x |

Children per drill unit (n = 1, 2, 3):

| Object | Functions | DU1 | DU2 | DU3 |
|---|---|---|---|---|
| Yn, Zn (NC axis) | [Stop] [Go to rest]; Manual run [-] [+]; Go to position `<input>` [Start]; Interval run `<input>` [Start]; Take over position `<input>` [Set]; [Continuous run] | x | x | x |
| Sn (spindle) | as Yn/Zn, with Go to angle position and without Interval run | x | x | x |
| Tool changer n | [Go to rest]; Drill changer support: [Send changer out for tool change] | x | x | x |
| Tool clamp unit n | Positioning: [Open] [Close] | x | x | x |
| Tool change button | Properties only | x | x | x |
| Measuring cylinder | Positioning: [In] [Out] | x | | |
| Blow off drill swarfs unit 1 | Properties / Functions only | x | | |

### Measuring rollers unit

- General: [Properties] [Go to rest]
- Manual control: X-axis [-] [+]; Horizontal clamp [Open] [Close]; Vertical clamp [Open] [Close]
- Manual Functions: [Measuring functions]
- Measuring roll unit 1 and 2: [Go to rest] [Stop]; Horizontal clamp [Open] [Close]; Vertical clamp [Open] [Close]; X-axis [-] [+]; Move measure roll [In] [Out]
- X: [Stop]; Manual run [-] [+]; Continuous run [Start in negative direction] [Start in positive direction]
- Material front detection horizontal / vertical: Properties only

### Backside drilling zone

- Hydraulic generator: Control hydraulic generator [On] [Off]
- Lubrication: Lubricate: channels DU1, DU2, DU3, Layout marking unit, (empty channel name), Test external channels (checkboxes), `<input>`, [Start]; Maintenance: [Fill reservoir]

## Infeed

- General: [Properties] [Go to rest] [Stop]
- Auto transport: Automatic infeed, Automatic transverse (checkboxes)
- Carry up material: [Carry up material]
- Feed in before machine: [Feed in before machine]
- Conveyor infeed, Conveyor infeed 2: [Go to rest]; [Adjust drive]; Jog conveyor [++] [--]
- Transverse transport infeed: [Go to rest] [Stop]; Dragdog to datum line [Up] [Down]; Dragdog from datum line [Up] [Down]

## Outfeed

- General: [Properties] [Go to rest] [Stop]
- Auto transport: Automatic outfeed, Automatic transverse (checkboxes)
- Carry off: [Carry off material] [Carry off buffer Item] [Reset carry of transport]
- Conveyor outfeed: [Go to rest]; [Adjust drive and encoder]; Jog conveyor [++] [--]
- Transverse transport outfeed: [Go to rest] [Stop]; Dragdog to datum line [Up] [Down]; Dragdog from datum line [Up] [Down]

## Machine Safety

- Safety zone monitor: status only (6 boolean states)
- EmergencyStopOverview, M1-IG1, M1-LC1, TS1-LC1/LC2, TS2-LC1/LC2, Reset buffer 1/2: Properties only

## Other root objects

- System error control, Numbering settings, Drill tool properties: Properties only
- Interpolation manager: [Go to rest] [Stop]
