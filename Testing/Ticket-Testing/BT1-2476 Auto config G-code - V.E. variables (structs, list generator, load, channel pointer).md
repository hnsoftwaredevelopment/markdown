---
type: ticket-testplan
jira: BT1-2476
title: "Auto config G-code: V.E. variables (structs, list generator, load, channel pointer)"
machine: [V912, V353]
fixed_version: develop (na 2026-12-15)
tester: Herbert Nijkamp
created: 2026-12-22
status: draft
tags: [testplan, bt1]
---

# BT1-2476 Auto config G-code - V.E. variables (structs, list generator, load, channel pointer)

## 1. Analyse van de ticket

- **Probleem:** de V.E.-variabelen (gedeeld geheugen tussen G-code en PLC) staan nu met de hand in het TwinCAT-project van elke machine. Foutgevoelig en lastig synchroon te houden met de PLC-code (ticket, PR #23925).
- **Oplossing:** de PLC maakt de lijst zelf bij het opstarten, uit de `ST_Ve…`-structs, schrijft `.lis` + `.vedat` naar de CNC-map, laadt de lijst via ADS in de CNC en koppelt een kanaal-pointer met een layoutcontrole (één waarde schrijven en teruglezen).
  - PR #23925 "BT1-2476 Auto-configure CNC V.E. variables", gemerged op develop 2026-12-15 (merge 30be8a78), +3167/-17, 48 bestanden.
  - PR #24022 (hybride, gemerged in #23925): één schakelaar die de nieuwe kanaalvariabelen (scope CHANNEL) en de oude globale variabelen (scope GLOBAL) samen in één lijst zet.
  - Nog open, niet in deze test: #23133 (POC), #24146 (LaserSource-voorbeeld).
- **Instelling:** VACAM-property **"Auto-configure CNC variables"** (`bAutoConfigCncVariables`), op het Machine-object, categorie CNC, gebruikersniveau Config, standaard **No**. Na wijzigen: VACAM en CNC herstarten (`MachineContainer.cs`). Vervangt "Use CNC improvements" (`bCncImprovementsEnabled`, BT1-2481); een oude waarde wordt niet overgenomen.
- **Gedrag** (`Main.TcPOU`, `docs/design/cnc.md`):
  - Generator alleen actief bij instelling Yes én machinetype V353, V912 of LARS.
  - De PLC gaat pas van Config naar SetConfig als de generator klaar is (`IsFinished` = uitgeschakeld, geladen of fout).
  - Fout (map ongeldig, type-info, layout niet ondersteund, bestand, laden, layout verschilt): system error 104-109 + emergency stop; details in het TwinCAT-log.
  - Bestanden: `VeChannelVariables_Generated.lis` / `.vedat` in `Machine.sCncInterpolationFolderName` (UserPath2, anders `%ProgramData%\Beckhoff\TwinCAT\Mc\Cnc\` vanaf 4026).
  - Bij het laden meldt de CNC eenmalig een cycle-time overrun van de SDA/COM-taken; volgens de PR verwacht en onschuldig.
- **Altijd actief, ook bij instelling No:** V.E.-naam `NewLinearizationPositionRequest` is ingekort tot `NewLinearizationPosRequest` (CNC-limiet 26 tekens) in `VEVariables.cs` en in de V912-G-code `WaitForCapacitiveMeasurement.nc`. Motion- en Kinematics-library aangepast.
- **Versie(s):** alleen develop, na 2026-12-15. **Niet in RC-4.34.0** (branch kent de instelling niet; gecontroleerd via GitHub compare).
- **Geraakte machines:** V912, V353 en LARS (testsysteem V353). Startvolgorde (`Main`) wijzigt voor alle machines.

## 2. Risicoanalyse

| # | Risico | Machine(s) | Functionaliteit | I | K | Score | Hoe testen |
|---|---|---|---|---|---|---|---|
| R1 | Startup wacht op de generator; als die bij No niet "klaar" meldt, start geen enkele machine meer | alle | PLC-start, referentierun | 3 | 1 | 3 | Code: `IsFinished := NOT bEnabled OR …` → laag. Gedekt door T1 (V912 met No); elke develop-run van een andere machine bevestigt het |
| R2 | **G-code gebruikt nu `NewLinearizationPosRequest`, maar bij No komt de lijst uit het TwinCAT-project van de machine, met de oude naam.** Dan vindt `WaitForCapacitiveMeasurement.nc` de variabele niet | V912 | capacitieve meting/kalibratie | 3 | 2 | 6 | In de backup (TwinCAT-project, V.E.-lijst) kijken welke naam erin staat. In simulatie loopt de V912-lijst niet tot deze G-code (stopt bij `ScanProfile.nc`), dus uitvoeren kan alleen op de machine. Vraag aan Andre (open vraag 3) |
| R3 | Machines die `bCncImprovementsEnabled` aan hadden, staan na update op No | V912/LARS (alleen ontwikkeling) | V.E.-lijst | 1 | 2 | 2 | Niet apart; vermelden |
| R4 | Instelling Yes: lijst verkeerd/te groot/niet geaccepteerd → system error + emergency stop bij elke start | V912, V353 | opstarten | 3 | 2 | 6 | T2, T3 |
| R5 | Library-update Motion/Kinematics (hernoemd member) wijzigt geheugenlayout van de globale V.E.-variabelen | V912, V353, LARS | laserprocessen | 2 | 1 | 2 | T2: layoutcontrole slaagt (bLayoutVerified) |

Geen groot risico voor machines zonder de instelling, behalve R2 voor de V912.

## 3. Testplan

### 3.1 Te testen VACAM-versies
- develop-setup van na 2026-12-15 (met merge 30be8a78), usermode-zip erbij. Pad: `\\vasoftware\setups\VACAM\…` (share was op 2026-12-22 niet bereikbaar vanaf de VM).
- Geen baseline nodig: het is een nieuwe functie, geen bugfix. T1 (instelling No) is de regressietest.

### 3.2 VASIM/TwinCAT nodig: Ja
PLC-wijziging, CNC moet draaien (TcCnc). TwinCAT User Mode; de UM-runtime op de VM heeft `Runtimes\bin\TcCnc.tmx`. Of de CNC in UM echt start, blijkt bij de eerste bring-up (bij BT1-2325 lukte dat op de laptop niet).

### 3.3 Te testen configuraties
- V912-backup (welke? open vraag 1).
- V353-backup van Plates (open vraag 2). Zonder V353-backup alleen V912.

### 3.4 Te testen functionaliteit
| Test | Machine | Instelling | Wat |
|---|---|---|---|
| T0 | V912 | - | Naam van de linearization-variabele in het TwinCAT-project van de backup (R2) |
| T1 | V912 | No | Regressie: niets gegenereerd, machine start, referentierun OK |
| T2 | V912 | Yes | Happy flow: bestanden, inhoud, laden, pointer, layoutcontrole, referentierun wacht en loopt |
| T3 | V912 | Yes | Foutpad: ongeldige CNC-map → system error 104 + emergency stop (optioneel, alleen met jouw akkoord) |
| T4 | V353 | No en Yes | Als T1 en T2, met de V353-layout (`Dummy1..N`, eigen `Pulse*`) |

Niet in simulatie: waarden zichtbaar in de HMI channel tree en G-code-toegang via `#MSG` (TC1, testrig), TcUnit-tests en CI-referentiecheck (ontwikkelaar; de PR meldt TcUnit groen).

### 3.5 Verwacht resultaat
| Test | VACAM / bestanden | PLC / TwinCAT-log |
|---|---|---|
| T0 | - | Ofwel `NewLinearizationPosRequest` in de lijst van het project (OK), ofwel nog de lange naam (risico R2 bevestigd) |
| T1 | Geen `VeChannelVariables_Generated.*` in de CNC-map | Generator uitgeschakeld; geen system error 104-109; PLC naar SetConfig; referentierun OK |
| T2 | `.lis` + `.vedat` in de CNC-map; 18 `struct`-blokken (kinderen voor ouders), 4 `CHANNEL`-variabelen, daarna de `GLOBAL`-variabelen; geen naam langer dan 26 tekens; CRLF; laatste regel `Ende`; types REAL64/BOOLEAN/UNS32/SGN32/UNS08 | Generator: genereren → laden → koppelen → configured; layout verified; geen 104-109; referentierun start pas na configured; TwinCAT-log zonder `V.E. list generator`-fout (eenmalige SDA/COM overrun is verwacht) |
| T3 | - | System error 104, emergency stop, log noemt de map |
| T4 | Als T1/T2; globale deel met `Dummy1..N` | Als T1/T2 |

## 4. Stappenplan

> [!info] Eén stappenplan voor V912 en V353 (T4 herhaalt T1/T2 met de V353-backup). Alleen de develop-setup na 2026-12-15 is geschikt.

### A. Voorbereiden
| # | Stap | Verwacht resultaat | Resultaat |
|---|---|---|---|
| A1 | Develop-setup + usermode-zip naar `C:\Temp\Vacam\setups\<versie>\` | Setup lokaal | |
| A2 | V912-backup lokaal uitpakken | Backup lokaal | |
| A3 | T0: V.E.-lijst in het TwinCAT-project van de backup doorzoeken op `NewLinearization` | Naam genoteerd | |
| A4 | Bring-up met plugin (TwinCAT UM + VASIM) | VACAM, VASIM, TwinCAT Run, CNC gestart | |

### B. Tests
| # | Stap | Verwacht resultaat | Resultaat |
|---|---|---|---|
| B1 | T1: instelling staat op No (standaard). CNC-map leeg maken van `*_Generated.*`, starten, Reset, referentierun | Zie 3.5 T1 | |
| B2 | T2: VACAM sluiten, `bAutoConfigCncVariables` = Yes (Machine > V912 > Properties > CNC, Config-gebruiker; anders MC-database), alles herstarten | Instelling Yes | |
| B3 | Bestanden in de CNC-map controleren (inhoud, telling, namen, regeleinden) | Zie 3.5 T2 | |
| B4 | PLC-status generator volgen (`MAIN.fbVeListGenerator`) en TwinCAT-log lezen; referentierun | Zie 3.5 T2 | |
| B5 | T3 (optioneel, na akkoord): CNC-map ongeldig maken, herstarten | System error 104 | |
| B6 | Terugzetten op No, herstarten | Als B1 | |
| B7 | T4: B1-B6 met de V353-backup | Als V912 | |

## 5. Open vragen

1. Welke V912-backup? (Bij BT1-2303/2325 werd er een gebruikt; lokaal staat er geen meer.)
2. Is er een V353-backup (Andre: "vraag Plates")? Zonder V353 test ik alleen de V912.
3. R2: bevat het TwinCAT-project van de V912's in het veld al `NewLinearizationPosRequest`? Zo niet, dan faalt de capacitieve meting met instelling No na deze update. Vraag voor Andre.
4. Develop-setup: `\\vasoftware` is vanaf de VM niet bereikbaar. Kun jij de nieuwste develop-setup (+ usermode-zip) neerzetten, of is de share straks weer bereikbaar?
5. T3 (foutpad) uitvoeren: ja of nee?
