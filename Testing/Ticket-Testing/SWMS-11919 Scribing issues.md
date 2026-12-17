---
jira: SWMS-11919
title: Scribing issues
machine: V631
fixed_version: "fix in PR #24211 naar Develop-4.11"
created: 2026-12-17
status: draft
tags: testplan, swms
---

# SWMS-11919 Scribing issues

Klant: Hofman Staalbouw BV, V631/1000M, equipment 20240131 (Jira-velden Customer, Machine(s), Equipment Number). Case 00281907.

## 1. Analyse van de ticket

### Probleem
- Melding (Jira-beschrijving): markeren op DU1 ging niet verder. Geen fout, geen time-out. De markeerunit stond minstens 8 uur op het materiaal.
- Klantlog in de backup (`Logs\Log 2026-10-27 10-40-21.log`, operatielijst `OperationList 2026-10-28__20-39-11 075f32.txt`):
  - Product: HE800A, lengte 13.73 m, Batch ID 23192, nesting 26.2464.
  - Hangend commando: #137, Drilling unit 1, Line marking, X 5090.26, Y 690.77, `U1: Gereedschaps ID 4 Markeerfrees 32 mm, U4: Gereedschaps ID 30 Markeerfrees 32 mm, file S1_42.nc`. Dit is spiegelmarkeren: DU1 is master, U4 (de LMU) is slave.
  - Laatste PLC-event 2026-10-28 20:50:03, daarna stilte tot 21:28. Om 21:29 geeft #137 een fout door ingrijpen van de operator.
  - Commando #135 (`S1_41.nc`, Y 99.23) ging wel goed. Op #121 tot #123 gingen de web supports van DU1 uit en weer in.
- Oorzaak (PR #24211, beschrijving van André Holtschlag):
  1. Met de web supports uit beperken die de Y-as van de slave. De gevraagde markeerpositie ligt boven die grens.
  2. Het MarkSlave-commando zet `bRequestWebSupportsToRest`, maar dat verzoek werd alleen uitgevoerd in `DR2State_ClaimAxis`.
  3. De machinezone bleef "wachten" teruggeven. De slave raakte nooit gereed, en de master wachtte zonder time-out.

### Oplossing
PR #24211 `SWMS-11919_Develop-4.11_markSlaveDeadlock_AH` naar `Develop-4.11` (open, alleen PLC):

| Commit | Wijziging | Bestand / plek |
|---|---|---|
| d2a9fd9e | Web supports naar rust terwijl de slave wacht op de zonevoorbereiding: `IF Drill.bRequestWebSupportsToRest THEN eState := DR2State_WebSupportToRest` | `DR2_Update.TcPOU`, actions `LMU_V631_ZAxis` en `LMU_V631_ZCylinder` |
| 31d9e840 | Master die bij spiegelmarkeren te lang op de slave wacht, stopt na 2 minuten: nieuwe timer `tnTimeOutWaitForSlave` (T#2M), fout `cERROR_ObjectAlreadyActive`, CauseErrorID = slave, daarna ToolUp | `FB_DrillV2.TcPOU`; `DR2_Update.TcPOU` algemeen deel + actions `V631`, `LMU_V631_ZAxis`, `LMU_V631_ZCylinder` |

Voorwaarde van de timer: `eState = DR2State_PrepareMarking AND nItpPreparationPhase = 1 AND bMirrorMarking AND NOT MZ_DR2_GetMarkToolReadyToStart(tegenoverliggende unit)`.

### Versie(s)
- Klantversie: VACAM 4.11.34.2 (index.xml van de backup).
- Fix: alleen op `Develop-4.11` via PR #24211. Geen PR naar develop gevonden (`gh pr list --search SWMS-11919`). Zie open vragen.
- Jira fix version: leeg.

### Geraakte machines
- V631 met Layout Marking Unit (LMU) en spiegelmarkeren, beide LMU-varianten (Z-as en Z-luchtcilinder).
- De LMU-actions van V630-MK2 (`LMU_V630_ZAxis`, `LMU_V630_ZCylinder`) en V633 (`LMU_V633`) zijn niet aangepast. Aanname: daar kan dezelfde hang nog optreden.

## 2. Risicoanalyse

I = impact, K = kans, Score = I x K (1-3 per as).

| # | Risico | Machine(s) | Functionaliteit | I | K | Score | Hoe testen |
|---|---|---|---|---|---|---|---|
| R1 | Web supports gaan naar rust terwijl DU1 al op het materiaal staat; materiaal minder ondersteund tijdens markeren of volgende boring | V631 + LMU | Spiegelmarkeren, boren met web support | 3 | 2 | 6 | T2: volgen web support en DU1 tijdens #137, daarna #138 tot einde stuk |
| R2 | Time-out van 2 min slaat aan bij een normale, trage slave-voorbereiding (lange Y-weg, tool change op de LMU) | V631 + LMU | Spiegelmarkeren | 2 | 2 | 4 | T4: tijd meten van slave-voorbereiding bij #135 en #137 |
| R3 | Na de time-out-fout herstart de cyclus niet goed (Redo / Start) | V631 + LMU | Foutafhandeling automatiek | 2 | 2 | 4 | T3: time-out uitlokken, daarna Redo + Start |
| R4 | Regressie bij spiegelmarkeren zonder Y-beperking | V631 + LMU | Spiegelmarkeren | 3 | 1 | 3 | T2/T4: #135 (Y 99.23) gaat gewoon door |
| R5 | Andere LMU-varianten houden het oude gedrag | V630-MK2, V633 | Spiegelmarkeren | 3 | 2 | 6 | Niet in deze test (geen code-wijziging); open vraag |
| R6 | De Z-luchtcilinder-variant wordt niet getest als de klant de Z-as-variant heeft (of omgekeerd) | V631 + LMU | Spiegelmarkeren | 2 | 2 | 4 | Variant vaststellen in de MC-database; andere variant alleen met een andere backup |

## 3. Testplan

### 3.1 Te testen VACAM-versies

| Rol | Versie | Bron | Lokale map |
|---|---|---|---|
| Baseline (reproduceren) | Develop-4.11 @ 1ac08b86 (= basis van PR #24211) | CI "Create Installer" run 50003701351, artifacts Installer + TwinCAT-UserMode | `C:\Temp\Vacam\setups\SWMS-11919-dev411-run50003701351` |
| Fix | PR #24211 @ 31d9e840 | CI "Create Installer" run 50003705952 | `C:\Temp\Vacam\setups\SWMS-11919-pr24211-run50003705952` |

De share `\\vasoftware` is vanaf de VM niet bereikbaar, daarom CI-installers. Beide runs zijn op 2026-12-17 handmatig gestart en geslaagd.

### 3.2 VASIM/TwinCAT nodig: Ja
PLC-wijziging. TwinCAT user mode runtime (VM, 4026.26) en VASIM rc.

### 3.3 Te testen configuraties

| Machine | Backup | Opmerking |
|---|---|---|
| V631 20240131 (primair) + VB1050 20240132 in dezelfde lijn | `C:\Temp\Customers\_jira\SWMS-11919\20240131_V631_261029_064822.zip` (Jira-bijlage) | VACAM 4.11.34.2; databases `VACAM_20240131_261029`, `PD_20240131_V631_261029`, `MC_20240131_V631_261029`, `MC_20240132_VB1050_261029` (bestaan nog niet) |

Geen backups voor V630-MK2 / V633 met LMU (share niet bereikbaar).

### 3.4 Te testen functionaliteit
- T1 Reproductie op baseline: product HE800A (nesting 26.2464) tot #137 spiegelmarkeren `S1_42.nc`.
- T2 Fix: hetzelfde product, #137 gaat door, de rest van het stuk wordt afgemaakt (R1, R4).
- T3 Fix, time-out: de slave blokkeren zodat hij niet gereed raakt; na 2 min fout en DU1 omhoog; daarna Redo + Start (R3). Hoe de slave te blokkeren in VASIM is nog een aanname (bijv. een web support-sensor forceren).
- T4 Tijd van de slave-voorbereiding bij #135 en #137 met de fix, ruim onder 2 min (R2).

### 3.5 Verwacht resultaat

| Test | Verwacht | Waar te zien |
|---|---|---|
| T1 | DU1 blijft op #137 staan, geen fout, geen time-out, cyclus loopt niet verder | VACAM-log: geen ERROR voor #137; PLC: DU1 `eState = DR2State_PrepareMarking`, `nItpPreparationPhase = 1`; LMU komt niet in een markeerstatus |
| T2 | LMU gaat naar `DR2State_WebSupportToRest`, web supports naar rust, daarna markeren #137 en verder met #138 | PLC: LMU `eState`; VACAM-grid: #137 Completed; stuk loopt tot het einde |
| T3 | Na 2 min fout op #137 met `cERROR_ObjectAlreadyActive`, CauseErrorID = LMU, DU1 tool up; na Redo + Start loopt de cyclus weer | VACAM-log ERROR met CommandIndex 137; PLC: `tnTimeOutWaitForSlave.Q`; grid |
| T4 | Wachttijd master op slave < 2 min (aanname: enkele seconden) | PLC: tijd tussen start PrepareMarking en markeren; VACAM-log timestamps |

## 4. Stappenplan

> [!info] Herbruikbaarheid
> Hetzelfde stappenplan draait op beide versies (baseline en fix) met dezelfde backup. Alleen de setupmap in stap A2 verschilt. T3 en T4 alleen op de fix.

### A. Opstarten (per versie)

| # | Stap | Verwacht resultaat | Resultaat |
|---|---|---|---|
| A1 | `bring-up.ps1 -Backup <backup zip> -Setup <setupmap> -ControlProgram -HardwareSimulation 'VASIM rc' -DryRun` | Klant, machines, versies en databases zoals in 3.3 | |
| A2 | Zelfde zonder `-DryRun` (baseline: dev-4.11-map; fix: PR-map; tweede keer `-Rebuild`) | VACAM 4.11 draait op de V631, TwinCAT Run, VASIM rc draait | |
| A3 | Controleren dat de PLC de fix wel/niet heeft: symbool `tnTimeOutWaitForSlave` bestaat alleen in de fix | Baseline: symbool onbekend; fix: bestaat | |
| A4 | Buffer: de staaf van batch 23192 (HE800A 13.73 m) in de infeed; staaf in VASIM op het dwarstransport/de infeed leggen | Meetrollen vinden de staaf | |
| A5 | Productie starten (Production > Cycle, Start) | Referentierun, daarna de lijst met 384 regels | |

### B. T1/T2: spiegelmarkeren #137

| # | Stap | Verwacht resultaat | Resultaat |
|---|---|---|---|
| B1 | Productie laten lopen tot #135 (`S1_41.nc`, Y 99.23) | #135 Completed op beide versies | |
| B2 | Bij #137 (`S1_42.nc`, Y 690.77) de PLC-status van DU1 en LMU volgen (`eState`, `nItpPreparationPhase`, `bMirrorMarking`, `bRequestWebSupportsToRest`) | Baseline: DU1 hangt in PrepareMarking, geen fout (5 min aanzien is genoeg). Fix: LMU via WebSupportToRest, markeren gaat door | |
| B3 | Fix: productie verder laten lopen tot het einde van het stuk | Alle regels Completed, geen fout | |

### C. T3/T4: time-out en wachttijd (alleen fix)

| # | Stap | Verwacht resultaat | Resultaat |
|---|---|---|---|
| C1 | Uit B1/B2: tijd tussen start PrepareMarking van DU1 en begin markeren, voor #135 en #137 | Beide ruim onder 2 min | |
| C2 | Stuk opnieuw tot vlak voor #137; slave blokkeren (methode volgt uit verkenning) | DU1 wacht | |
| C3 | 2 min wachten | Fout op #137, cERROR_ObjectAlreadyActive, LMU als oorzaak, DU1 omhoog | |
| C4 | Blokkade weghalen, Redo op #137, Start | #137 wordt gemarkeerd, cyclus loopt verder | |

### D. Afsluiten

| # | Stap | Verwacht resultaat | Resultaat |
|---|---|---|---|
| D1 | VACAM, VASIM sluiten, TwinCAT naar Config (`shut-down.ps1`) | Alles netjes dicht | |
| D2 | Databases laten staan of droppen: keuze Herbert | | |

## 5. Open vragen

1. Komt de fix ook op develop? Er is alleen een PR naar Develop-4.11.
2. V630-MK2 en V633 met LMU hebben dezelfde wacht zonder time-out (code niet aangepast). Moet dat in dit ticket of een nieuw ticket?
3. Welke LMU-variant heeft Hofman: Z-as of Z-luchtcilinder? Vast te stellen in `MC_20240131_V631_261029`. De andere variant blijft ongetest.
4. Is 2 minuten genoeg voor elke normale slave-voorbereiding, ook met een tool change op de LMU?
5. Hoe leg ik in VASIM de staaf goed voor de V631 met dwarstransport? Voor de VB1050 is dat uitgezocht (plugin-PR #102), voor de V631 nog niet.
6. T3 (time-out uitlokken): mag dat met geforceerde VASIM-ingangen, of is T3 een review van de code genoeg?
7. Backups van andere klanten met V631 + LMU voor een regressietest: liggen op de share, die vanaf de VM niet bereikbaar is.
