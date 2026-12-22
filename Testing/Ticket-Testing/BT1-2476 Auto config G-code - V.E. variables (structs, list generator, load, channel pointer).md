---
type: ticket-testplan
jira: BT1-2476
title: "Auto config G-code: V.E. variables (structs, list generator, load, channel pointer)"
machine: [V912, V353]
fixed_version: develop (after 2026-12-15)
tester: Martijn
prepared_by: Herbert Nijkamp
created: 2026-12-22
status: draft
language: en
tags: [testplan, bt1]
---

# BT1-2476 Auto config G-code - V.E. variables (structs, list generator, load, channel pointer)

> [!info] Prepared for Martijn
> Analysis and test plan only; nothing has been run yet. Scope: the ticket itself and the real risk areas around it. Sources are named per fact. Guesses are marked "assumption".

## 1. Ticket analysis

**Problem**
- The V.E. variables are shared memory between G-code and PLC.
- Today they are kept by hand in the TwinCAT project of each machine.
- That is error-prone, and the list drifts out of sync with the PLC structs (ticket, PR #23925).

**Solution**
- At startup the PLC builds the V.E. list itself from the `ST_Ve*` structs.
- It writes the list to the CNC folder and loads it into the CNC over ADS.
- It then links a channel pointer, after a layout check: write one value, read it back.
- PR #23925 "BT1-2476 Auto-configure CNC V.E. variables" was merged to develop on 2026-12-15 (merge 30be8a78, 48 files).
- PR #24022 (hybrid list) is included in #23925. It puts the new channel variables (scope `CHANNEL`) and the existing global variables (scope `GLOBAL`) in one list.
- Still open, out of scope: #23133 (POC) and #24146 (LaserSource example).

**New setting**
- VACAM property **"Auto-configure CNC variables"** (`bAutoConfigCncVariables`).
- Location: Machine object, category CNC. User level Config, default **No**.
- After changing it, restart VACAM and the CNC (`MachineContainer.cs`).
- Only shown for V353, V912 and LARS (`AvailableFor`).
- It replaces "Use CNC improvements" (`bCncImprovementsEnabled`, BT1-2481). An old value is **not** carried over.

**Behaviour with the setting on Yes** (`Main.TcPOU`, `FB_VeListGenerator.TcPOU`, `docs/design/cnc.md`)
- The generator runs only with the setting on Yes, on V353, V912 or LARS.
- Main stays in `PlcState_Config` until the generator is finished (`IsFinished := NOT bEnabled OR bConfigured OR bError`). Only then does it go to SetConfig.
- Files: `VeChannelVariables_Generated.lis` and `.vedat` (a copy for the Beckhoff viewer), written to `Machine.sCncInterpolationFolderName`.
- List content:
  - first `ST_VeChannelVariables` (scope `CHANNEL`);
  - then the members of `ST_CncExternalVariables_Ch_0_LaserCutting` (scope `GLOBAL`, struct order).
- Machine differences (`E_VeGlobalLayout`):
  - V912 lays `Pulse : LaserPulseControlData[11]` over the unused memory.
  - V353 and LARS name that memory `Dummy1..N` and keep the single `Pulse*` variables.
- Load timing:
  - The generator waits up to 60 s for the CNC HLI.
  - It retries a failed load for about 30 s (15 attempts, 2 s apart).
  - It then waits for the channel pointer, without a time limit.
- Layout check: the generator writes a test value into the last element of `ST_VeChannelVariables` (`sLayoutProbeVariable`), reads it back from the CNC by name, and restores the old value.
- On failure:
  - system error 104–109 (`GVL_PLC.cSEMSG_VeList*`);
  - an internal emergency stop, SafetyGroup cause 475;
  - the reason in `sErrorReason` and in the TwinCAT log (`V.E. list generator: ...`).
- Recovery: service can set `bRerun` online (rising edge). This generates and loads again without a PLC restart.
- At load, the CNC reports a one-time cycle-time overrun of the SDA/COM tasks. The PR says this is expected and harmless.

| Error | Constant | Meaning |
|---|---|---|
| 104 | `cSEMSG_VeListCncFolderInvalid` | CNC folder empty or invalid |
| 105 | `cSEMSG_VeListTypeInfoReadFailed` | Type information of the structs could not be read |
| 106 | `cSEMSG_VeListLayoutNotSupported` | Unsupported type/array/string, or a struct with more than 70 members |
| 107 | `cSEMSG_VeListFileWriteFailed` | Writing `.lis`/`.vedat` failed |
| 108 | `cSEMSG_VeListLoadFailed` | CNC did not accept the list, or the HLI was not up within 60 s |
| 109 | `cSEMSG_VeListLayoutMismatch` | Layout check: read-back value differs |

**Always active, also with the setting on No**
- V.E. name `NewLinearizationPositionRequest` is shortened to `NewLinearizationPosRequest` (CNC limit of 26 characters).
- The change is in `VEVariables.cs` (VACAM) and in the V912 G-code `WaitForCapacitiveMeasurement.nc`.
- The Motion and Kinematics libraries were updated for the renamed member.

**Versions**
- Only develop, after 2026-12-15.
- **Not in RC-4.34.0.** The RC branch does not have the property (checked with a GitHub compare).
- Usable build: for example nightly develop run 50953561423, commit 08deeeee. It contains merge 30be8a78 and has both the `Installer` artifact and the `TwinCAT-UserMode` artifact.

**Machines affected**
- V912, V353 and LARS.
- The startup order in `Main` changed for all machines. With the generator disabled, it does not wait (see R1).

## 2. Risk analysis

| # | Risk | Machine(s) | Function | I | L | Score | How to test |
|---|---|---|---|---|---|---|---|
| R1 | Startup waits for the generator. If it never reports finished, no machine starts | all | PLC startup, reference run | 3 | 1 | 3 | Code: a disabled generator is finished at once, so the risk is low. Covered by T1. Any develop run on another machine type confirms it |
| R2 | **G-code now uses `NewLinearizationPosRequest`. With the setting on No, the CNC uses the hand-kept list from the machine's TwinCAT project. If that list still has the long name, `WaitForCapacitiveMeasurement.nc` misses the variable** | V912 | Capacitive measurement / calibration | 3 | 2 | 6 | T0 (check the list in the machine's TwinCAT project) and T5 (run a capacitive measurement with No). T5 needs a real machine or testrig; in simulation the V912 program does not reach this G-code (it stops at `ScanProfile.nc`) |
| R3 | Setting on Yes: the generated list is wrong, too large or refused. That gives a system error and emergency stop at every startup | V912, V353 | Startup | 3 | 2 | 6 | T2, T3 |
| R4 | Setting on Yes on a machine whose TwinCAT project already loads a hand-kept V.E. list. Unknown what the CNC does with two lists (assumption: the loaded list replaces it; not confirmed in code or docs) | V912, V353 | Laser cycles using global V.E. variables | 3 | 2 | 6 | T2 on a real machine/testrig with its own TwinCAT project; run a laser cycle after startup. Open question 1 |
| R5 | Library update (renamed member) changes the memory layout of the global V.E. variables | V912, V353, LARS | Laser processes | 2 | 1 | 2 | T2: layout check passes; a laser cycle runs |
| R6 | Machines that had "Use CNC improvements" on are back on No after the update | V912/LARS (development machines only) | V.E. list | 1 | 2 | 2 | Not tested separately; mention in release notes |

No large risk for machine types without the setting. R2 applies to every V912 that updates, also with the setting on No.

## 3. Test plan

### 3.1 VACAM versions to test
- A develop build from after 2026-12-15 (with merge 30be8a78).
- No baseline needed: this is a new function, not a bug fix. T1 (setting on No) is the regression test.
- For TwinCAT User Mode, a develop setup from the share has no usermode zip. Use the CI pair instead: the `Installer` and `TwinCAT-UserMode` artifacts of the same run.

### 3.2 VASIM/TwinCAT needed: Yes
- This is a PLC change, and the CNC (TcCnc) must run.
- Best environment: V912 testrig or a real V912. That covers T5 (R2) and the laser cycle in R4.
- Simulation (TwinCAT UM + VASIM) is enough for T1–T3. Whether the CNC starts in User Mode has not been checked yet. In BT1-2325 it did not.

### 3.3 Configurations to test
- V912: the backup or TwinCAT project of the testrig/machine used.
- V353: a backup from Plates, if available. Without it, test only V912.

### 3.4 Functions to test
| Test | Machine | Setting | What |
|---|---|---|---|
| T0 | V912 | - | Name of the linearization variable in the V.E. list of the machine's TwinCAT project (R2) |
| T1 | V912 | No | Regression: nothing generated, machine starts, reference run OK |
| T2 | V912 | Yes | Happy flow: files, content, load, channel pointer, layout check, reference run, one laser cycle |
| T3 | V912 | Yes | Error path: invalid CNC folder gives error 104 and emergency stop; recovery with `bRerun` |
| T4 | V353 | No and Yes | As T1 and T2, with the V353 layout (`Dummy1..N`, own `Pulse*`) |
| T5 | V912 | No | Capacitive measurement runs and finishes (R2). Real machine or testrig only |

Out of scope: values in the HMI channel tree and G-code access through `#MSG` (TC1/testrig, developer), and the TcUnit tests and CI reference check (the PR reports TcUnit green).

### 3.5 Expected result
| Test | VACAM / files | PLC / TwinCAT log |
|---|---|---|
| T0 | - | Either `NewLinearizationPosRequest` is in the list (OK), or still `NewLinearizationPositionRequest` (R2 confirmed, report to the developer) |
| T1 | No `VeChannelVariables_Generated.*` in the CNC folder | `MAIN.fbVeListGenerator.eState` stays `WaitForConfiguration`; no system error 104–109; PLC goes to SetConfig; reference run OK |
| T2 | `.lis` and `.vedat` in the CNC folder. `struct` blocks first (children before parents), then `CHANNEL` variables, then `GLOBAL` variables. No name longer than 26 characters. Types REAL64/BOOLEAN/UNS32/SGN32/UNS08. Last line `Ende` | `eState` runs through `ReadTypes` ... `LoadList` → `WaitForChannelPointer` → `VerifyLayout` → `Configured`; `bConfigured` TRUE, `bError` FALSE, `pChannelVariables` <> 0. Reference run starts only after this. TwinCAT log has no `V.E. list generator:` error; one SDA/COM overrun is expected. Laser cycle runs |
| T3 | - | System error 104, emergency stop (cause 475); `sErrorReason` and log name the folder. After fixing the folder and `bRerun` TRUE: `Configured` without a PLC restart |
| T4 | As T1/T2; global part has `Dummy1..N` and single `Pulse*` variables | As T1/T2 |
| T5 | Capacitive measurement completes | No CNC error about an unknown V.E. variable; the G-code does not hang in `WaitForCapacitiveMeasurement` |

## 4. Step plan

> [!info] One step plan for V912 and V353. T4 repeats B1–B7 with the V353 configuration. Only a develop build from after 2026-12-15 is usable.

### A. Preparation
| # | Step | Expected result | Result |
|---|---|---|---|
| A1 | Install the develop build (commit 08deeeee or later) | VACAM version shows develop 4.35.x | |
| A2 | Note the CNC folder: VACAM Machine > Properties > CNC, `CncInterpolationFolderName`; if empty, UserPath2 or `%ProgramData%\Beckhoff\TwinCAT\Mc\Cnc\` (4026) | Folder known | |
| A3 | **T0:** open the V.E. list of the machine's TwinCAT project (CNC configuration, V.E. variables) and search for `NewLinearization` | Name written down; long name = R2 confirmed | |
| A4 | Open the PLC online (TwinCAT XAE), watch `MAIN.fbVeListGenerator` (`eState`, `bConfigured`, `bError`, `sErrorReason`) | Watch list ready | |

### B. Tests
| # | Step | Expected result | Result |
|---|---|---|---|
| B1 | **T1:** setting on No (default). Delete `*_Generated.*` from the CNC folder. Start VACAM and the PLC, Reset, reference run | See 3.5 T1 | |
| B2 | **T5** (machine/testrig only): with the setting still on No, run a capacitive measurement / calibration that uses `WaitForCapacitiveMeasurement.nc` | See 3.5 T5 | |
| B3 | **T2:** close VACAM. Set "Auto-configure CNC variables" = Yes (Machine > Properties > CNC, Config user). Restart VACAM and the CNC/PLC | Setting saved as Yes | |
| B4 | Check the files in the CNC folder: content order, counts, name lengths, last line `Ende` | See 3.5 T2 | |
| B5 | Follow `eState` up to `Configured`; read the TwinCAT log; Reset, reference run; run one laser cycle | See 3.5 T2 | |
| B6 | **T3:** set the CNC folder to a non-existing or invalid path, restart. Then fix the folder and set `MAIN.fbVeListGenerator.bRerun` TRUE online | Error 104 + emergency stop, then `Configured` after the rerun | |
| B7 | Set the setting back to No and the CNC folder to its original value; restart | As B1 | |
| B8 | **T4:** B1, B3–B7 with the V353 configuration | As V912, V353 layout | |

## 5. Open questions

1. (Developer) R4: on a machine whose TwinCAT project already has a hand-kept V.E. list, does the loaded generated list replace it? Should the hand-kept list be removed when the setting is Yes?
2. (Developer) R2: do the TwinCAT projects of V912 machines in the field already have `NewLinearizationPosRequest`? If not, the capacitive measurement fails with the setting on No after this update.
3. Is there a V353 backup or testrig (Plates)? Without it, T4 is skipped.
4. Does the CNC start in TwinCAT User Mode? This only matters if T1–T3 run in simulation instead of on the testrig.
