---
type: ticket-testplan
jira: BT1-2476
title: "Auto config G-code: V.E. variables (structs, list generator, load, channel pointer)"
machine: [V353, V807, V912]
fixed_version: develop (na 2026-12-15)
tester: Herbert Nijkamp
created: 2026-12-22
updated: 2026-12-23
status: getest
tags: [testplan, bt1]
---

# BT1-2476 Auto config G-code - V.E. variables (structs, list generator, load, channel pointer)

> [!info] Scope (2026-12-23)
> Alleen **V353** (de functie zelf) en **V807** (regressie). De V912 valt buiten deze test.
>
> **Aanvulling (2026-12-23, Herbert):** de test ook op de **V912** uitvoeren, als extra (de eigenlijke V912-test is voor Martijn). Zie T6-T9 en stappenplan D.

## 1. Analyse van de ticket

**Probleem**
- De V.E.-variabelen zijn gedeeld geheugen tussen G-code en PLC.
- Ze staan nu met de hand in het TwinCAT-project van elke machine.
- Foutgevoelig en lastig synchroon te houden met de PLC-structs (ticket, PR #23925).

**Oplossing**
- De PLC maakt de V.E.-lijst zelf bij het opstarten, uit de `ST_Ve*`-structs.
- Schrijft de lijst naar de CNC-map en laadt hem via ADS in de CNC.
- Koppelt daarna een kanaal-pointer, na een layoutcontrole (één waarde schrijven en teruglezen).
- PR #23925, gemerged op develop 2026-12-15 (merge 30be8a78). PR #24022 (hybride lijst) zit erin.
- Nog open, niet in deze test: #23133 (POC), #24146.

**Instelling**
- VACAM-property **"Auto-configure CNC variables"** (`bAutoConfigCncVariables`).
- Machine-object, categorie CNC, gebruikersniveau Config, standaard **No**.
- Na wijzigen: VACAM en CNC herstarten (`MachineContainer.cs`).
- Alleen zichtbaar voor V353, V912 en LARS (`AvailableFor`). **Niet voor V807.**
- Vervangt "Use CNC improvements" (`bCncImprovementsEnabled`, BT1-2481); oude waarde wordt niet overgenomen.

**Gedrag bij Yes** (`Main.TcPOU`, `FB_VeListGenerator.TcPOU`, `docs/design/cnc.md`)
- Generator alleen actief bij Yes én machinetype V353, V912 of LARS.
- Main blijft in `PlcState_Config` tot de generator klaar is (`IsFinished := NOT bEnabled OR bConfigured OR bError`).
- Bestanden: `VeChannelVariables_Generated.lis` en `.vedat` in `Machine.sCncInterpolationFolderName`.
- Inhoud: eerst `ST_VeChannelVariables` (scope `CHANNEL`), daarna de globale variabelen uit `ST_CncExternalVariables_Ch_0_LaserCutting` (scope `GLOBAL`).
- V353-layout (`E_VeGlobalLayout.V353`): het ongebruikte geheugen heet `Dummy1..N`, de losse `Pulse*`-variabelen blijven.
- Timing: wacht max. 60 s op de CNC-HLI, probeert laden ca. 30 s opnieuw (15 x 2 s), wacht daarna zonder limiet op de kanaal-pointer.
- Fout: system error 104-109 + interne emergency stop (SafetyGroup-oorzaak 475); reden in `sErrorReason` en TwinCAT-log (`V.E. list generator: ...`).
- Herstel: `bRerun` online op TRUE zet de lijst opnieuw, zonder PLC-herstart.
- Bij het laden eenmalig een cycle-time overrun van SDA/COM: verwacht (PR).

| Fout | Constante | Betekenis |
|---|---|---|
| 104 | `cSEMSG_VeListCncFolderInvalid` | CNC-map leeg of ongeldig |
| 105 | `cSEMSG_VeListTypeInfoReadFailed` | Type-info niet te lezen |
| 106 | `cSEMSG_VeListLayoutNotSupported` | Type niet ondersteund of struct > 70 members |
| 107 | `cSEMSG_VeListFileWriteFailed` | `.lis`/`.vedat` schrijven mislukt |
| 108 | `cSEMSG_VeListLoadFailed` | CNC weigert lijst, of HLI niet binnen 60 s |
| 109 | `cSEMSG_VeListLayoutMismatch` | Layoutcontrole: teruggelezen waarde wijkt af |

**Altijd actief, ook bij No**
- `NewLinearizationPositionRequest` → `NewLinearizationPosRequest` (CNC-limiet 26 tekens), in `VEVariables.cs` en de V912-G-code (`LinearizeRoutine.cs`, `WaitForCapacitiveMeasurement.nc`). Raakt V353 en V807 niet.
- V912: de met de hand bijgehouden V.E.-lijst in het TwinCAT-project van de regressiebackup `20259997_V912_Integration_261202_132023` heeft nog de lange naam (`var[55].name NewLinearizationPositionRequest`, GLOBAL REAL64). Bij No kent de CNC de nieuwe korte naam dan niet (R6).
- Motion- en Kinematics-library bijgewerkt (hernoemd member). Die libraries draaien op alle machines.

**Versie(s)**
- Alleen develop, na 2026-12-15. Niet in RC-4.34.0.
- Te gebruiken: `\\vasoftware\setups\VACAM\Vacam-develop\VACAMSetup-4.35.0-develop.2612222059.msi` + `-usermode.zip` (22-12).

**Geraakte machines**
- V353 (en LARS): de functie.
- V807: Stäubli-robot, geen CNC en geen V.E.-lijst (`docs/machines/v807.md`). Alleen de gewijzigde startvolgorde in `Main` en de library-update raken hem.

## 2. Risicoanalyse

| # | Risico | Machine(s) | Functionaliteit | I | K | Score | Hoe testen |
|---|---|---|---|---|---|---|---|
| R1 | Startup wacht op de generator; meldt hij niet "klaar", dan start de machine niet | V807, V353 | PLC-start, referentierun | 3 | 1 | 3 | Code: uitgeschakeld = direct klaar. T1 (V353 No), T5 (V807) |
| R2 | Bij Yes: lijst fout/te groot/geweigerd → system error + emergency stop bij elke start | V353 | Opstarten | 3 | 2 | 6 | T2, T3 |
| R3 | Bij Yes wordt een lijst geladen bovenop de lijst uit het TwinCAT-project. Onbekend wat de CNC met twee lijsten doet (aanname: geladen lijst vervangt hem) | V353 | Lasercycli die globale V.E.-variabelen gebruiken | 3 | 2 | 6 | T2: na Configured een CNC-programma / productie draaien. Open vraag 1 |
| R4 | Library-update wijzigt geheugenlayout van de globale V.E.-variabelen | V353 | Laserprocessen | 2 | 1 | 2 | T2: layoutcontrole slaagt; CNC-programma loopt |
| R5 | Library-update (Motion) raakt as-aansturing op andere machines | V807 | Meetrollen, rotatie-as, outfeed | 2 | 1 | 2 | T5: referentierun + één cope-productie |
| R6 | V912 bij No: G-code gebruikt nu `NewLinearizationPosRequest`, de handmatige lijst van de machine heeft nog `NewLinearizationPositionRequest`. Capacitieve meting / linearisatie vindt de variabele niet | V912 | Capacitieve meting, linearisatie laserkop | 3 | 3 | 9 | T6 (lijst in backup) en T7 (G-code met korte naam bij No) |

## 3. Testplan

### 3.1 Te testen VACAM-versies
- develop `4.35.0-develop.2612222059` (22-12, bevat merge 30be8a78), met usermode-zip.
- Geen baseline: nieuwe functie, geen bugfix. T1 en T5 zijn de regressie.

### 3.2 VASIM/TwinCAT nodig: Ja
- PLC-wijziging; op de V353 moet de CNC draaien (TcCnc). TwinCAT User Mode + VASIM.
- V353 in UM: CNC-programma's, reset en referentierun lopen op develop 4.35 (plugin, V353-notities).
- V807 in VASIM: emulatorless Stäubli-simulatie, Stäubli Robotics Suite niet nodig (VASIM-changelog).
- In simulatie komt de PLC uit de develop-build, maar de I/O- en CNC-configuratie (met de met de hand bijgehouden V.E.-lijst) uit de `CurrentConfig.tszip` van de backup (`load-control-program.ps1`). Correctie 2026-12-23: eerder stond hier dat de CNC-configuratie uit de develop-build kwam.

### 3.3 Te testen configuraties
| Machine | Backup | Bron |
|---|---|---|
| V353 | `20240031_V353_260610_094855.zip` (Fineline, VACAM 4.32) | `\\vasoftware\Testdata\RegressionTests\V353` (bekend werkend op develop 4.35) |
| V807 | `20260074_V807_261216_170024.zip` (V807MK2, Trinity Steel, VACAM 4.11.36.4) | Jira PSP-17281 (nieuwste V807-backup; geen V807 op de share). Let op: upgrade 4.11 → 4.35; een upgradeprobleem is geen BT1-2476-bevinding |
| V912 | `20259997_V912_Integration_261202_132023.zip` (Integration, 2026-12-02) | `\\vasoftware\Testdata\RegressionTests\V912\IntegrationTest` (nieuwste). V912 heeft geen Plates-health-check, dus VACAM start normaal |

### 3.4 Te testen functionaliteit
| Test | Machine | Instelling | Wat |
|---|---|---|---|
| T1 | V353 | No | Regressie: niets gegenereerd, start, reset, referentierun, CNC-programma |
| T2 | V353 | Yes | Happy flow: bestanden, inhoud, laden, pointer, layoutcontrole, referentierun, CNC-programma |
| T3 | V353 | Yes | Foutpad: ongeldige CNC-map → error 104 + emergency stop; herstel met `bRerun` (optioneel) |
| T4 | V353 | No | Terugzetten: weer als T1 |
| T5 | V807 | n.v.t. | Regressie: instelling niet zichtbaar, start, reset, referentierun, één cope-productie |
| T6 | V912 | - | Naam van de linearisatievariabele in de handmatige V.E.-lijst van de backup (R6) |
| T7 | V912 | No | Regressie: niets gegenereerd, start, reset, referentierun. G-code met korte naam `NewLinearizationPosRequest` (R6) en met lange naam |
| T8 | V912 | Yes | Happy flow: bestanden (V912-layout, `Pulse : LaserPulseControlData[11]`), laden, pointer, layoutcontrole, referentierun. G-code met korte en lange naam: laat zien of de geladen lijst de handmatige vervangt (R3) |
| T9 | V912 | Yes | Foutpad met VACAM erbij: CNC-map ongeldig → error 104 als melding in VACAM + emergency stop; herstel |

### 3.5 Verwacht resultaat
| Test | VACAM / bestanden | PLC / TwinCAT-log |
|---|---|---|
| T1 | Geen `VeChannelVariables_Generated.*` in de CNC-map | `MAIN.fbVeListGenerator.eState` = `WaitForConfiguration`; geen error 104-109; referentierun OK |
| T2 | `.lis` + `.vedat` in de CNC-map; eerst `struct`-blokken, dan `CHANNEL`-, dan `GLOBAL`-variabelen; `Dummy1..N` en losse `Pulse*`; geen naam > 26 tekens; laatste regel `Ende` | `eState` → `Configured`; `bConfigured` TRUE, `bError` FALSE, `pChannelVariables` <> 0; referentierun pas daarna; geen `V.E. list generator:`-fout in het log (eenmalige SDA/COM-overrun mag) |
| T3 | - | Error 104, emergency stop (oorzaak 475), map in `sErrorReason`; na herstel + `bRerun`: `Configured` zonder PLC-herstart |
| T4 | Als T1 (oude bestanden mogen blijven staan, worden niet geladen) | Als T1 |
| T5 | "Auto-configure CNC variables" niet in Machine > Properties > CNC; productie klaar | `eState` = `WaitForConfiguration`; geen error 104-109; PLC naar SetConfig zonder extra wachttijd |
| T6 | Lange naam in de lijst → R6 geldt voor deze backup | - |
| T7 | Geen `*_Generated.*` geschreven; G-code met korte naam geeft een CNC-fout (onbekende variabele) = R6 bevestigd; lange naam `Ready` | `eState` 0; referentierun OK |
| T8 | `.lis`/`.vedat` met V912-layout, max. 26 tekens, `Ende`; G-code met korte naam `Ready` | `Configured`; referentierun OK. Lange naam: `Ready` = handmatige lijst nog actief, fout = vervangen |
| T9 | System error 104 zichtbaar in VACAM | Emergency stop; na herstel `Configured` |

## 4. Stappenplan

> [!info] Eén setup (develop 2612222059) voor beide machines. V353: B1-B6. V807: C1-C4.

### A. Voorbereiden
| # | Stap | Verwacht resultaat | Resultaat |
|---|---|---|---|
| A1 | Setup + usermode-zip lokaal naar `C:\Temp\Vacam\setups\4.35.0-develop.2612222059\` | Lokaal | OK (2026-12-23) |
| A2 | V353-backup lokaal; V807-backup uit PSP-17281 lokaal | Lokaal | OK |
| A3 | Dry run bring-up V353 en V807 | Plugin vindt backup, setup en UM-bestanden | OK, beide (trial-licentie loopt tot 2026-12-29) |

### B. V353
| # | Stap | Verwacht resultaat | Resultaat |
|---|---|---|---|
| B1 | Bring-up V353 (TwinCAT UM + VASIM). CNC-map noteren (Machine > Properties > CNC) | OK, maar **zonder VACAM** (`-WithoutVacam`): een release-VACAM start een V353 niet zonder de 5 Plates-services. PLC geconfigureerd uit de MC-database (9634 writes, 0 fouten). CNC-map `C:\ProgramData\Beckhoff\TwinCAT\Mc\Cnc\` |
| B2 | **T1:** instelling No (standaard). Geen `*_Generated.*` in de CNC-map; `eState` lezen; reset, referentierun (2e poging, zie V353-notities), CNC-programma | **OK.** `eState` 0, `bEnabled` FALSE, geen fout, geen bestanden; Main door naar eState 5 zonder wachten. Referentierun: -96 (bekend simulatieprobleem, zie 6.2) |
| B3 | **T2:** VACAM netjes sluiten, instelling op Yes (MC-database of Config-gebruiker), volledige herstart | OK: `AutoConfigCncVariables` = 0x01 in de MC-database (kopie), volledige herstart |
| B4 | Bestanden in de CNC-map controleren (volgorde, telling, naamlengtes, `Ende`) | **OK.** 18 structs vóór de variabelen; 206 variabelen: 4 CHANNEL + 202 GLOBAL; 136 `Dummy` + 9 losse `Pulse*`; langste naam 26 tekens; CRLF; laatste regel `Ende`; `.lis` = `.vedat` |
| B5 | `eState` tot `Configured` volgen, TwinCAT-log lezen, reset, referentierun, CNC-programma | **OK.** `Configured` binnen 1 s; layout gecontroleerd (`V412Specific.PrecitecHealthMonitoring.MaxTempCuttingHead`, offset 472); log zonder fout. G-code schrijft/leest GLOBAL en CHANNEL, PLC ziet dezelfde waarden. Referentierun: -96 |
| B6 | **T3** (optioneel): CNC-map ongeldig, herstart; map herstellen, `bRerun` TRUE | **OK** (via `bRerun` i.p.v. herstart, zie 6.1): `Error`, reden "CNC folder ... too long", emergency stop; na herstel `Configured` zonder PLC-herstart |
| B7 | **T4:** instelling terug op No, CNC-map terug, herstart | **OK.** `eState` 0, oude bestanden niet herschreven, G-code met GLOBAL-variabele `Ready`. Referentierun: -96 |
| B8 | Shut-down | OK |

### C. V807
| # | Stap | Verwacht resultaat | Resultaat |
|---|---|---|---|
| C1 | Bring-up V807 (TwinCAT UM + VASIM) | **OK.** VACAM 4.35 develop (upgrade vanaf 4.11.36.4 zonder problemen), VASIM, robot emulatorless |
| C2 | Machine > Properties > CNC: instelling aanwezig? `eState` lezen | **OK.** `bEnabled` FALSE, `eState` 0, `bError` FALSE, `bPlcConfigured` TRUE; Main door naar eState 5. Instelling bestaat niet voor V807 (`AvailableFor(V353, V912, LARS)`; UI niet geopend) |
| C3 | Reset, referentierun, één eenvoudige cope-productie | **Deels.** Reset en referentierun OK (incl. TCP-melding robot). Productie gestart, stopt op -131 "material detected by measure unit but not on infeed conveyor": materiaalpositie in VASIM, geen BT1-2476 (zie 6.2). Geen error 104-109 |
| C4 | Shut-down, opruimen | OK (VACAM sloot pas na de shut-down-timeout, zie 6.2) |

### D. V912 (aanvulling 2026-12-23)
| # | Stap | Verwacht resultaat | Resultaat |
|---|---|---|---|
| D1 | V912-backup lokaal; **T6:** handmatige V.E.-lijst in `CurrentConfig.tszip` doorzoeken op `NewLinearization` | Naam genoteerd | **R6 geldt:** `var[55].name NewLinearizationPositionRequest` (60 variabelen) |
| D2 | Bring-up V912 met VACAM (TwinCAT UM + VASIM), instelling No. Walk-in light curtains resetten in VASIM | VACAM start, PLC configured | **OK.** VACAM 4.35 develop (upgrade vanaf 4.33), VASIM rc |
| D3 | **T7:** `eState` lezen, geen nieuwe `*_Generated.*`; reset, referentierun; G-code `V.E.NewLinearizationPosRequest = 1` en `V.E.NewLinearizationPositionRequest = 1` op het CNC-kanaal | Zie 3.5 T7 | **OK, R6 bevestigd.** `eState` 0, `bEnabled` FALSE, geen bestanden, Main eState 5. Referentierun OK (10:56:43). G-code: `G4` alleen `Ready`, `RetractBaseZ` (var[54]) `Ready`, `LinearizationPositionOk` (var[56]) `Ready`; korte naam **Error**, lange naam **Error**, ingekorte naam (26 tekens) **Error**. De CNC slaat var[55] (naam > 26 tekens) over |
| D4 | VACAM netjes sluiten, instelling op Yes (MC-database, kopie), volledige herstart | Instelling Yes | OK: `AutoConfigCncVariables` 0x01, `bAutoConfigCncVariables` TRUE in de PLC |
| D5 | **T8:** bestanden controleren, `eState` tot `Configured`, reset, referentierun, beide G-codes opnieuw | Zie 3.5 T8 | **OK.** `Configured`, pointer gezet, layout gecontroleerd (offset 472). Lijst: 19 structs (o.a. `LaserPulseControlData`), 64 variabelen: 4 CHANNEL + 60 GLOBAL, `Pulse` als array, geen `Dummy`, max. 26 tekens, `Ende`, `.lis` = `.vedat`. GLOBAL-deel identiek aan de handmatige lijst (volgorde en type), alleen [55] heeft de korte naam. Korte naam nu **`Ready`**; lange en ingekorte naam Error. Referentierun OK (11:07:13) |
| D6 | **T9:** CNC-map te lang maken, `bRerun` geven; melding in VACAM; map terug, `bRerun`, Reset | Zie 3.5 T9 | **OK, met één bevinding.** In VACAM: `E27-104-PLC` "V.E. variables: the CNC export absolute path is empty or too long, the V.E. list is not generated" en `E33-475-EmergencyControl` "Internal emergency stop: the V.E. variables could not be set up in the CNC". Na herstel + `bRerun`: `Configured` zonder PLC-herstart, bestanden herschreven; Reset heft de emergency stop op. **E27-104 blijft in VACAM staan** (ook na ResetAll); referentierun en Start werken wel (zie 6.2 #12) |
| D7 | Shut-down; instelling in de MC-database terug op No | OK | OK (TwinCAT in Config, instelling 0x00) |

Geen productie op de V912: in simulatie stopt de lijst bij `ScanProfile.nc` (plugin, V912-notities).

## 5. Open vragen

1. (Andre) R3: vervangt de geladen lijst de lijst uit het TwinCAT-project, of moet die bij Yes weg?
2. ~~T3 uitvoeren?~~ Ja (Herbert, 2026-12-23).
3. ~~V807-backup?~~ Klantbackup uit PSP-17281 gebruikt (go 2026-12-23).

## 6. Resultaten (2026-12-23)

### 6.1 Uitvoering en afwijkingen van het plan
- Setup: `VACAMSetup-4.35.0-develop.2612222059` + usermode-zip, TwinCAT UM + VASIM rc.
- **V353 zonder VACAM.** Een release-VACAM start een V353 niet zonder de 5 Plates-services (`StartupHealthCheck`: 40 pogingen per service, daarna stopt de start). Daarom de plugin-modus `-WithoutVacam`: de PLC wordt uit de MC-database geconfigureerd zoals VACAM dat doet. De instelling is in de MC-database (kopie) gezet: `PropertyValues`, ClassID 1, `AutoConfigCncVariables` 0x01/0x00.
- **T3 via `bRerun`** in plaats van een herstart: de plugin schrijft de CNC-map altijd zelf. Fout gemaakt door een te lange CNC-map online te schrijven (252 tekens) en `bRerun` te geven. Zelfde codepad (`SetFilePaths` → `HandleError(104)`). Error 104 zelf is zonder VACAM niet als melding zichtbaar; wel log, `sErrorReason`, emergency stop.
- **R3 extra getest:** G-code op het CNC-kanaal schrijft `V.E.PierceLaserPower` (GLOBAL) en `V.E.LaserSource.Set/Current.Power` (CHANNEL); de PLC leest via `pChannelVariables` dezelfde waarden.

### 6.2 Bevindingen
| # | Bevinding | BT1-2476? |
|---|---|---|
| 1 | V353: generator werkt. Lijst binnen 1 s geschreven, geladen en layout gecontroleerd; inhoud klopt (18 structs, 4 CHANNEL, 202 GLOBAL, V353-layout, max. 26 tekens) | Ja, OK |
| 2 | G-code kan GLOBAL- en CHANNEL-variabelen uit de gegenereerde lijst lezen en schrijven; PLC ziet dezelfde waarden | Ja, OK |
| 3 | Foutpad: reden in `sErrorReason` en TwinCAT-log, emergency stop (Machine.bEmergencyStop, safety group EmergencyControl); herstel met `bRerun` zonder PLC-herstart; Reset heft de emergency stop op | Ja, OK |
| 4 | Instelling No (V353 en V807): generator uit, geen bestanden, geen wachttijd bij opstarten; oude bestanden blijven staan en worden niet herladen | Ja, OK |
| 5 | V353 referentierun -96 (laserkop ziet botsing) bij No én Yes | Nee: bekend simulatieprobleem (plugin V353-notities) |
| 6 | Bij elke TwinCAT-start `LoadDrv for driver >TcNcObjects< failed`, ook bij No | Nee: User Mode runtime |
| 7 | Geen eenmalige SDA/COM-overrun gezien in de log | Geen probleem (PR noemt hem verwacht) |
| 8 | V807: DoorControl-fout (deur robotcel open) bij start; opgelost door deur dicht + cabine-reset in VASIM | Nee: startsituatie VASIM |
| 9 | V807 productie: -131 materiaal op meetunit, niet op infeed conveyor | Nee: materiaalpositie VASIM |
| 10 | V807: VACAM sluit traag; Stäubli info channel blijft 192.168.6.40:7802 proberen | Nee: simulatie zonder robotcontroller |
| 11 | **V912 bij No: de linearisatievariabele is niet bereikbaar.** De handmatige lijst van de backup heeft `NewLinearizationPositionRequest` (31 tekens); de CNC slaat die over. De G-code van develop (`WaitForCapacitiveMeasurement.nc`, `LinearizeRoutine.cs`) gebruikt de korte naam en krijgt een CNC-fout. De lange naam werkte in deze lijst ook vóór de ticket al niet. Gevolg: elke V912 die naar deze versie gaat met instelling No moet een handmatige lijst met `NewLinearizationPosRequest` hebben, anders faalt de capacitieve meting / linearisatie | Ja: **risico R6, melden aan ontwikkelaar** |
| 12 | Na herstel met `bRerun` blijft systeemfout E27-104 in VACAM staan. De generator roept alleen `CreateMessage` aan (`HandleError`) en wist de melding niet bij `Configured`. PLC-flag (`Main.SystemErrorFlag.bLevel` 0) en emergency stop zijn wel weg; referentierun en Start werken. Pas weg na PLC-herstart (aanname) | Ja, cosmetisch (servicepad, `bRerun` is voor service) |
| 13 | V912 bij Yes: gegenereerde lijst is actief (korte naam werkt); GLOBAL-deel identiek aan de handmatige lijst behalve [55]. Twee lijsten naast elkaar geven bij deze backup geen conflict | Ja, OK (vraag 1 deels beantwoord) |
| 14 | V912 productie stopt op W1046-119 "A person scan needs to be performed" (laser safety) | Nee: simulatie |

### 6.3 Conclusie
- **V353: geslaagd.** De automatische V.E.-lijst wordt gegenereerd, geladen en gecontroleerd; G-code en PLC delen het geheugen; het foutpad en het herstel werken; met No verandert er niets.
- **V807: geslaagd (regressie).** Geen invloed van de gewijzigde opstartvolgorde en library-update: PLC start, reset en referentierun OK. Productie niet afgemaakt door materiaalpositie in VASIM, los van deze ticket.
- **V912 (extra): functie geslaagd, één echt risico.** Bij Yes werkt alles: V912-layout, laden, layoutcontrole, de G-code met de korte naam, foutmelding 104 zichtbaar in VACAM, herstel. Bij No (de standaard) is de linearisatievariabele onbereikbaar met de handmatige lijst van de regressiebackup (bevinding 11): dit moet de ontwikkelaar weten vóór release, net als bevinding 12 (melding 104 blijft staan na herstel).
- Vraag 1 (Andre): bij de V912 werkt de gegenereerde lijst naast de handmatige, die hier op één naam na gelijk is. Of de geladen lijst de handmatige vervangt of aanvult is zo niet te onderscheiden; bij een handmatige lijst met een andere volgorde blijft de vraag open. Op de V353 was het niet te beslissen: `PierceLaserPower` staat in beide lijsten.