Ticket: [BT1-2291](https://voortman.atlassian.net/browse/BT1-2291) · status In Test · fix door Vincent Veluwenkamp

## Probleem en fix

Na het detecteren van het materiaal door de fotocellen zet de PLC de velocity generator van de transportgroep op een nieuwe positie. Als PLC, VACAM en VASIM opnieuw gestart worden zonder de VACAM Launcher, geeft de velocity generator soms een grote negatieve waarde. VASIM rekende daarmee de verplaatste millimeters uit en zette de balk op een veel te hoge X ("teleport").

Fix (VASIM, `ConveyorSimulator.cs`, commit `797f28f9`, PR #538, gemerged in `rc` op 2026-11-10 09:26 als `7be053a7`): VASIM rekent de verplaatsing alleen uit als de nieuwe positie past bij de bewegingsrichting. Dezelfde controle bestond al voor conveyors met een encoder.

## Opzet

- Backup uit het ticket: `20250031_V631_260526_104013.zip`.
- TwinCAT in kernel mode via de VACAM Launcher RC (de user mode runtime laadt op deze laptop geen NC-drivers, zie BT1-2325).
- Reproductie volgens Vincent: na de start via de Launcher de PLC, VACAM en VASIM opnieuw starten zonder de Launcher.
- Baseline: VASIM rc 2026.11.6.373 (zonder fix).
- Materiaal na de referentierun opnieuw zetten: tijdens de referentierun schuift VASIM de balk naar Y ~1007 (van de rollen af), waarna de infeed een time-out geeft op de fotocel. Zet de balk in VASIM terug op Y 0. Let op: Material > Open material file voegt een balk toe; verwijder daarna de oude rij.
- Fix: VASIM gebouwd uit `rc` op `7be053a7`, `C:\Git\Vasim-BT1-2291\VASIM\bin\Debug\VASIM.exe`.

## Handmatige stappen

Voorbereiding (saw-route terughalen):
1. Sluit VACAM en VASIM.
2. Start in de VACAM Launcher RC de backup `20250031_V631_260526_104013` met develop, VASIM rc en "delete existing database" aan.
3. Controleer na de start dat de operatielijst "Infeed operation to fc 1 (saw)" bevat (in VACAM of in `<VACAM-map>\Logs\AutomaticProductionList`). Sla de trim cut later niet over: dan plant VACAM daarna de drill-route (fc 2).

Herstart zonder Launcher (zoals Vincent):
4. Sluit VASIM en VACAM (VACAM: "Do you want to shut down VACAM?" met Yes).
5. Herstart de PLC zonder Reset of Reset Origin: TwinCAT-icoon in het systeemvak, System, Config; daarna System, Start/Restart. Wacht tot het icoon groen is (Run).
6. Start VASIM rc en direct daarna `C:\Temp\Vacam\4.34.0-develop.2611091634\VACAM.exe`.

Productie:
7. Druk in VASIM op Reset en daarna op Start voor de referentierun. Wacht tot de referentierun klaar is.
8. Zet de balk in de VASIM-tabel terug: X -10299,5 (voorkant), Y 0, lengte 6100. Tijdens de referentierun schuift VASIM hem naar Y ~1007.
9. Druk op Start. Op "Confirm material on datumline" antwoord je Yes.
10. Volg de X position in de VASIM-tabel. Rond de fotocel (X ~-5800) stopt de balk even voor de frontdetectie.
    - Probleem: X springt naar een hoge waarde (~+8000).
    - Goed: X loopt gelijkmatig door en de balk stopt voor de trim cut onder de zaag.

Met de fix (T2): herhaal stap 4 t/m 10, maar start bij stap 6 `C:\Git\Vasim-BT1-2291\VASIM\bin\Debug\VASIM.exe` in plaats van VASIM rc. Controleer dat de titel `MC_20250031_V631` toont.

## Testgevallen

| # | Geval | Verwacht |
|---|---|---|
| T1 | Baseline: herstart zonder Launcher, balk op de infeed, detectie door de fotocellen | balk springt naar een hoge X (probleem gereproduceerd) |
| T2 | Fix: zelfde herstart en zelfde balk | balk blijft op de juiste X en komt onder de zaag voor de clear cut |
| T3 | Fix: verse start via de Launcher | normaal gedrag, geen regressie |

## Resultaat

| # | Resultaat | Opmerking |
|---|---|---|
| T1 | niet gereproduceerd (4 cycli) | Cyclus 4 (2026-11-11 11:39): VASIM zonder fix, zelf gebouwd uit `rc` op `955a0702` (de commit voor de fix; de diff naar `7be053a7` bevat alleen de fix en de changelog), VACAM 4.34.0-develop.2611110818. VASIM en VACAM gestart zonder Launcher na TwinCAT Config en Run, Reset all, referentierun, daarna de balk geladen (6100 mm, voorkant X -10299,5, Y 0, M 20/10/70/10). Drill-route (fc 2): VACAM had de trim cut al geregistreerd (totale lengte 6090). X liep gelijkmatig van -10299,5 via een stop bij -5518 (frontdetectie) naar 79,7, daarna "Unable to measure the width". Geen sprong. Beeld: `T1-cycle4-baseline-x.png` |
| | | Let op: VASIM rc 2026.11.10.376 en .377 bevatten de fix al (ChangeLog.txt in het package), dus vanaf 2026-11-11 is VASIM rc geen baseline meer. |
| | | Cyclus 3 (14:02) in de volgorde van Vincent (VASIM en VACAM sluiten, PLC herstarten, VASIM en direct daarna VACAM starten): de balk liep gelijkmatig naar X 69, geen sprong bij de fotocel (~X -5800). Cyclus 1 volgde de saw-route (fc 1, trim cut); cycli 2 en 3 volgden de drill-route (fc 2, front detectie en breedtemeting). |
| | | Cycli 1 en 2: 2026-11-10, VACAM 4.34.0-develop.2611091634, VASIM rc 2026.11.6.373. Per cyclus: VACAM en VASIM netjes gesloten, kernel TwinCAT Config en dan Run, VACAM en VASIM gestart zonder Launcher, referentierun, daarna de balk opnieuw gezet (6100 mm, voorkant X -10299,5, Y 0). Cyclus 1: de balk liep gelijkmatig naar X -3158 (trim cut). Cyclus 2: de balk liep gelijkmatig naar X 70 (daarna "Unable to measure the width", door het gesimuleerde profiel). Geen sprong in X. Beelden: `C:\Temp\Customers\_jira\BT1-2291\T1-cycle*-baseline-x.png` |
| T2 | geen sprong, geen regressie gezien | 2026-11-11 11:49: VASIM rc 2026.11.10.377 (met fix), verder dezelfde stappen als T1 cyclus 4. X liep gelijkmatig van -10299,5 via -5574 en -5208 (frontdetectie) naar 71,5, daarna "Unable to measure the width". Omdat T1 niet reproduceert, laat dit alleen zien dat de fix het normale transport niet verstoort. Beeld: `T2-fix-x.png` |
| T3 | geslaagd, geen regressie | 2026-11-20 15:25: verse start via de VACAM Launcher RC (backup 20250031_V631_260526_104013, VACAM 4.35.0-develop.2611201119, VASIM rc 2026.11.20.396 met de fix, TwinCAT boot project uit de setup, Runtime Auto, "Delete existing databases" aan). Reset en Start in VASIM voor de referentierun (klaar 15:31:50), daarna de staaf geladen via Material > Open material file (M 20/10/70/10, 6100 mm, voorkant X -10299,5, Y 0) en de oude rij verwijderd. Start om 15:36. De staaf stond lang stil (VACAM wachtte op de keuze voor de trim cut), daarna kwam hij voor de zaag te liggen: in VACAM ging de X van het buffer-item van -16399,5 naar -9308,6 (achterkant; voorkant -10299,5 naar -3208,6, gelijk aan de trim-cut-positie -3158 uit cyclus 1). VACAM werkt die positie pas bij na afloop van de beweging, daarom lijkt het in VACAM een sprong. Geen te hoge X. Na "Skip trim cut" volgde de drill-route met "Unable to measure the width" (gesimuleerd profiel, zoals in cyclus 2 tot 4). |

## Conclusie

T1 is in 4 cycli niet gereproduceerd. T2 (herstart zonder Launcher, VASIM met fix) en T3 (verse start via de Launcher, VASIM rc met fix) laten zien dat het materiaal na de detectie op de juiste X blijft en voor de zaag stopt. De fix verstoort het normale transport niet. In overleg (2026-11-20) zijn T2 en T3 voldoende; geen extra T1-poging.

Afronding 2026-12-01: resultaat als Engels comment op BT1-2291 gezet. Opgeruimd: databases `MC_20250031_V631`, `PD_20250031_V631` en `VACAM_20250031`, de baseline-worktree `C:\Git\Vasim-BT1-2291` en de lokale backupkopieën (`C:\Temp\Customers\2025\20250031 V631 Maksim d.o.o`, `C:\Temp\Customers\_jira\BT1-2291`).
