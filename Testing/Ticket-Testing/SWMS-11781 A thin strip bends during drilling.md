---
type: ticket-testplan
jira: SWMS-11781
title: "A thin strip bends during drilling"
machine: [V623]
fixed_version: 4.35 (develop)
tester: Herbert Nijkamp
created: 2026-12-23
status: getest
tags: [testplan, swms]
---

# SWMS-11781 A thin strip bends during drilling

## 1. Analyse van de ticket

**Probleem** (Jira-beschrijving, Michiel Veldman)
- Bij grote gaten vooraan in dunne strip (5-6 mm) buigt de strip door de boorkrachten.
- De support bearing van de outfeed clamp steekt 13 mm voorbij de horizontale rol. De clamp staat bij prepositioning op materiaalbreedte + 13 mm. Met de tolerantie van de HC-as (±4 mm) geeft de outfeed clamp dan vaak geen steun.
- Oorzaak: één service property `MaterialClampingSystem.OpenDistanceHorizontalClamp` (13 mm) voor zowel de infeed als de outfeed clamp (analyse Sergei, bijlage `SWMS-11781_claude-analysis.md`).
- Verzoek 1: de property splitsen. Infeed blijft 13 mm, outfeed 8 mm.
- Verzoek 2: de datum line clamp van de outfeed tijdens prepositioning naar de datum line sturen in plaats van naar rust.

**Oplossing**

| Repo | PR | Merged | Wijziging |
|---|---|---|---|
| Voortman.TcLib.MaterialHandling | #102 (0.275.0) | 21-12-2026 | `FB_MaterialClampingSystem`: `fOpenDistanceHorizontalClamp` vervangen door `fOpenDistanceHorizontalClampInfeed` en `...Outfeed`; `Update` geeft elke clamp zijn eigen waarde |
| vacam-twincat | #24257 (`3332083`) | 22-12-2026 | Properties `OpenDistanceHorizontalClampInfeed` (default 13) en `...Outfeed` (default 8) in `MaterialClampingSystemContainer.cs`; branch script; V623 front drill unit Z-grens met de outfeed-waarde (`V623FrontUnit.cs`); library pin 0.271.0 → 0.275.0 |

- Branch script (`MC_BranchScript.sql`, blok SWMS-11781): de opgeslagen oude waarde gaat naar de **infeed**, de outfeed krijgt de default **8 mm**, de oude rij wordt verwijderd.
- Verzoek 2: niet aangepast. Floris vond geen bewijs dat het gebeurt, besproken met Michiel (Jira-commentaar 23-12).

**Versie(s)**
- Alleen develop (4.35). Geen fix op een onderhoudslijn (Jira-commentaar Floris: "available from 4.35").
- Laatste develop-setup bij de test: `4.35.0-develop.2612231102` (na de merge van 22-12 11:19 UTC).

**Geraakte machines**
- Alleen de V623. De MaterialClampingSystem bestaat alleen in `V623MachineDefinitionFactory` / `V623MaterialClampingSystem.cs`.
- De property `MeasureUnit.OpenDistanceHorizontalClamp` van andere machines (`MeasureRollers.cs`, `CollisionWithHorizontalClamps.cs`) is een andere property en is niet gewijzigd.

**Let op: gripper-ruimte bij de outfeed clamp**
- De ticket zegt: de outfeed mag de 8 mm niet gebruiken als ruimte voor de gripper.
- Sergei's analyse adviseerde splitsen op doel (materiaal / gripper). De PR splitst alleen op plaats (infeed / outfeed).
- In de library gebruikt de outfeed clamp zijn eigen waarde ook voor de gripper:
  - `FB_MeasureRollUnit.PrepareClampsForMovingOperation` (regel 1321): gripper in de clamp → `fTargetPositionOpenForClaimedArea + fOpenDistanceHorizontalClamp`.
  - Aangeroepen op de outfeed in `FB_MCS_PrepareClampsForOperation` (regels 134-141), bij een operatie met X-beweging.
  - De library-PR noemt dit zelf: "on the outfeed it now uses the outfeed value".
- Gevolg: de ruimte tussen gripper en outfeed clamp gaat van 13 naar 8 mm. Met ±4 mm astolerantie blijft er ongeveer 4 mm over (aanname, op basis van de toleranties uit de ticket).
- In `DetermineClampAction` gaat de outfeed clamp wel helemaal open als de gripper de clamp in rijdt (regels 567-568 en 584-585). Daar klopt de aanname van de ticket.

## 2. Risicoanalyse

| # | Risico | Machine(s) | Functionaliteit | I | K | Score | Hoe testen |
|---|---|---|---|---|---|---|---|
| R1 | Gripper-ruimte bij de outfeed clamp kleiner (13 → 8 mm) bij een operatie met X-beweging | V623 | `PrepareClampsForMovingOperation` outfeed | 3 | 2 | 6 | Strip met slot aan het eind; doelpositie outfeed HC lezen: gripperbreedte + 8 (develop) tegen + 13 (4.34) |
| R2 | Branch script: oude waarde niet of verkeerd overgezet | V623 | MC-database upgrade | 2 | 2 | 4 | `PropertyValues` na upgrade: infeed = oude waarde, outfeed 8, oude rij weg |
| R3 | Verkeerde waarde naar de PLC (symbool hernoemd); clamp op breedte + 0 | V623 | VACAM → PLC | 3 | 1 | 3 | PLC lezen na start: `fOpenDistanceHorizontalClampInfeed` 13, `...Outfeed` 8 |
| R4 | Outfeed 8 mm terwijl de klant bewust een grotere waarde had | V623 | Instelling na update | 2 | 2 | 4 | Uitleg in release notes; zie open vraag 2 |
| R5 | Front drill unit Z-grens kleiner bij open outfeed clamp | V623 | Boren vooraan met front unit | 3 | 1 | 3 | Gat vooraan met front unit: lijst wordt gemaakt, geen botsingsmelding |
| R6 | Outfeed-waarde moet groter zijn dan de start distance van de as; geen controle in VACAM of PLC | V623 | Configuratie | 2 | 1 | 2 | Backup: start distance HcOutfeed = 4 mm (analyse Sergei); alleen vastleggen |
| R7 | MaterialHandling 0.272-0.274 brengt ook wijzigingen van andere tickets mee | V623 | Klemmen algemeen | 2 | 1 | 2 | Gaat mee in de productierun; niet apart testen |

Niet te testen in simulatie: het doorbuigen van de strip en de echte astolerantie. VASIM rijdt de as exact naar het doel.

## 3. Testplan

### 3.1 Te testen VACAM-versies

| Versie | Setup | Doel |
|---|---|---|
| 4.34.0-RC.2612180937 (zonder fix) | lokaal `C:\Temp\Vacam\4.34.0-RC.2612180937` | Baseline: beide clamps 13 mm |
| 4.35.0-develop.2612231102 (met fix) | `\\vasoftware\setups\VACAM\Vacam-develop\VACAMSetup-4.35.0-develop.2612231102.msi` + `-usermode.zip`, lokaal `C:\Temp\Vacam\setups\4.35.0-develop.2612231102` | Fix (2612231055 was al vervangen op de share) |

### 3.2 VASIM/TwinCAT nodig: Ja
- De wijziging zit in de PLC (library) en in de property die VACAM naar de PLC schrijft.
- TwinCAT UM-runtime met VASIM.

### 3.3 Te testen configuraties

| Machine | Backup | Opmerking |
|---|---|---|
| V623, 20240084 (EeStairs) | `20240084_V623_260416_095205.zip` uit Jira, lokaal `C:\Temp\Customers\_jira\SWMS-11781\` | VACAM 4.28.37; `OpenDistanceHorizontalClamp` = 13; strip 49,25 mm breed in de PLC-dump |

Aanname: net als bij SWMS-12009 kan de TwinCAT-configuratie een C++ Collision Model-versie vragen die niet in de setup zit. Dan in de lokale kopie de versie van de setup zetten.

### 3.4 Te testen functionaliteit

| # | Functie | Risico |
|---|---|---|
| T1 | Upgrade 4.28 → 4.35: properties in de MC-database en in het Machine-scherm | R2 |
| T2 | Waarden in de PLC na start | R3 |
| T3 | Prepositioning bij gaten vooraan in dunne strip: outfeed op breedte + 8, infeed op breedte + 13 | Ticket |
| T4 | Operatie met X-beweging (slot) aan het eind van de strip: gripper-ruimte outfeed clamp | R1 |
| T5 | Outfeed-waarde wijzigen (bijv. 10 mm) in het Machine-scherm: komt in de PLC en in de doelpositie | Ticket |
| T6 | Baseline 4.34: T3 en T4 met dezelfde strip, beide clamps + 13 | Vergelijking |

### 3.5 Verwacht resultaat

| # | Verwacht |
|---|---|
| T1 | `PropertyValues` ClassID 1011: `OpenDistanceHorizontalClampInfeed` = 13, geen rij of default 8 voor `...Outfeed`, geen `OpenDistanceHorizontalClamp`. Machine-scherm, Material clamping system: twee velden, 13 en 8 mm |
| T2 | PLC: `fOpenDistanceHorizontalClampInfeed` 13, `fOpenDistanceHorizontalClampOutfeed` 8; per clamp `fOpenDistanceHorizontalClamp` infeed 13, outfeed 8 |
| T3 | Outfeed `fTargetPositionHorizontalClamp` = materiaalbreedte + 8; infeed = breedte + 13; productie zonder clampfouten |
| T4 | Met gripper in de outfeed clamp: doel outfeed = `fTargetPositionOpenForClaimedArea` + 8 (4.34: + 13). Geen botsing of fout in simulatie. Uitkomst gaat als bevinding naar de developer, want de ticket vraagt hier 13 mm |
| T5 | PLC en doelpositie volgen de nieuwe waarde zonder herstart |
| T6 | Beide clamps breedte + 13 en gripperbreedte + 13 |

## 4. Stappenplan

> [!info] Versies en backups
> Eén backup. Stappen B (baseline 4.34) en C (develop) zijn gelijk, behalve T1 en T5 die alleen op develop draaien. Baseline eerst, zodat de backup-databases daarna door develop upgraden. De restore voor develop is een nieuwe restore van dezelfde backup.

### A. Voorbereiding

| # | Stap | Verwacht resultaat | Resultaat |
|---|---|---|---|
| A1 | Develop-MSI en `-usermode.zip` van de share lokaal kopiëren naar `C:\Temp\Vacam\setups\` | Bestanden lokaal | ✅ Build 2612231055 was al vervangen op de share; gebruikt: **4.35.0-develop.2612231102** (na de merge van 22-12) |
| A2 | Backup lokaal (al gedownload); MC-database van de backup lezen: `OpenDistanceHorizontalClamp`, start distance HcOutfeed | 13 mm; 4 mm | ✅ ClassID 1011 = 13,0 mm. Start distance niet gelezen, 4 mm volgens de analyse van Sergei |
| A3 | Strip-product maken: FL 50x5 (of de strip uit de backup-buffer), lengte ±1500 mm, groot gat (Ø22) op X=40, nog een gat op X=150, slot (sparing met X-lengte) op 100 mm voor het eind | Buffer item klaar, VASIM-staaf op Y=0 | ⚠️ Strip uit de backup gebruikt: buffer item 18964, **B50*5**, 6072 mm, 61 stukjes van ±52 mm met elk een gat (Y=25) en een zaagsnede. Dit is de echte klantproductie. Geen slot gemaakt, zie B4/C5 |

### B. Baseline 4.34 (zonder fix)

| # | Stap | Verwacht resultaat | Resultaat |
|---|---|---|---|
| B1 | `bring-up.ps1` met de backup en setup 4.34.0-RC.2612180937, VASIM | VACAM 4.34 op de V623, TwinCAT Run | ✅ Na één aanpassing: TwinCAT bleef eerst in Config. De backup vraagt C++ Collision Model 4.3.0.0, waarvan alleen kernel-builds bestaan. In de lokale kopie op 4.7.0.0 gezet (origineel: `CurrentConfig.tszip.orig`), net als bij SWMS-12009. TcCOMUpdater-melding weggeklikt (Herbert) |
| B2 | PLC lezen: open distance per clamp | Infeed 13, outfeed 13 | ✅ `MaterialClampingSystem.fOpenDistanceHorizontalClamp` 13; `MeasureRollUnit[0]` (infeed) 13, `MeasureRollUnit[1]` (outfeed) 13 |
| B3 | Reset, reference run, strip produceren; doelposities infeed en outfeed HC loggen tijdens prepositioning (gaten vooraan) | Beide breedte + 13 | ✅ Breedte 50; doel infeed **63**, outfeed **63**. 60 gaten geproduceerd, elke keer prepositioning (`eStateHorizontalClamp` 11) op hetzelfde doel, geen clampfouten |
| B4 | Doorloggen tot de slot aan het eind | Outfeed gripperbreedte + 13 | ⏭️ Niet uitvoerbaar: de lijst heeft geen operatie met X-beweging en geen "prepare clamps"-command; `MaterialClampingSystem.eState` 103-106 kwam nooit voor. Gripperbreedte (`fTargetPositionOpenForClaimedArea`) = 95,2 |
| B5 | Afsluiten (`shut-down.ps1`) | VACAM, VASIM dicht, TwinCAT Config | ✅ Na Stop in VASIM; VACAM had meer tijd nodig dan het script wachtte, tweede keer OK |

### C. Develop 4.35 (met fix)

| # | Stap | Verwacht resultaat | Resultaat |
|---|---|---|---|
| C1 | Nieuwe restore van de backup met setup 4.35.0-develop.2612231102, VASIM | VACAM upgradet 4.28 → 4.35; TwinCAT Run | ✅ `-Rebuild`; MC-database 990 → 997; TwinCAT Run; VACAM PID 13248 |
| C2 | T1: `PropertyValues` ClassID 1011 lezen; Machine-scherm, Material clamping system bekijken | Infeed 13, outfeed 8, oude property weg | ✅ `OpenDistanceHorizontalClampInfeed` = 13,0; geen rij voor de outfeed (default); `OpenDistanceHorizontalClamp` weg. Na het afsluiten slaat VACAM de outfeed op als 8,0. Machine-scherm niet bekeken (database en PLC wel) |
| C3 | T2: PLC lezen | `...Infeed` 13, `...Outfeed` 8 | ✅ Infeed 13, outfeed 8; `MeasureRollUnit[0]` 13, `MeasureRollUnit[1]` **8**; het oude symbool bestaat niet meer (ADS 1808) |
| C4 | T3: Reset, reference run, dezelfde strip; doelposities loggen bij de gaten vooraan | Outfeed breedte + 8, infeed breedte + 13 | ✅ Doel infeed **63**, outfeed **58** (50 + 8). 48 gaten geproduceerd, steeds prepositioning op dit doel, geen clampfouten of meldingen |
| C5 | T4: doorloggen tot de slot aan het eind | Outfeed gripperbreedte + 8; geen fout | ⏭️ Niet uitvoerbaar, zelfde reden als B4. R1 blijft open, zie bevinding 1 |
| C6 | T5: outfeed op 10 mm in het Machine-scherm, opslaan; PLC lezen; opnieuw prepositioning | PLC 10; doel breedte + 10 | ✅ met afwijking: waarde in de MC-database gezet (VACAM dicht) en VACAM opnieuw gestart, niet via het Machine-scherm. PLC outfeed **10**, infeed 13; doel outfeed **60**, infeed 63. "Zonder herstart" niet getest |
| C7 | Outfeed terug op 8 mm; afsluiten | Alles dicht, TwinCAT Config | ✅ Waarde weer 8,0; VACAM, VASIM dicht, TwinCAT Config |

## 6. Resultaten

### 6.1 Overzicht

| Test | 4.34 RC (zonder fix) | Develop 4.35 (met fix) | Oordeel |
|---|---|---|---|
| T1 upgrade MC-database | n.v.t. | Infeed 13 (oude waarde), outfeed 8, oude property weg | ✅ |
| T2 PLC-waarden | Infeed 13, outfeed 13 | Infeed 13, outfeed 8 | ✅ |
| T3 prepositioning strip 50 mm | Infeed 63, outfeed 63 | Infeed 63, outfeed **58** | ✅ |
| T4 gripper in outfeed clamp (R1) | Niet bereikt | Niet bereikt | ⏭️ |
| T5 outfeed 10 mm | n.v.t. | PLC 10, doel 60 | ✅ (na herstart) |

### 6.2 Bevindingen

1. **R1 niet aangetoond, wel in de code.** De gripper-ruimte bij de outfeed is alleen te raken met een operatie met X-beweging (`PrepareClampsForMovingOperation`, state 103/104). De klantproductie (gaten en zaagsneden) heeft die niet. De V623 kan wel frezen (`ToolPathMillingDrillUnitV2CommandCreator`) en heeft een bottom marking unit. Bij zulke operaties wordt de ruimte gripperbreedte + 8 in plaats van + 13. Dat is een code-analyse, geen test. Vraag 1 blijft voor Floris.
2. **Verzoek van de ticket werkt.** Met de fix staat de outfeed clamp bij een strip van 50 mm op 58 in plaats van 63, de infeed blijft 63. Of de bearing de strip nu echt steunt, hangt af van de astolerantie op de machine (vraag 3).
3. **Upgrade neemt de klantwaarde over voor de infeed**, de outfeed krijgt 8 (branch script). Een klant met een andere oude waarde krijgt ook 8 op de outfeed (vraag 2).
4. **Observatie, niet van deze ticket:** na de upgrade naar develop is ook de rij `OpenDistanceHorizontalClamp` van ClassID 12 (MeasureUnit, 10 mm) uit de MC-database verdwenen. Het branch script raakt alleen ClassID 1011. In de PLC is `MeasureUnit.fOpenDistanceHorizontalClamp` 0 en de V623 gebruikt hem niet (analyse Sergei), dus geen gevolg voor deze machine. Niet uitgezocht welk script of welke VACAM-actie hem verwijdert.
5. **Simulatie:** de backup vraagt C++ Collision Model 4.3.0.0 zonder user mode-build; lokaal op 4.7.0.0 gezet. De TcCOMUpdater-melding kwam bij elke bring-up en moest met de hand worden weggeklikt.

### 6.3 Conclusie

Verzoek 1 werkt op develop 4.35.0-develop.2612231102: infeed en outfeed hebben elk een eigen open distance, de upgrade neemt de oude waarde over voor de infeed, de outfeed staat standaard op 8 mm en de clamp prepositioneert daarop (58 in plaats van 63 bij 50 mm strip). Een andere waarde komt in de PLC en in de doelpositie. Open: R1, de kleinere gripper-ruimte bij de outfeed bij operaties met X-beweging. Die is niet getest omdat de klantproductie zulke operaties niet heeft; dit moet de developer bevestigen of oplossen voordat de ticket dicht kan.

## 7. Open vragen

1. **Gripper-ruimte (R1):** de ticket vraagt dat de outfeed de 8 mm niet als gripper-ruimte gebruikt. De PR doet dat bij operaties met X-beweging wel. Is dat besproken met Michiel, of moet er een aparte gripper-marge komen (advies uit Sergei's analyse)? Vraag voor Floris.
2. **Klanten met een andere waarde (R4):** het branch script zet de outfeed altijd op 8 mm, ook als de klant de oude waarde bewust hoger had gezet. Is dat de bedoeling?
3. **Astolerantie:** Sergei's analyse zag de outfeed-as 8,25 mm naast het doel staan (70,5 tegen 62,25). Is dat op de machine nagemeten? In simulatie is dit niet te testen.
4. **Operatie met X-beweging op de V623:** welke operaties geven op deze machine X-beweging (slot, markering)? Antwoord uit de test: de klantproductie (gaten, zaagsneden) heeft geen. De V623 kan frezen (`ToolPathMillingDrillUnitV2CommandCreator`) en heeft een bottom marking unit; welke daarvan `PrepareClampsForMovingOperation` oproept, is niet getest.
