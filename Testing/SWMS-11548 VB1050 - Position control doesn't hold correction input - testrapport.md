# SWMS-11548 VB1050 - Position control doesn't hold correction input - testrapport

- **Datum:** 2026-12-15 (hertest; de eerste poging op 2026-12-14 in de VM liep vast, zie Jira-comment van die dag)
- **Versie:** VACAM 4.11.36.8 (setup `VACAMSetup-4.11.36.8.msi`, bevat PR #21238 en #22267)
- **Machine:** VB1050 T W F Holdings Limited (20230178), back-up `20230178_V100_260826_152635` (VACAM 4.11.34.5; lijn met V631 20230177 en V807MK2 20230174)
- **Omgeving:** laptop, simulatie, TwinCAT 4026 user mode + VASIM rc
- **Batch:** 8575, UC203x203x52, staaf 17525 mm (buffer-item 47175), producten C21 (7720,9 mm) en C15 (9580,0 mm)
- **Bewijs:** `C:\Temp\Customers\_jira\SWMS-11548\evidence-2026-12-15\` (VACAM-log `Log 2026-12-15 14-46-31.log` en de OperationList-csv's van 16:03 tot 16:38)

## Resultaat

| Test | Resultaat |
|---|---|
| 1. Correctie +10 mm bij de eerste positiecontrole wordt meegenomen naar de volgende snedes van hetzelfde stuk | Geslaagd |
| 2. Na Stop tijdens de X-beweging, Redo en herstart blijft de correctie staan en wordt de beweging uitgevoerd | Geslaagd |
| 3. Twee correcties achter elkaar (zoals de operator bij de klant: 50 mm en daarna 1,5 mm) | Niet getest |

### 1. Correctie meenemen

Bij de positiecontrole van de clear cut (truck X -9802,026) is 10 ingevuld. Log 16:06:50: *Manual saw position correction of 10 entered on piece 208756.*

| Rij (lijst 16:06:50) | Wat | Vóór | Na |
|---|---|---|---|
| 7 | Truck X, zelfde snede opnieuw | -9802,026 | -9792,026 |
| 14 | Truck X naar de volgende snede | -2335 | -2325 ("-2335.0 mm + 10.0 mm") |
| 17/19/20/21 | Truck X, klemmen, positiecontrole en zagen tweede snede | -219,6973 | -209,6973 ("-219.7 mm + 10.0 mm") |

De tweede positiecontrole op -9792 is met 0 bevestigd.

### 2. Stop, Redo, herstart

- Om 16:10:01 is tijdens rij 14 (truck van -9792 naar -2325) Stop gedrukt bij X -8061. Rij 14: ReturnCode -16 *Stop button pressed!* De truck stond stil op -6799.
- Rij 14 op Redo gezet (log 16:15:02 *SetRedo Row: 14*), Reset, en Start ingedrukt gehouden.
- Geen nieuwe -16. De PLC nam het commando aan: `NcAxis[1].fTargetPosition = -2325`, stopvlag 0, `nErrorID` 0.
- De lijst na de herstart (16:15:21) heeft nog -2325 en -209,6973.
- De truck reed tot -4537 en bleef daar staan. Oorzaak: zie *Waar we tegenaan liepen*, punt 4. Dat staat los van de fix.
- Nadat de blokkade was opgeheven, reed de truck door naar **-209,7** (16:37:49, tweede positiecontrole). Die is met 0 bevestigd, en de lijst liep af (16:41:32 Idle).

### Opmerking voor de ontwikkelaar

Bij het invoeren van de +10 logde VACAM (16:06:50):

> WARN: No command found with PrerequisiteTwincatCommandIndex 5; falling back to raw list-position lookup, which may resolve to a stale command.

Het resultaat klopte, maar dit pad zit in de nieuwe code en waarschuwt zelf dat het een verkeerd commando kan pakken.

## Waar we tegenaan liepen en hoe we het omzeilden

1. **XAE-crash bij de bring-up (alleen laptop).** Het tsproj uit de back-up heeft een TmcPath dat buiten de map klimt (`..\..\..\..\Users\a.nonymous\Downloads\MachineControl_PLC.tmc`). TwinCAT wil daar een bootmap maken en crasht zonder adminrechten. *Omzeild:* het TmcPath teruggebracht tot de bestandsnaam en de simulatieconfiguratie in de cache gezet.
2. **Get Material vond geen materiaal.** De bring-up zette in VASIM een staaf uit een buffer van de V807MK2 (item 47150, ander profiel), niet uit de VB1050-infeed. *Omzeild:* een eigen materiaalbestand voor item 47175 (UC203x203x52, 17525 mm).
3. **-1250 *Photo cell length measurement is still active* en -1251 *did not detect material*.** Volgens buffer-item 47175 in de back-up ligt de voorkant van de staaf op ongeveer +5100, voorbij de lengtemeet-fotocel (`MeasureUnit.fXOffsetPCLengthMeasure` = -2063,7). Rij 4 (*Position gripper clamp and take material*) trekt de staaf altijd terug naar die positie. Een staaf die de klem vasthoudt, kan in VASIM niet verplaatst worden; hij springt terug. *Omzeild:* de truck met dichte klem handmatig naar X -21525 gereden (voorkant ongeveer -4000), rij 4 op Done en alleen rij 5 (*Measure material length*) op Redo. Meting om 16:04:12: 17525,92 mm (theoretisch 17580,23 mm). De lengtemeting stond aan, zoals bij de klant.
4. **De truck bleef na de herstart op X -4537 staan (geen foutmelding).** VACAM had bij de herstart (16:15:20) het afgezaagde stuk C21 als buffer-item 47181 op de infeed van de V807MK2 gezet (buffer 6, X -12585,4). Daardoor hield de PLC de uitvoer bezet: `ConveyorOutfeed.fXTransportLimit` = 5755, `NcAxis[1].CalculatedMaximum` = -4537 (voorkant van de reststaaf op 5255, dus 500 mm afstand). Het stuk in VASIM verwijderen hielp niet. *Omzeild:* als Config-gebruiker het buffer-item verschoven (naar buffer 2). Daarna kwam de grens vrij en reed de truck door. Waarschijnlijk is dit gisteren in de VM ook het "hangen" na de herstart geweest.
5. **-16 na de herstart (VM, 2026-12-14).** Reset wist de stopvlag niet. *Omzeild:* Reset en daarna Start ingedrukt houden. Daarna gaf het opnieuw uitgevoerde commando geen -16.
6. **Batch per ongeluk geannuleerd.** Na mijn instructie "Stop production met Remove material" werd batch 8575 status 9 en verdween het buffer-item. *Omzeild:* de VACAM-database teruggezet uit de back-up en de PD-database leeg opnieuw aangemaakt. Bij het opstarten de vraag *old products … delete them?* met No beantwoord.

## Conclusie

De fix doet wat de ticket vraagt voor één correctie: de +10 mm gaat mee naar de volgende snedes van hetzelfde stuk, ook na Stop, Redo en herstart. De vastlopers van gisteren kwamen uit de simulatie en de gegevens van de back-up (fotocel, uitvoer bezet, stopvlag), niet uit de fix. Nog open: het scenario van de klant met twee correcties achter elkaar, en de waarschuwing over de *raw list-position lookup*.

## Concept Jira-comment (Engels)

```text
Retest 2026-12-15 on VACAM 4.11.36.8 (PR #21238 + #22267), backup 20230178_V100_260826_152635, simulation (TwinCAT user mode + VASIM rc), length measurement enabled.

Result
1. Correction carried over to the next cuts: PASSED
   +10 mm entered at the position control of the clear cut (truck X -9802.026). Log: "Manual saw position correction of 10 entered on piece 208756."
   - Same cut repositioned: -9802.026 -> -9792.026
   - Move to next cut: -2335 -> -2325 ("-2335.0 mm + 10.0 mm")
   - Second cut (clamp, position control, sawing): -219.6973 -> -209.6973 ("-219.7 mm + 10.0 mm")
2. Stop during the X move, Redo, restart: PASSED
   - Stop pressed while the truck moved to -2325 (row 14 -> ReturnCode -16 "Stop button pressed!").
   - Row 14 set to Redo, Reset, Start held. No new -16: the PLC accepted the move (target -2325).
   - The list after the restart still had -2325 and -209.6973.
   - The truck reached -209.7 at the second position control, and the list finished.
3. Two corrections in a row (50 mm + 1.5 mm, as the operator did at the customer): NOT TESTED.

For the developer: when the +10 was entered, VACAM logged
"WARN: No command found with PrerequisiteTwincatCommandIndex 5; falling back to raw list-position lookup, which may resolve to a stale command."
The result was correct here, but this fallback is in the new code and warns it may pick the wrong command.

What blocked us (yesterday in the VM and today) and how we got around it. None of it is caused by the fix.
1. -16 after restart (VM, 2026-12-14): Reset does not clear the stop flag. Workaround: Reset, then hold Start. After that the redone command ran without -16.
2. -1250 "Photo cell length measurement is still active" / -1251: buffer item 47175 in the backup puts the bar front at about +5100, past the length-measure photocell (fXOffsetPCLengthMeasure = -2063.7). Row 4 "Position gripper clamp and take material" always pulls the bar back to that position, and a bar held by the clamp cannot be moved in VASIM. Workaround: moved the truck manually with the clamp closed to X -21525 (bar front about -4000), set row 4 to Done and only row 5 "Measure material length" to Redo. Measured 17525.92 mm (theoretical 17580.23 mm).
3. Truck stopped at X -4537 after the restart, without an error: on the restart VACAM put the cut-off piece C21 as buffer item 47181 on the V807MK2 infeed (buffer 6, X -12585.4). The PLC then kept the outfeed occupied (ConveyorOutfeed.fXTransportLimit = 5755, truck CalculatedMaximum = -4537, 500 mm before it). Removing the piece in VASIM alone did not help. Workaround: as Config user, moved that buffer item away in VACAM. The limit cleared and the truck continued. This is probably the "hang" we saw yesterday in the VM.
4. Simulation setup only: VASIM got a bar from a V807MK2 buffer instead of the VB1050 infeed (replaced it with a bar for item 47175), and on the laptop the TwinCAT build crashed on a TmcPath pointing outside the project folder (shortened it to the file name).

Evidence (VACAM log and operation lists) is available on request.
```

## Learnings

- **Plugin (vacam-simulation), terugbrengen via een PR:**
  - TmcPath ook relatief inkorten wanneer het met `..` buiten de projectmap klimt, niet alleen bij een absoluut pad.
  - `simulation-material-from-buffer` moet bij een back-up met meerdere machines de infeed-buffer van de primaire machine kiezen.
  - VB1050-feiten: X = `NcAxis[1]`, lengtemeet-fotocel -2063,7, een gegrepen staaf volgt de truck in VASIM, -1250/-1251, en de uitvoer-grens via `Conveyor[2].fXTransportLimit` en het buffer-item van de volgende machine.
  - `operator-warning` herkent de Yes/No-vraag *old products … delete them?* niet; het antwoord is No.
  - Een instructie aan de gebruiker mag nooit *Remove material* bevatten tijdens een lopende batch.
- **Testen:** in een productielijn zet VACAM afgezaagde stukken in de buffer van de volgende machine. Stukken die je alleen in VASIM verwijdert, blokkeren dan de uitvoer.
