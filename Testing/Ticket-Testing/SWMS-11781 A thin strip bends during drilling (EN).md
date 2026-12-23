---
type: ticket-testplan
jira: SWMS-11781
title: "A thin strip bends during drilling"
machine: [V623]
fixed_version: 4.35 (develop)
tester: Herbert Nijkamp
created: 2026-12-23
status: tested
language: en
tags: [testplan, swms]
---

# SWMS-11781 A thin strip bends during drilling

## 1. Ticket analysis

**Problem** (Jira description, Michiel Veldman)
- When large holes are drilled at the front of a thin strip (5-6 mm), the strip bends under the drilling forces.
- The support bearing of the outfeed clamp sticks out 13 mm past the horizontal roller. During prepositioning the clamp is at material width + 13 mm. With the tolerance of the HC axis (±4 mm) the outfeed clamp then often gives no support.
- Cause: one service property `MaterialClampingSystem.OpenDistanceHorizontalClamp` (13 mm) for both the infeed and the outfeed clamp (Sergei's analysis, attachment `SWMS-11781_claude-analysis.md`).
- Request 1: split the property. Infeed stays 13 mm, outfeed 8 mm.
- Request 2: during prepositioning, send the outfeed datum line clamp to the datum line instead of to rest.

**Solution**

| Repo                            | PR                 | Merged     | Change                                                                                                                                                                                                                                                    |
| ------------------------------- | ------------------ | ---------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Voortman.TcLib.MaterialHandling | #102 (0.275.0)     | 2026-12-21 | `FB_MaterialClampingSystem`: `fOpenDistanceHorizontalClamp` replaced by `fOpenDistanceHorizontalClampInfeed` and `...Outfeed`; `Update` gives each clamp its own value                                                                                    |
| vacam-twincat                   | #24257 (`3332083`) | 2026-12-22 | Properties `OpenDistanceHorizontalClampInfeed` (default 13) and `...Outfeed` (default 8) in `MaterialClampingSystemContainer.cs`; branch script; V623 front drill unit Z limit uses the outfeed value (`V623FrontUnit.cs`); library pin 0.271.0 → 0.275.0 |

- Branch script (`MC_BranchScript.sql`, block SWMS-11781): the saved old value goes to the **infeed**, the outfeed gets the default **8 mm**, the old row is removed.
- Request 2: not changed. Floris found no evidence that it happens, discussed with Michiel (Jira comment 2026-12-23).

**Version(s)**
- Develop only (4.35). No fix on a maintenance line (Jira comment Floris: "available from 4.35").
- Latest develop setup at the time of the test: `4.35.0-develop.2612231102` (after the merge of 2026-12-22 11:19 UTC).

**Affected machines**
- V623 only. The MaterialClampingSystem exists only in `V623MachineDefinitionFactory` / `V623MaterialClampingSystem.cs`.
- The property `MeasureUnit.OpenDistanceHorizontalClamp` of other machines (`MeasureRollers.cs`, `CollisionWithHorizontalClamps.cs`) is a different property and was not changed.

**Note: gripper clearance at the outfeed clamp**
- The ticket says: the outfeed must not use the 8 mm as clearance for the gripper.
- Sergei's analysis advised splitting by purpose (material / gripper). The PR splits by location only (infeed / outfeed).
- In the library the outfeed clamp also uses its own value for the gripper:
  - `FB_MeasureRollUnit.PrepareClampsForMovingOperation` (line 1321): gripper in the clamp → `fTargetPositionOpenForClaimedArea + fOpenDistanceHorizontalClamp`.
  - Called on the outfeed in `FB_MCS_PrepareClampsForOperation` (lines 134-141), for an operation with X movement.
  - The library PR says so itself: "on the outfeed it now uses the outfeed value".
- Effect: the clearance between gripper and outfeed clamp goes from 13 to 8 mm. With ±4 mm axis tolerance about 4 mm is left (assumption, based on the tolerances in the ticket).
- In `DetermineClampAction` the outfeed clamp does open completely when the gripper moves into the clamp (lines 567-568 and 584-585). There the ticket's assumption is correct.

## 2. Risk analysis

| # | Risk | Machine(s) | Functionality | I | L | Score | How to test |
|---|---|---|---|---|---|---|---|
| R1 | Gripper clearance at the outfeed clamp smaller (13 → 8 mm) for an operation with X movement | V623 | `PrepareClampsForMovingOperation` outfeed | 3 | 2 | 6 | Strip with a slot at the end; read the outfeed HC target: gripper width + 8 (develop) vs + 13 (4.34) |
| R2 | Branch script: old value not or wrongly carried over | V623 | MC database upgrade | 2 | 2 | 4 | `PropertyValues` after upgrade: infeed = old value, outfeed 8, old row gone |
| R3 | Wrong value sent to the PLC (symbol renamed); clamp at width + 0 | V623 | VACAM → PLC | 3 | 1 | 3 | Read the PLC after start: `fOpenDistanceHorizontalClampInfeed` 13, `...Outfeed` 8 |
| R4 | Outfeed 8 mm while the customer deliberately had a larger value | V623 | Setting after update | 2 | 2 | 4 | Explain in release notes; see open question 2 |
| R5 | Front drill unit Z limit smaller with open outfeed clamp | V623 | Drilling at the front with the front unit | 3 | 1 | 3 | Hole at the front with the front unit: list is created, no collision message |
| R6 | Outfeed value must be larger than the axis start distance; no check in VACAM or PLC | V623 | Configuration | 2 | 1 | 2 | Backup: start distance HcOutfeed = 4 mm (Sergei's analysis); record only |
| R7 | MaterialHandling 0.272-0.274 also brings changes from other tickets | V623 | Clamping in general | 2 | 1 | 2 | Covered by the production run; not tested separately |

I = impact, L = likelihood. Not testable in simulation: the bending of the strip and the real axis tolerance. VASIM moves the axis exactly to the target.

## 3. Test plan

### 3.1 VACAM versions

| Version | Setup | Purpose |
|---|---|---|
| 4.34.0-RC.2612180937 (without fix) | local `C:\Temp\Vacam\4.34.0-RC.2612180937` | Baseline: both clamps 13 mm |
| 4.35.0-develop.2612231102 (with fix) | `\\vasoftware\setups\VACAM\Vacam-develop\VACAMSetup-4.35.0-develop.2612231102.msi` + `-usermode.zip`, local `C:\Temp\Vacam\setups\4.35.0-develop.2612231102` | Fix (2612231055 had already been replaced on the share) |

### 3.2 VASIM/TwinCAT needed: Yes
- The change is in the PLC (library) and in the property VACAM writes to the PLC.
- TwinCAT user mode runtime with VASIM.

### 3.3 Configurations

| Machine | Backup | Note |
|---|---|---|
| V623, 20240084 (EeStairs) | `20240084_V623_260416_095205.zip` from Jira | VACAM 4.28.37; `OpenDistanceHorizontalClamp` = 13; strip 49.25 mm wide in the PLC dump |

Assumption: as with SWMS-12009, the TwinCAT configuration may ask for a C++ Collision Model version that is not in the setup. Then set the setup's version in the local copy.

### 3.4 Functionality

| # | Function | Risk |
|---|---|---|
| T1 | Upgrade 4.28 → 4.35: properties in the MC database and in the Machine screen | R2 |
| T2 | Values in the PLC after start | R3 |
| T3 | Prepositioning for holes at the front of a thin strip: outfeed at width + 8, infeed at width + 13 | Ticket |
| T4 | Operation with X movement (slot) at the end of the strip: gripper clearance at the outfeed clamp | R1 |
| T5 | Change the outfeed value (e.g. 10 mm) in the Machine screen: reaches the PLC and the target position | Ticket |
| T6 | Baseline 4.34: T3 and T4 with the same strip, both clamps + 13 | Comparison |

### 3.5 Expected result

| # | Expected |
|---|---|
| T1 | `PropertyValues` ClassID 1011: `OpenDistanceHorizontalClampInfeed` = 13, no row or default 8 for `...Outfeed`, no `OpenDistanceHorizontalClamp`. Machine screen, Material clamping system: two fields, 13 and 8 mm |
| T2 | PLC: `fOpenDistanceHorizontalClampInfeed` 13, `fOpenDistanceHorizontalClampOutfeed` 8; per clamp `fOpenDistanceHorizontalClamp` infeed 13, outfeed 8 |
| T3 | Outfeed `fTargetPositionHorizontalClamp` = material width + 8; infeed = width + 13; production without clamp errors |
| T4 | With the gripper in the outfeed clamp: outfeed target = `fTargetPositionOpenForClaimedArea` + 8 (4.34: + 13). No collision or error in simulation. Result goes to the developer as a finding, because the ticket asks for 13 mm here |
| T5 | PLC and target position follow the new value without a restart |
| T6 | Both clamps width + 13 and gripper width + 13 |

## 4. Step plan

> [!info] Versions and backups
> One backup. Steps B (baseline 4.34) and C (develop) are the same, except T1 and T5, which run on develop only. Baseline first, so the backup databases are then upgraded by develop. The restore for develop is a fresh restore of the same backup.

### A. Preparation

| # | Step | Expected result | Result |
|---|---|---|---|
| A1 | Copy the develop MSI and `-usermode.zip` from the share to `C:\Temp\Vacam\setups\` | Files local | ✅ Build 2612231055 had already been replaced on the share; used: **4.35.0-develop.2612231102** (after the merge of 2026-12-22) |
| A2 | Backup local (already downloaded); read the backup's MC database: `OpenDistanceHorizontalClamp`, start distance HcOutfeed | 13 mm; 4 mm | ✅ ClassID 1011 = 13.0 mm. Start distance not read, 4 mm according to Sergei's analysis |
| A3 | Create a strip product: FL 50x5 (or the strip from the backup's buffer), length ±1500 mm, large hole (Ø22) at X=40, another hole at X=150, slot (cut-out with X length) 100 mm before the end | Buffer item ready, VASIM bar at Y=0 | ⚠️ Used the strip from the backup: buffer item 18964, **B50*5**, 6072 mm, 61 pieces of ±52 mm, each with one hole (Y=25) and one saw cut. This is the customer's real production. No slot created, see B4/C5 |

### B. Baseline 4.34 (without fix)

| # | Step | Expected result | Result |
|---|---|---|---|
| B1 | `bring-up.ps1` with the backup and setup 4.34.0-RC.2612180937, VASIM | VACAM 4.34 on the V623, TwinCAT Run | ✅ After one adjustment: TwinCAT first stayed in Config. The backup asks for C++ Collision Model 4.3.0.0, which exists in kernel builds only. Set to 4.7.0.0 in the local copy (original kept as `CurrentConfig.tszip.orig`), as with SWMS-12009. TcCOMUpdater message closed by hand (Herbert) |
| B2 | Read the PLC: open distance per clamp | Infeed 13, outfeed 13 | ✅ `MaterialClampingSystem.fOpenDistanceHorizontalClamp` 13; `MeasureRollUnit[0]` (infeed) 13, `MeasureRollUnit[1]` (outfeed) 13 |
| B3 | Reset, reference run, produce the strip; log the infeed and outfeed HC targets during prepositioning (holes at the front) | Both width + 13 | ✅ Width 50; target infeed **63**, outfeed **63**. 60 holes produced, prepositioning (`eStateHorizontalClamp` 11) to the same target each time, no clamp errors |
| B4 | Keep logging until the slot at the end | Outfeed gripper width + 13 | ⏭️ Not possible: the list has no operation with X movement and no "prepare clamps" command; `MaterialClampingSystem.eState` 103-106 never occurred. Gripper width (`fTargetPositionOpenForClaimedArea`) = 95.2 |
| B5 | Shut down (`shut-down.ps1`) | VACAM, VASIM closed, TwinCAT Config | ✅ After Stop in VASIM; VACAM needed more time than the script waited, OK the second time |

### C. Develop 4.35 (with fix)

| # | Step | Expected result | Result |
|---|---|---|---|
| C1 | Fresh restore of the backup with setup 4.35.0-develop.2612231102, VASIM | VACAM upgrades 4.28 → 4.35; TwinCAT Run | ✅ `-Rebuild`; MC database 990 → 997; TwinCAT Run; VACAM PID 13248 |
| C2 | T1: read `PropertyValues` ClassID 1011; look at the Machine screen, Material clamping system | Infeed 13, outfeed 8, old property gone | ✅ `OpenDistanceHorizontalClampInfeed` = 13.0; no row for the outfeed (default); `OpenDistanceHorizontalClamp` gone. On shutdown VACAM saves the outfeed as 8.0. Machine screen not checked (database and PLC were) |
| C3 | T2: read the PLC | `...Infeed` 13, `...Outfeed` 8 | ✅ Infeed 13, outfeed 8; `MeasureRollUnit[0]` 13, `MeasureRollUnit[1]` **8**; the old symbol no longer exists (ADS 1808) |
| C4 | T3: Reset, reference run, same strip; log the targets at the holes at the front | Outfeed width + 8, infeed width + 13 | ✅ Target infeed **63**, outfeed **58** (50 + 8). 48 holes produced, prepositioning to this target each time, no clamp errors or messages |
| C5 | T4: keep logging until the slot at the end | Outfeed gripper width + 8; no error | ⏭️ Not possible, same reason as B4. R1 stays open, see finding 1 |
| C6 | T5: outfeed to 10 mm in the Machine screen, save; read the PLC; prepositioning again | PLC 10; target width + 10 | ✅ with a deviation: value set in the MC database (VACAM closed) and VACAM restarted, not through the Machine screen. PLC outfeed **10**, infeed 13; target outfeed **60**, infeed 63. "Without a restart" not tested |
| C7 | Outfeed back to 8 mm; shut down | Everything closed, TwinCAT Config | ✅ Value back to 8.0; VACAM, VASIM closed, TwinCAT Config |

## 6. Results

### 6.1 Overview

| Test                             | 4.34 RC (without fix) | Develop 4.35 (with fix)                             | Verdict           |
| -------------------------------- | --------------------- | --------------------------------------------------- | ----------------- |
| T1 MC database upgrade           | n/a                   | Infeed 13 (old value), outfeed 8, old property gone | ✅                 |
| T2 PLC values                    | Infeed 13, outfeed 13 | Infeed 13, outfeed 8                                | ✅                 |
| T3 prepositioning, 50 mm strip   | Infeed 63, outfeed 63 | Infeed 63, outfeed **58**                           | ✅                 |
| T4 gripper in outfeed clamp (R1) | Not reached           | Not reached                                         | ⏭️                |
| T5 outfeed 10 mm                 | n/a                   | PLC 10, target 60                                   | ✅ (after restart) |

### 6.2 Findings

1. **R1 not shown in a test, but present in the code.** The gripper clearance at the outfeed is only affected by an operation with X movement (`PrepareClampsForMovingOperation`, state 103/104). The customer's production (holes and saw cuts) has none. The V623 can mill (`ToolPathMillingDrillUnitV2CommandCreator`) and has a bottom marking unit. For such operations the clearance becomes gripper width + 8 instead of + 13. This comes from code analysis, not from a test. Question 1 stays open for Floris.
2. **The ticket's request works.** With the fix, the outfeed clamp is at 58 instead of 63 for a 50 mm strip; the infeed stays at 63. Whether the bearing now really supports the strip depends on the axis tolerance on the machine (question 3).
3. **The upgrade keeps the customer's value for the infeed**, the outfeed gets 8 (branch script). A customer with a different old value also gets 8 on the outfeed (question 2).
4. **Observation, not part of this ticket:** after the upgrade to develop, the row `OpenDistanceHorizontalClamp` of ClassID 12 (MeasureUnit, 10 mm) has also disappeared from the MC database. The branch script only touches ClassID 1011. In the PLC `MeasureUnit.fOpenDistanceHorizontalClamp` is 0 and the V623 does not use it (Sergei's analysis), so no effect on this machine. Which script or VACAM action removes it was not investigated.
5. **Simulation:** the backup asks for C++ Collision Model 4.3.0.0 without a user mode build; set to 4.7.0.0 locally. The TcCOMUpdater message appeared at every bring-up and had to be closed by hand.

### 6.3 Conclusion

Request 1 works on develop 4.35.0-develop.2612231102: infeed and outfeed each have their own open distance, the upgrade keeps the old value for the infeed, the outfeed defaults to 8 mm and the clamp prepositions to it (58 instead of 63 for a 50 mm strip). A different value reaches the PLC and the target position. Open: R1, the smaller gripper clearance at the outfeed for operations with X movement. It was not tested because the customer's production has no such operations; the developer must confirm or fix this before the ticket can be closed.

## 7. Open questions

1. **Gripper clearance (R1):** the ticket asks that the outfeed does not use the 8 mm as gripper clearance. The PR does use it for operations with X movement. Was this discussed with Michiel, or is a separate gripper margin needed (advice from Sergei's analysis)? Question for Floris.
2. **Customers with a different value (R4):** the branch script always sets the outfeed to 8 mm, even if the customer had deliberately set the old value higher. Is that intended?
3. **Axis tolerance:** Sergei's analysis saw the outfeed axis 8.25 mm off target (70.5 vs 62.25). Has this been measured on the machine? It cannot be tested in simulation.
4. **Operation with X movement on the V623:** answer from the test: the customer's production (holes, saw cuts) has none. The V623 can mill (`ToolPathMillingDrillUnitV2CommandCreator`) and has a bottom marking unit; which of these calls `PrepareClampsForMovingOperation` was not tested.

## 8. Question for Floris

@Floris, request 1 tested on develop 4.35.0-develop.2612231102 with the customer's backup (20240084). The infeed stays at width + 13 and the outfeed now prepositions at width + 8 (58 instead of 63 for a 50 mm strip). The upgrade and a changed value also work.

One point is still open. The ticket says the outfeed clamp must not use the 8 mm as clearance for the gripper. In MaterialHandling 0.275.0, `FB_MeasureRollUnit.PrepareClampsForMovingOperation` positions the outfeed clamp at `fTargetPositionOpenForClaimedArea + fOpenDistanceHorizontalClamp` when the gripper reaches into the clamp. `FB_MCS_PrepareClampsForOperation` (states 103/104) calls it on both clamps for an operation with X movement. So for those operations the gripper clearance at the outfeed drops from 13 to 8 mm, and with the ±4 mm axis tolerance from the ticket about 4 mm is left. Library PR #102 mentions this as well. I could not test it: the customer's production only has holes and saw cuts, so states 103-106 never occurred.

1. Is the smaller gripper clearance for operations with X movement (milling, bottom marking) intended and agreed with Michiel, or should there be a separate gripper margin that stays at 13 mm, as Sergei's analysis suggested?
2. The branch script always sets the outfeed to 8 mm, also for a customer who deliberately set the old value higher than 13. Is that intended?
