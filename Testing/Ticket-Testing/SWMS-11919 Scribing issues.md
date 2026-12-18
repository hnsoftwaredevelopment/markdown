---
jira: SWMS-11919
title: "Scribing issues"
machine: [V631]
fixed_version: fix in PR #24211 naar Develop-4.11
status: tested
tags: [testplan, swms]
---

# SWMS-11919 Scribing issues

> [!success] Conclusie (2026-12-18)
> **Probleem gereproduceerd: ja**, op Develop-4.11 (zonder fix). Met de toestand uit de klant-PLC-dump (LMU-wachtvlag `bWaitForDrillUnit3` TRUE vóór S1_42, klant-#137) blijft DU1 in PrepareMarking (211, fase 1) en de LMU in 101 staan: geen fout, geen time-out, na 3 min 45 s onveranderd. Zonder die ingreep treedt de hang in de simulatie niet op; de backup zelf bewijst dat de klant precies deze toestand had.
>
> **Fix getest en geslaagd: ja**, PR #24211. In dezelfde toestand zet de LMU de web supports naar rust en markeert; DU1 wacht 8,8 s en de lijst loopt zonder fout door. Ook de normale run (zonder ingreep) is geslaagd.
>
> **Niet getest:** de time-out van 2 min zelf (C3/C4, niet uit te lokken in de simulatie), de LMU-variant met Z-as, V630/V633 (niet aangepast in de PR), en de fix op develop (PR ontbreekt nog).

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
- T3 Fix, time-out: de slave blokkeren zodat hij niet gereed raakt; na 2 min fout en DU1 omhoog; daarna Redo + Start (R3). De slave blokkeren met geforceerde VASIM-ingangen (akkoord Herbert 2026-12-17); welke ingang precies, bijv. een web support-sensor, bepaal ik tijdens de test.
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
| A1 | `bring-up.ps1 -Backup <backup zip> -Setup <setupmap> -ControlProgram -HardwareSimulation 'VASIM rc' -DryRun` | Klant, machines, versies en databases zoals in 3.3 | Baseline OK (2026-12-17). MSI's hernoemd naar `VACAMSetup-4.11.37-dev411.msi` / `-pr24211.msi`, anders delen ze één uitpakmap |
| A2 | Zelfde zonder `-DryRun` (baseline: dev-4.11-map; fix: PR-map; tweede keer `-Rebuild`) | VACAM 4.11 draait op de V631, TwinCAT Run, VASIM rc draait | Baseline: VACAM 4.11.37-alpha.3173 draait. Twee pluginproblemen opgelost: ToolPath/RTSP-MSI uit de Launcher-cache (share onbereikbaar), en VASIM kreeg eerst een staaf van de VB1050 (buffer item 86279) i.p.v. de HE800A van de V631 (86291) |
| A3 | Controleren dat de PLC de fix wel/niet heeft: symbool `tnTimeOutWaitForSlave` bestaat alleen in de fix | Baseline: symbool onbekend; fix: bestaat | OK: in de TMC van dev-4.11 0 keer, van de PR 1 keer. PLC: `DrillV2[0..2].eType` = 3 (V631), `DrillV2[3].eType` = 11 (`LMU_V631_ZCylinder`) |
| A4 | Buffer: de staaf van batch 23192 (HE800A 13.73 m) in de infeed; staaf in VASIM op het dwarstransport/de infeed leggen | Meetrollen vinden de staaf | OK met workaround: reference run weigert met -2467 "Material in machine" (fotocellen MeasureUnit zien de staaf). Fotocel-ingangen [96],[97],[99],[100] tijdens de reference run op On forceren, daarna Release. Drag dogs duwen de staaf naar Y 1175: staaf opnieuw laden via VASIM Material > Open material file. Prompt "Confirm material on datumline": Yes |
| A5 | Productie starten (Production > Cycle, Start) | Referentierun, daarna de lijst met 384 regels | OK. Nieuwe lijst heeft 393-408 regels: klant-#135/#137 heten nu #119/#121 (2026-12-17) of #124/#126 (2026-12-18). S1_41/S1_42 stonden uit de backup al op Ready: in de database (VACAM gesloten, met `-Rebuild`) X 4820-5350 op None en X > 5350 op Ready gezet. Walk in control en Door control vooraf resetten in VASIM (TS1-RB1, TS2-RB1/RB3/RB5) |

### B. T1/T2: spiegelmarkeren #137

| # | Stap | Verwacht resultaat | Resultaat |
|---|---|---|---|
| B1 | Productie laten lopen tot #135 (`S1_41.nc`, Y 99.23) | #135 Completed op beide versies | OK: baseline 09:23:24, fix 10:19:11 en 10:36:43 |
| B2 | Bij #137 (`S1_42.nc`, Y 690.77) de PLC-status van DU1 en LMU volgen (`eState`, `nItpPreparationPhase`, `bMirrorMarking`, `bRequestWebSupportsToRest`) | Baseline: DU1 hangt in PrepareMarking, geen fout (5 min aanzien is genoeg). Fix: LMU via WebSupportToRest, markeren gaat door | Zonder ingreep hangt geen van beide versies (LMU-wachtvlag `bWaitForDrillUnit3` blijft FALSE in de simulatie). Met de klantconditie (vlag eenmalig TRUE via ADS, akkoord Herbert): **baseline hangt** (DU1 211 fase 1, LMU 101, geen fout, na 3 min 45 s onveranderd); **fix gaat door** (LMU 240 → 219). Zie sectie 9 |
| B3 | Fix: productie verder laten lopen tot het einde van het stuk | Alle regels Completed, geen fout | OK: ingekorte lijst (35 operaties X 4820-5350) alle Completed, geen fout (10:23:50 en 10:41:23) |

### C. T3/T4: time-out en wachttijd (alleen fix)

| # | Stap | Verwacht resultaat | Resultaat |
|---|---|---|---|
| C1 | Uit B1/B2: tijd tussen start PrepareMarking van DU1 en begin markeren, voor #135 en #137 | Beide ruim onder 2 min | OK: DU1 wacht 9,5 s (normaal) en 8,8 s (klantconditie) in 211 fase 1 |
| C2 | Stuk opnieuw tot vlak voor #137; slave blokkeren (methode volgt uit verkenning) | DU1 wacht | Niet gelukt met VASIM-ingangen: `CylinderRest` forceren geeft fout -7109 na 7 s; web support-druk forceren blokkeert "out" (DU1 in 231, niet 211). Met de klantconditie lost de fix de hang zelf op, dus DU1 wacht maar 8,8 s |
| C3 | 2 min wachten | Fout op #137, cERROR_ObjectAlreadyActive, LMU als oorzaak, DU1 omhoog | Niet getest: time-out niet uit te lokken zonder verdere PLC-schrijfacties. Timer loopt wel (`tnTimeOutWaitForSlave.ET` > 0 in fase 1) en reset bij gereed slave |
| C4 | Blokkade weghalen, Redo op #137, Start | #137 wordt gemarkeerd, cyclus loopt verder | Niet getest (volgt op C3) |

### D. Afsluiten

| # | Stap | Verwacht resultaat | Resultaat |
|---|---|---|---|
| D1 | VACAM, VASIM sluiten, TwinCAT naar Config (`shut-down.ps1`) | Alles netjes dicht | OK (2026-12-18 10:55) |
| D2 | Databases laten staan of droppen: keuze Herbert | | Databases staan nog (VACAM_20240131_261029, PD_20240131_V631_261029, MC_..._261029) |

## 5. Open vragen

1. Komt de fix ook op develop? **Antwoord Herbert (2026-12-17): ja.** Er is nu alleen een PR naar Develop-4.11; de develop-PR volgt nog. Deze test dekt alleen Develop-4.11.
2. V630-MK2 en V633 met LMU hebben dezelfde wacht zonder time-out (code niet aangepast). Moet dat in dit ticket of een nieuw ticket? **Antwoord Herbert: ja, meenemen.** Melden aan de developer (Jira-comment in het Engels, alleen na akkoord Herbert). R5 blijft open tot de code daarvoor is aangepast.
3. Welke LMU-variant heeft Hofman: Z-as of Z-luchtcilinder? **Uitgezocht:** in `CurrentConfig.tszip` (project `MC_20240132_V631.tsproj`) staan de NC-assen X1, X2, Y1-Y4, Z1-Z3 en S1-S3. Er is geen Z4, dus de LMU (U4) heeft geen Z-as. Aanname: variant `LMU_V631_ZCylinder`. Tijdens A3 bevestigen met de PLC-waarde `Drill.eType` van de LMU. De variant `LMU_V631_ZAxis` blijft ongetest (R6).
4. Is 2 minuten genoeg voor elke normale slave-voorbereiding, ook met een tool change op de LMU? **Antwoord Herbert: neem een ruimere marge, bijvoorbeeld 3 minuten.** Voorstel aan de developer: `PT := T#3M` in plaats van `T#2M`. In T4 meten we hoe lang de normale voorbereiding duurt.
5. Hoe leg ik in VASIM de staaf goed voor de V631 met dwarstransport? Voor de VB1050 is dat uitgezocht (plugin-PR #102), voor de V631 nog niet.
6. T3 (time-out uitlokken): mag dat met geforceerde VASIM-ingangen? **Antwoord Herbert: ja.**
7. Backups van andere klanten met V631 + LMU voor een regressietest: liggen op de share, die vanaf de VM niet bereikbaar is.

## 6. Stand van zaken (2026-12-17, einde dag)

Baseline (Develop-4.11, VACAM 4.11.37-alpha.3173) draait, maar T1 is nog niet uitgevoerd. VACAM, VASIM en TwinCAT zijn netjes afgesloten (TwinCAT in Config). Databases staan nog.

Bevindingen tot nu toe:

| # | Bevinding | Oplossing / workaround |
|---|---|---|
| 1 | Reference run geweigerd met -2467 `cERROR_MR_MaterialInMachine` (fotocellen MeasureUnit zien materiaal; clamp-encoders incrementeel, dus reference met materiaal niet toegestaan) | Vóór de eerste Start de 4 fotocel-ingangen [96],[97],[99],[100] op On forceren (ingangen zijn geïnverteerd), reference run, daarna Release |
| 2 | Tijdens de reference run trekken de drag dogs van het dwarstransport de staaf naar Y 1173 | Staaf opnieuw laden via VASIM Material > Open material file (Y 0, X-voorkant 4140) |
| 3 | Prompt "Confirm material on datumline" (datum-sensor niet gesimuleerd) | Yes |
| 4 | Nieuwe lijst heeft 393 regels; klant-#137 (S1_42, X 5090,26) is nu **#121**, klant-#135 (S1_41) is nu #119 | |
| 5 | Regels 3-22, 24-142, 146-150, 152 staan al op Ready uit de backup (operator zette S1_42 om 06:34 op Ready) | Productie sloeg het spiegelmarkeren daardoor over. 24 PD-operaties gedraaid, daarna Stop (15:21) |

Morgen verder:

1. Baseline opnieuw opstarten (bring-up met setup `SWMS-11919-dev411-run50003705952`), stappen 1-3 hierboven.
2. Herbert zet regels #103 (Move X 4903,94) t/m #121 (S1_42), of alleen S1_41/S1_42, op Redo.
3. Start, DU1 en LMU volgen in de PLC tot #121. Verwacht: DU1 blijft hangen in PrepareMarking zonder fout.
4. Daarna de fix-run (PR #24211), T2-T4.

## 7. Baseline T1 (2026-12-18, Develop-4.11, VACAM 4.11.37-alpha.3173)

| # | Stap | Resultaat |
|---|---|---|
| 1 | Operation.Status van buffer item 86291 vanaf X 4820 op None (VACAM gesloten, anders gebruikt VACAM zijn cache) | 32 operaties gereset, ook S1_41/S1_42 |
| 2 | Productie, lijst 09:19:16 (408 regels), S1_41/S1_42 None | S1_41 09:23:24 en S1_42 09:23:44 uitgevoerd, geen hang. DU1 211 fase 1→4→6, LMU 240 (WebSupportToRest) → 268 → 12 → 148 → 219 |
| 3 | Overige spiegelmarkeringen (X 9078-9363) | Alles goed. LMU kort in 101 (< 1 s) |
| 4 | Simulatie stopt op Walk in control (E33-108) en Door control (E33-101) | Reset met VASIM-knoppen TS1-RB1 en TS2-RB1/RB3/RB5 + machine Reset |

**Conclusie T1:** in de simulatie niet spontaan gereproduceerd. De hang staat wel in de backup zelf:

| Bron | Waarde om 06:47:58-06:48:00 (29-10) |
|---|---|
| `Additional\StateList.csv` | DU1 Prepare layout marking (211); LMU Machine zone function preparation (101), steering Prepare function (153) |
| `plcmemory.plcdump` (PLC.DMP) | DU1 `nItpPreparationPhase`=1, `bMirrorMarking`=TRUE; LMU `eState`=101, `bWaitForMeasureUnit`=TRUE, `bWaitForDrillUnit3`=TRUE; web supports (HydraulicCylinder[7]/[8]) `bInOnTime`=TRUE, `bInOnPressure`=FALSE |
| Klantlog | Laatste PLC-event 20:50:03 (28-10), daarna stil tot 21:28; 21:29:10 #137 S1_42 Error ReturnCode -4 |

Dit is precies de deadlock uit PR #24211: de LMU blijft in 101 hangen door de verouderde wachtvlag `bWaitForDrillUnit3`, komt niet in ClaimAxis, voert "web supports to rest" niet uit, en DU1 wacht zonder time-out. In de simulatie was `bWaitForDrillUnit3` FALSE; die vlag hangt af van waar DU3 op dat moment staat.

"In" op tijd (zonder druk) is normaal voor deze web supports (movement time 2 s), dus de druk is niet het verschil. Druk forceren (PressureWebSupport1/2 = 0) blokkeert "out" (geen tijd-fallback): doodlopend spoor.

Vervolg: blokkeertest op de baseline met een geforceerde VASIM-ingang, ingekorte lijst (X > 5350 op Ready).

### 7.1 Blokkeertest baseline (10:04-10:10)
- Lijst ingekort: X 4820-5350 op None (32), X > 5350 op Ready (102). Run ca. 8 min i.p.v. 35.
- `CylinderRest [102]` van de LMU (Z4) geforceerd On: S1_41 (#124) fout -7109 "The tool cylinder did not reach its end position" na ca. 7 s. Geen hang: de cilindercheck heeft een eigen time-out.
- Conclusie: geen VASIM-ingang zet de LMU in de klant-hang (101 met `bWaitForDrillUnit3`). Dat is PLC-logica. Voorstel aan Herbert: `DrillV2[3].bWaitForDrillUnit3 := TRUE` eenmalig via ADS schrijven naar de lokale simulatie-PLC.

## 8. Fix PR #24211 (2026-12-18, VACAM 4.11.37-pr24211)

| # | Test | Resultaat |
|---|---|---|
| A3 | `tnTimeOutWaitForSlave.PT` in PLC | 120000 ms (T#2M) op DrillV2[0] en [3] |
| T2 | S1_41/S1_42 onder simulatiecondities | S1_41 10:19:11, S1_42 10:19:30, LMU 240 → 268 → 219. Alle 35 operaties X 4820-5350 klaar, geen fout. **PASS** |
| T4 | Wachttijd DU1 op LMU (211 fase 1) | 10:19:15,9 → 10:19:25,4 = 9,5 s, ruim onder 2 min. Timer niet afgegaan |
| T3 | Time-out | Open: wacht op akkoord PLC-schrijfactie |

## 9. Klantconditie nagebootst (akkoord Herbert 2026-12-18: eenmalige ADS-schrijfactie naar lokale simulatie-PLC)

Script `swms11919-stale-du3.ps1`: na het laatste DU3-gat vóór de spiegelmarkering (Operation 3209856, X 5059,47 Y 205) eenmalig `DrillV2[3].bWaitForDrillUnit3 := TRUE`. Bij S1_42 is daarna ook `bWaitForMeasureUnit` TRUE (door de PLC zelf), net als in de klantdump.

| Versie | S1_42 (klant #137) | Resultaat |
|---|---|---|
| Develop-4.11 (baseline) | 10:49:34 LMU 101, steering 153; 10:49:37 DU1 211 fase 1, `bRequestWebSupportsToRest`=TRUE. Om 10:53:21 (3 min 45 s) onveranderd. Geen fout, geen time-out, VACAM-log stil sinds 10:49:21. Scherm: "Automatic list active", geen melding | **T1 gereproduceerd**, gelijk aan de klant-PLC-dump van 06:48 |
| PR #24211 (fix) | 10:36:45 LMU direct naar 240 WebSupportToRest (nieuw pad d2a9fd9e), 10:36:57 219 SlaveMarking; DU1 8,8 s in fase 1, timer ET terug naar 0 | **T2 PASS onder klantconditie**; S1_42 gemarkeerd, rest van de lijst klaar zonder fout |

T3 (time-out 2 min): niet afgegaan, omdat de fix de hang al oplost. De timer liep wel (`tnTimeOutWaitForSlave.ET` > 0 in fase 1) en reset bij gereed slave. Een geforceerde VASIM-blokkade van de slave geeft eigen PLC-fouten (-7109) in plaats van een wacht, dus de time-out zelf is in de simulatie niet uit te lokken zonder verdere PLC-schrijfacties.

**Conclusie:** probleem gereproduceerd op Develop-4.11 met de klantconditie (beide wachtvlaggen TRUE); met PR #24211 loopt dezelfde situatie goed door. Wachttijd master op slave 8,8-9,5 s, ruim onder 2 min (voorstel 3 min blijft staan als marge).

Open: V630/V633 LMU-actions (`LMU_V630_*`, `LMU_V633`) niet aangepast (R5); develop-PR volgt nog.

## 10. Bevindingen

Getest: PR #24211 (CI-run 50003705952) tegen Develop-4.11 (CI-run 50003701351), simulatie met TwinCAT UM en VASIM rc, backup 20240131_V631_261029 (Hofman, V631 met LMU Z-cilinder).

| # | Bevinding | Bron |
|---|---|---|
| 1 | De backup bevat de hang zelf: om 06:48 staat DU1 in PrepareMarking (211, fase 1) en de LMU in WaitForFunctionPrepareMZ (101), met `bWaitForMeasureUnit` en `bWaitForDrillUnit3` allebei TRUE | `Additional\StateList.csv`, `plcmemory.plcdump` |
| 2 | In de klantlog staat de machine na 20:50:03 stil tot 21:28, daarna #137 S1_42 fout -4 door ingrijpen operator | `Logs\Log 2026-10-27 10-40-21.log` |
| 3 | In de simulatie blijft `bWaitForDrillUnit3` FALSE: zonder ingreep hangt geen van beide versies | Runs 2026-12-18 09:19 en 10:15 |
| 4 | Develop-4.11 met de klantconditie (`bWaitForDrillUnit3` eenmalig TRUE vóór S1_42): DU1 blijft in 211 fase 1, LMU in 101, geen fout, geen time-out, VACAM-log stil. Gereproduceerd | Run 2026-12-18 10:49 |
| 5 | PR #24211 met dezelfde conditie: LMU gaat naar WebSupportToRest (240) en markeert (219); DU1 wacht 8,8 s; rest van de lijst zonder fout | Run 2026-12-18 10:36 |
| 6 | Normale wachttijd master op slave 8,8-9,5 s. De time-out (T#2M) ging niet af en is in de simulatie niet uit te lokken. Voorstel blijft T#3M voor extra marge | PLC `tnTimeOutWaitForSlave` |
| 7 | `LMU_V630_ZAxis`, `LMU_V630_ZCylinder` en `LMU_V633` hebben dezelfde wacht zonder time-out en zijn niet aangepast | Code-analyse, open vraag 2 |
| 8 | De fix staat alleen op Develop-4.11; een PR naar develop ontbreekt nog | Open vraag 1 |

**Oordeel:** de fix lost de hang op voor de V631 met LMU Z-cilinder onder de klantconditie. Niet getest: de time-out zelf (C3/C4), de LMU-variant met Z-as, en V630/V633.

Nog niet in Jira gezet; Herbert beslist wanneer.
