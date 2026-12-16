---
rc: "4.34"
machine: V630 (V630-MK2)
rc_setup: VACAMSetup-4.34.0-RC.2612091231.msi
rc_commit: b78dba9fbfc
rc_commit_date: 2026-12-09
baseline: 4.33.31 (6911fee9a92)
backup: C:\Backups\V630\20250018_V630-MK2_260610_095852.zip
run: 1 (first run, procedure rc-machine-test)
status: analysis done, waiting for approval
tags: [rc-testing, rc-4-34, v630]
---

# RC 4.34 V630 RC test

Related: [[V630 OP-View inventory]], [[RC-4.33 Analysis]]

## Inputs

| Item | Value |
|---|---|
| RC | 4.34.0-RC.2612091231 (newest build on 2026-12-09), branch `origin/RC-4.34.0` at `b78dba9fbfc` |
| Previous RC | 4.33.31 (`\\vasoftware\setups\VACAM\Vacam-main\VACAMSetup-4.33.31.msi`), tag `4.33.31` |
| Backup | Edibo NV, 20250018 V630-MK2, made with VACAM 4.31.0 |
| User level | Config engineer |
| Environment | Laptop, no TwinCAT, no VASIM |

The V630-MK2 uses the Drill_V2 objects (DrillUnitV2, ToolClampUnit). The `rc-risk-testplan` mapping puts Drill_V2 under V631/V633 only. For this backup Drill_V2 counts for the V630 (`rc_classify.ps1 -Mk2`).

## Difference analysis

### Git

- 2,842 commits between `4.33.31` and `origin/RC-4.34.0`; 1,323 touch code that can affect the V630-MK2 (classifier `_tools\rc_classify.ps1`, data in `_data\RC-4.34\`).
- Like in 4.33, the automatic score puts every shared area on High. Triage below is by hand.

| Area | Commits | What can change on the V630-MK2 |
|---|---|---|
| Drill V2 moved to libraries | 50 (Drill V2) + 152 (Drill shared) | Drill unit, tool clamp, tool storage and debur code moved to Voortman.TcLib libraries (BT2-3924 ToolStorage, BT2-3927 ToolClamp, BT2-3935 Drill_V2 coupling, BT2-3936 DeburUnit, MCPL-3369). Every drill unit hand function runs through new code |
| Tool handling fixes | few | SWMS-11376, SWMS-12073, SWMS-11501, SWMS-11983, SWMS-11880, SWMS-11366 (see one-off tests) |
| Operator panel buttons | 3 | MCPL-3312, MCPL-3313: panel buttons on the TransportManager routed through FB_Machine (new FB_OperatorPanelButtonsAdapter) |
| Measuring unit | 1 | SWMS-11485: outfeed position is a configurable parameter of the measure unit |
| Configuration / upgrade, cycle list, safety, PLC core, VACAM application | many | Shared code, covered by the existing human RC set and the smoke test |

Code in the RC without a finished ticket: BT1-2020 (Ready to Merge), BT1-2401 (In Progress, saw), SWMS-12022 (Wait for input, extra logging).

### OP-View (4.33.31 vs 4.34.0-RC.2612091231)

Same backup, Config engineer, 48 objects read on both versions (`_data\RC-4.34\opv-*.txt`).

| Object | 4.33.31 | 4.34 | Ticket |
|---|---|---|---|
| Drilling unit 1, 2, 3 > Drill unit service options | [Store tool change position S-Axis] enabled | disabled | SWMS-11376 |

No other object, group, button or input changed.

### Upgrade

Both versions restored and upgraded the 4.31 databases without errors.

## Classification

| Change | Class | Test |
|---|---|---|
| Drill_V2 library move | A | Reusable drill unit tests (all hand functions per DU), needs TwinCAT + VASIM |
| SWMS-11376 Store tool change position S disabled when not allowed | B (OP-View change) | Reusable test RT-01 expects the new state. One-off test D-01 checks enabled vs disabled |
| SWMS-12073 Skip empty tool positions when disabling a drill changer | D | D-02 |
| SWMS-11501 Tool length measuring uses the actual position | D | D-03 |
| SWMS-11983 Drill and hole size compared strictly | D | D-04 |
| SWMS-11880 Wrong drill used for tapping | D | D-05 |
| SWMS-11366 U-drill as new drill tool type, KSEM(+) removed | D (candidate C) | D-06 |
| SWMS-11485 Outfeed position configurable | D | D-07 |
| MCPL-3312/3313 Operator panel buttons via FB_Machine | D | D-08 |

## Proposed reusable tests (set `RC Automated - V630`)

Test type: Automated + Release Candidate. Machine: V630. Precondition for all: VACAM with TwinCAT and VASIM, reference backup, Config engineer, machine referenced, no product in the machine. Expected result of every action step: the function runs, no error or alarm, and the state shown afterwards matches the action.

| ID | Name | Scope |
|---|---|---|
| RT-00 | V630 - OP-View inventory | All 48 objects: groups, buttons, inputs and enabled state match [[V630 OP-View inventory]]. Runs without TwinCAT. Detects B and C changes |
| RT-01 | V630 - Manual functions drilling unit (DU1/DU2/DU3) | One test, parameter DrillUnit, 3 instances. See draft below |
| RT-02 | V630 - Manual functions measuring rollers unit | Clamps, X axis, measure rolls, Measuring functions |
| RT-03 | V630 - Manual functions backside drilling zone | Hydraulic generator on/off, lubrication per channel, fill reservoir |
| RT-04 | V630 - Manual functions infeed | Conveyors jog, transverse dragdogs, carry up material, feed in before machine |
| RT-05 | V630 - Manual functions outfeed | Conveyor jog, transverse dragdogs, carry off material/buffer item, reset carry off |

### Draft RT-01 V630 - Manual functions drilling unit

Parameter `DU` = 1, 2 or 3. Steps marked (DU1) only for DU1.

| # | Step | Expected result |
|---|---|---|
| 1 | Machine > Drilling zone > Drilling unit DU. Press Go to rest | Unit goes to rest, no error |
| 2 | Manual control: Y-axis + then - | Y moves both ways, actual position changes |
| 3 | Manual control: Z-axis + then - | Z moves both ways |
| 4 | Manual control: S-axis + then - | S turns both ways |
| 5 | Manual control: Xd axis + then - | Xd moves both ways |
| 6 | Tool functions: Spindle orientation | Spindle orients, no error |
| 7 | Tool functions: Store | Tool is stored, Current tool info shows no tool |
| 8 | Tool functions: Get tool (tool from the changer) | Tool is loaded, Current tool info shows the tool |
| 9 | Tool functions: Measure drill length | Length is measured and shown in Current tool info |
| 10 | Tool functions: Go to lubrication position | Unit moves to the lubrication position |
| 11 | Drill unit service options: Cyclic change with 2 cycles | 2 tool changes run, no error |
| 12 | Drill unit service options: Store tool change position S-Axis | Disabled when storing is not allowed, enabled when allowed (SWMS-11376) |
| 13 | Material measurement info: Measure profile height (DU1) | Height measured, no error |
| 14 | Axis YDU: Stop, Go to rest, Manual run -/+, Go to position (target), Interval run, Take over position, Continuous run | Each runs without error |
| 15 | Axis ZDU: same as step 14 | Each runs without error |
| 16 | Axis SDU: Stop, Go to rest, Manual run -/+, Go to angle position, Take over position, Continuous run | Each runs without error |
| 17 | Tool changer DU: Go to rest, Send changer out for tool change | Changer goes out and back, no error |
| 18 | Tool clamp unit DU: Open, Close | Clamp opens and closes, state shown |
| 19 | Measuring cylinder: In, Out (DU1) | Cylinder moves in and out |
| 20 | Close the drill unit view | No error or alarm in the message bar |

## Proposed one-off tests (set `RC 4.34 differences - V630`)

| ID | Ticket | Test |
|---|---|---|
| D-01 | SWMS-11376 | Store tool change position S-Axis: disabled when not allowed, enabled and working when allowed (on all 3 DUs) |
| D-02 | SWMS-12073 | Drill changer with empty tool positions: disable the changer, no error, empty positions skipped |
| D-03 | SWMS-11501 | Measure drill length in manual and automatic: length matches the tool |
| D-04 | SWMS-11983 | Product with a hole that matches no drill exactly: VACAM reports it, does not halt |
| D-05 | SWMS-11880 | Product with tapped holes: the correct tap/drill is chosen in the cycle list |
| D-06 | SWMS-11366 | Drill settings: U-drill available as tool type, KSEM(+) gone, existing tools still valid after upgrade |
| D-07 | SWMS-11485 | Measure unit property outfeed position: present with a sane default after the upgrade, change is used at outfeed |
| D-08 | MCPL-3312/3313 | Operator panel buttons (TransportManager buttons, PanelCardUSB) still trigger their functions |

## Notification

```
Herbruikbare tests
- Nieuw: 6  (RT-00 OP-View inventory, RT-01 drilling unit DU1/2/3, RT-02 measuring rollers, RT-03 backside, RT-04 infeed, RT-05 outfeed)
- Aanpassen: 0  (no reusable tests yet; the OP-View change of SWMS-11376 is built into RT-01 step 12)
- Ongewijzigd: 0
Eenmalige verschiltests: 8
```

## PractiTest

Created 2026-12-09 after approval: tests 3669844 to 3669857, set 1035589 `RC Automated - V630` (8 instances, RT-01 three times) and set 1035590 `RC 4.34 differences - V630` (8 instances).

Updated 2026-12-16 after approval: RT-01 (3669845) now has 24 steps with PLC-checkable expected results (definition `_data\RC-4.34\pt-update-RT-01.json`, script `_tools\pt-update-test.ps1`). Removed: Xd axis (not on the V630-MK2), Go to lubrication position, Send changer out for tool change, separate message bar step (now in the description for every step). Take over position (Y, Z) stays as a manual step. Parameter DU on instances 26762690/91/92 must be set in the PractiTest UI: the API cannot set instance parameters.

## Pilot on the VM (2026-12-10)

RT-00 (test 3669844) run by Claude Code inside the Hyper-V VM `vacam-debug-reproduce-machine` (1920x1080, plugin vacam-simulation 0.29.4), same RC build 4.34.0-RC.2612091231 and same backup, no TwinCAT, no VASIM.

**Result: PASS.** 48 of 48 objects, inventory identical to the laptop reference (`compare-opv.ps1`: IDENTICAL). Inventory took 11 min 21 s (about 13 s per object). No PractiTest run written.

Problems found (tooling, not RC):

- `\\vasoftware` not reachable from the VM (laptop off the company network): worked around with the extracted setup as a zip, marker time = MSI time.
- Plugin 0.29.4 fails to load without Visual Studio (`dte.ps1` calls `vswhere.exe`); the VM agent used a patched copy in its job folder.
- The pilot scripts expected the old plugin layout (`vacam-ui.ps1`, `[VacamNative]`); `_ui.ps1` was patched in the VM with a hard-coded job folder path.
- `stop-vacam.ps1` needs `-ProcessId` for a VACAM started from a setup.

Files: `C:\Temp\rc-pilot-V630\from-vm\RESULT.md` and `opv-vm.txt` on the laptop.

## Functional test RT-01 automated (2026-12-11)

Laptop, RC 4.34.0-RC.2612091231, reference backup, TwinCAT user mode + VASIM rc, Config engineer, machine referenced, no material. Script `C:\Temp\rc-pilot-V630\scripts\rt01.ps1 -Unit 1|2|3` presses each OP-View hand function and checks the effect in the PLC over ADS. A step also fails on a "ManualCommand callback ... Error" or a new E/S machine message in the VACAM log.

| Unit | PASS | FAIL | NOT RUN | Time |
|---|---|---|---|---|
| DU1 | 26 | 0 | 4 | 4 min 27 s |
| DU2 | 24 | 0 | 3 | 4 min 6 s |
| DU3 | 24 | 0 | 3 | 4 min 10 s |

Checks (PLC, `MachineObjectsArray`): axis positions `NcAxis[i].fActualPosition` (go to rest = `DrillV2[i].fRestpositionY/Z`, go to position = midpoint of `Limits`), spindle orientation `bSAxisAtToolchangePosition`, store/get tool `ActualTool.ToolID`, drill length measuring `eState` busy then `bMeasuredToolLengthValid` and `nReturnCodeMZ` = 1, cyclic change = other ToolID, tool clamp `ToolClamp[i].eActualPosition` (1 open, 2 closed), measuring cylinder `AirCylinder[2].eActualPosition` (1 in, 2 out). Unit mapping: DU1 = DrillV2[1] (Y1/Z1/S1 = NcAxis 3/4/5), DU2 = DrillV2[0] (NcAxis 2/0/1), DU3 = DrillV2[2] (NcAxis 7/6/8).

Not run: Measure profile height (DU1, needs material: without it -7080 "no material detected"), Take over position (changes the axis reference), Send changer out for tool change (in the RT-00 inventory, not shown with a live PLC). RT-01 step "Xd axis" does not exist on this V630-MK2.

Learned: hold buttons (axis + and -) need a real mouse press, UIA Invoke does nothing; a tool function sent while the unit is busy is ignored without a message (wait for `eState` = 1); the Config engineer login expires after 2 hours.

## Not done yet

- No test runs written to PractiTest yet.
- No execution: TwinCAT and VASIM are not running on the laptop, so hand functions were only checked for presence and enabled state (RT-00 level).
