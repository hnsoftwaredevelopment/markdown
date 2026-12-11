# SWMS-11752 Photocell coverage check after carry up - testrapport

- **Datum:** 2026-12-03 en 2026-12-04
- **Versie:** VACAM 4.11.37-alpha.15062 (fix PR #23388), ini `[Properties] CheckPhotocellCoverage=true`, property *Check photocell coverage after carry up* op de Infeed = True
- **Machine:** V633 Societe Rozier (20230021), backup `20230021_V633_260912_101142`
- **Omgeving:** simulatie, TwinCAT 4026 user mode + VASIM rc
- **Functioneel document:** [Photocell coverage check after carry up](https://voortman.atlassian.net/wiki/spaces/BTD/pages/2282029130)
- **Bewijs:** `C:\Temp\Customers\_jira\SWMS-11752\` (watch8.log, force3/4.log, pulse2/3.log, VACAM-log `Log 2026-12-04 11-28-08.log`)

## Resultaat

| Test | Resultaat |
|---|---|
| 1. Normale carry-up | Geslaagd |
| 2. Onderbroken carry-up (scheef / gat) | Geslaagd |
| 3. Uitweg via reset infeed in de OP-view | Niet geslaagd zoals beschreven |
| 4. Early infeed | Niet uitgevoerd; wel een vals positief gevonden |

### 1. Normale carry-up

Balk HE160A 14100 mm na carry-up recht op de rollen, voorkant X -5300: PC 1 t/m 3 bedekt, PC 4 vrij. Bij *take material* (12:09:58) wist de PLC de aanvraag (`bRequestPhotocellCoverageCheck` naar False), geen -1279; de truck pakte en mat de balk. Na het opheffen van alle forceringen nogmaals bevestigd (13:21:48).

### 2. Onderbroken carry-up

- **Alleen PC 1 bedekt** (PC 2 t/m 5 uit geforceerd): -1279 (12:29:56 en 12:30:15). De truck bewoog niet (MU state blijft 1). Ruimte volgens de check: -5150 - (-12400) = 7250 < 14100.
- **Gat** (PC 1 en 3 aan, PC 2 uit): eerst de bestaande -1275 *Not all photocells operated by material* (12:25:39); de nieuwe check kwam daar niet aan de beurt. Ook dan bewoog de truck niet.

### 3. Uitweg

Het document zegt: *reset the infeed transport from the OP-view and restart*.

- De OP-view van de infeed heeft op deze machine geen resetknop. In de VACAM-code zit een transport-reset (*Reset carry of transport*) alleen in de Carry off-functie van de outfeed.
- Stop production (automatic cancel) wist de aanvraag niet: om 13:10 nog `bRequestPhotocellCoverageCheck=True`, en elke start gaf weer -1279.
- De balk recht leggen en opnieuw starten werkt wel (zie test 1).
- Gevolg: bij een vuile of defecte photocell (operatoractie 3 in het document) zit de operator vast.

### 4. Early infeed: vals positief

Een rechte balk van 14100 mm met de voorkant voorbij de laatste infeedrol (VASIM X -2952; PC 1 en 2 bedekt, PC 3 vrij) gaf -1279 (12:04 en 12:06, drie keer). Bij een bedekte PC 1 rekent de check vanaf de laatste rol (-5150) in plaats van vanaf de voorkant van de balk: -5150 - (-17210) = 12060 < 14100. Bij early infeed of een gedeeltelijk ingevoerde balk kan dit een rechte balk blokkeren. Een aparte run met early infeed is niet gedaan.

## Overige bevindingen

- **Upgrade-probleem Rozier:** in 4.11.36 en hoger stopt de machine met Saw 108 / PLC 101 (PLC in Error) zolang de HydraulicGeneratorSaw geen `TooLowOilLevel`-referentie heeft. Voor de test toegevoegd: Object 802 `TooLowOilLevel` (DI 271) en PropertyValues 7589 (ClassID 10, ObjectID 2) = 0x02000F01. Rozier draait nu 4.11.34.5 en krijgt dit bij een upgrade.
- **VACAM-buffer na een mislukte zoekactie:** na -3503 meldt VACAM de balk af (*Deselecting 1 beams*) en zet hem bij de start van de volgende lijst op de datumlijn zonder carry-up; de truck tast dan in het leeg (-1219). Een BufferItemLock-regel of Buffer > Refresh herstelde dat niet, een herstart van VACAM wel. Het is niet onderzocht of dit ook buiten de simulatie gebeurt.

## Beperkingen van de simulatie

- VASIM heeft geen aanslag op de datumlijn: de meenemers duwen de balk door, wat "Material is too narrow" (-3516) gaf.
- De balk verdween een keer vanzelf van de rollen in VASIM (12:25:57).
- De photocells van de feeder truck worden wel door VASIM gesimuleerd zolang er een balk op de rollen ligt. Scheef en gat zijn met forceringen (`bForce`/`bForceValue`) nagebootst; `Input.bInput` toont dan de VASIM-waarde, `bActualValue` de geforceerde.
- De zoekactie vond de balk niet toen hij niet in VASIM lag; met een geforceerde DI 206 (ChainRidge) wel.

## Learnings

- **VASIM X is de voorkant van de balk** (de balk loopt van X - lengte tot X); VACAM toont een andere X voor dezelfde balk.
- **Een forcering blijft staan** na het herstarten van VACAM: hef ze op het eind op (`bForce` False), anders lijkt een photocell door VASIM te komen.
- **`powershell -File` met `-Inputs 196,195`** geeft één tekst door; een script met een lijst van ingangen moet een tekst splitsen.
- **CollectResetButton DI 224** reset de infeed-deur (E33-101) na een herstart.
- **produce.ps1 stopt** op dialogen die het niet kent: de clamp-waarschuwing (short piece remover) en de Config-code-dialoog van de gebruiker.
- **De Config- en Service-code** hangen af van de datum: bereken ze voor de dag zelf.
