---
onderwerp: TwinCAT 4026 opnieuw installeren met alleen User Mode
datum: 2026-12-01
status: klaar om uit te voeren
---

# TwinCAT 4026 opnieuw installeren met alleen User Mode

Doel: op de laptop TwinCAT 3.1.4026 (nu 4026.26 bij de developers) met alleen de User Mode runtime, zodat VACAM en VASIM via de Launcher starten en Hyper-V niet meer botst met TwinCAT. Daarna volgt de VM.

Bronnen in Confluence:
- [HowTo: Uninstall TwinCAT3 4026](https://voortman.atlassian.net/wiki/spaces/TC/pages/1980203031/HowTo+Uninstall+TwinCAT3+4026)
- [Install TwinCAT3.4026.xx](https://voortman.atlassian.net/wiki/spaces/TC/pages/1806303297/Install+TwinCAT3.4026.xx)
- [HowTo: Run TwinCAT in user mode runtime](https://voortman.atlassian.net/wiki/spaces/TC/pages/1354694741/HowTo+Run+TwinCAT+in+user+mode+runtime)
- [TwinCAT directories for 4024, 4026 KM and UM](https://voortman.atlassian.net/wiki/spaces/TC/pages/2056683555/TwinCAT+directories+for+4024+4026+Kernel+Mode+and+UserMode)

Werkwijze: Herbert voert de commando's uit in een **PowerShell als administrator**. Na elke fase zegt Herbert "klaar met fase X" en controleert Claude de stand (zonder adminrechten, alleen lezen).

Thuis kan het ook, maar alleen met **VPN**: de packages komen van Nexus (`nexus.voortman.net`) en de lokale feed van `\\vasoftware`.

## Uitgangssituatie (2026-12-01)

- TwinCAT.Standard.XAE 4026.20.1, TwinCAT.Standard.XAR 4026.19.0, UsermodeRuntime 4026.19.0, `XarMode: KM` (hybride KM+UM).
- TcPkg 2.4.18, feeds: Beckhoff Stable, Testing, Outdated en lokaal `c:\temp\packages`. Geen Nexus-feed.
- Chocolatey 2.7.5 is al geïnstalleerd.
- Volledige lijst van wat er nu staat: `C:\Temp\twincat-voor-herinstallatie-2026-12-01.txt`.

## Fase 0: voorbereiden

1. Sluit VACAM, VASIM, de VACAM Launcher, Visual Studio en TcXaeShell.
2. Sla je werk op: tijdens het verwijderen of installeren kan de pc herstarten.
3. Verbind met de VPN als je thuis werkt.
4. Houd je Beckhoff-account bij de hand (voor de Beckhoff-feeds in de package manager).

## Fase 1: TwinCAT verwijderen

In een PowerShell als administrator:

```powershell
tcpkg uninstall all
```

Wacht tot het klaar is. Komt er bij XAE.Shell een foutmelding, klik dan OK, sluit dit PowerShell-venster en ga door met stap 2.

Opruimen met de migratietool (nieuw admin-venster):

```powershell
tcpkg install TwinCAT.XAE.MigrateCli -y
```

Sluit het venster, open een nieuw admin-venster:

```powershell
tcmigratecmd clean --whatIf false
```

Soms moet dit twee keer.

De package manager zelf verwijderen (de pagina raadt dit aan bij een rommelige installatie): Instellingen > Apps > Geïnstalleerde apps, eerst de **TwinCAT Package Manager GUI**, daarna de **CLI**. Lukt dat niet: eerst Herstellen, dan opnieuw Verwijderen.

Als laatste, met de hand:
- Register: verwijder onder `HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\Beckhoff` wat nog bij TwinCAT 3 hoort.
- Mappen: kijk in `C:\Program Files\Beckhoff`, `C:\Program Files (x86)\Beckhoff` en `C:\ProgramData\Beckhoff` en verwijder wat er nog staat.

Herstart de pc.

Controle door Claude: geen TwinCAT-services meer (`TcSysSrv` e.d.), `tcpkg` niet meer gevonden, Beckhoff-mappen leeg of weg.

## Fase 2: TwinCAT runtime installeren

Chocolatey is er al; zet alleen de bron goed (admin):

```powershell
choco source remove -n=chocolatey
choco source add -n=VoortmanChoco -s="https://nexus.voortman.net/repository/VoortmanChoco/"
```

Package manager met de Voortman-instellingen (Nexus-feed, signatures uit, Visual Studio-integratie):

```powershell
choco install voortman-tcpkg-bootstrap -y
```

Basis voor developers (bevat de User Mode runtime):

```powershell
tcpkg install Voortman.TwinCAT.Developer.XAER -y
```

Remote managers, nodig om projecten voor oudere TwinCAT-versies te openen en te bouwen:

```powershell
choco install voortman-twincat-remotemanagers -y
```

Extra runtime-packages voor CNC, kinematica en NCI:

```powershell
tcpkg install TwinCAT.XAR.CNC.Standard=4.31.1 -y
tcpkg install TwinCAT.XAR.KinematicL4=3.4.64 -y
tcpkg upgrade TwinCAT.XAR.NCI.Classic=3.1.5017-pre.1498105 --allow-downgrade --pre
```

Registersleutels voor de G-code-mappen:

```powershell
Set-ItemProperty -Path "HKLM:\SOFTWARE\WOW6432Node\Beckhoff\TwinCAT3\System" -Name "UserPath2" -Value "C:\ProgramData\Beckhoff\TwinCAT\Mc\Cnc\"
New-Item -Path "HKLM:\SOFTWARE\WOW6432Node\Beckhoff\TwinCAT3\Nc" -Force
Set-ItemProperty -Path "HKLM:\SOFTWARE\WOW6432Node\Beckhoff\TwinCAT3\Nc" -Name "NcPrjPath" -Value "C:\ProgramData\Beckhoff\TwinCAT\Mc\Nci\"
```

Krijg je `PermissionDenied` of `Cannot find path ...\Nc`: zie Troubleshoot op de installatiepagina (sleutel `Nc` met de hand aanmaken in regedit).

Controle door Claude: `tcpkg config list` geeft `XarMode: UM`, de TwinCAT-versie is 4026.26 of nieuwer, de Nexus-feed staat in `tcpkg source list`, de CNC/Kinematic/NCI-packages zijn geïnstalleerd.

## Fase 3: User Mode runtime instellen

1. Start de User Mode runtime één keer en stop hem weer (via de VACAM Launcher, TwinCAT > Runtime, of via het TwinCAT-icoon in het systeemvak). Daardoor ontstaat `C:\ProgramData\Beckhoff\TwinCAT\3.1\Runtimes\UmRT_Default\3.1\TcRegistry.xml`. Er opent een consolevenster: dat is de runtime.
2. Zet in dat bestand, onder `<Key Name="System">`, deze regel (Claude kan dit ook doen als het bestand schrijfbaar is):
   ```
   <Value Name="HeapMemSizeMB" Type="DW">1024</Value>
   ```
3. Lokale package-feed: kopieer `\\vasoftware\Software\TechFiles\Beckhoff Automation\TwinCAT\Version 3\Setups\3.1.4026\packages` naar een lokale map (bijvoorbeeld `C:\git\PackagesOffline`) en voeg die map toe als feed in de package manager (zonder inloggegevens). De oude feed `c:\temp\packages` kan weg.
4. User Mode-varianten van de motion-packages (bij 4026.21 en hoger heten ze `TwinCAT.XAR.<naam>.UM`), admin:
   ```powershell
   tcpkg install TwinCAT.XAR.NCPTP.UM -y
   ```
   Zoek de andere met `tcpkg list "TwinCAT.XAR.*.UM"` en installeer de UM-variant van CNC.Standard, KinematicL4 en NCI.Classic. Meldt tcpkg dat een XARUM-package vervangen is door de XAR-versie, volg dan de aanwijzing op de User Mode-pagina.
5. Bestaat de map `C:\ProgramData\Beckhoff\TwinCAT\3.1\Runtimes\UmRT_Default\3.1\Target\License` niet, maak hem dan aan (anders meldt de Launcher dat de licentie ontbreekt).
6. VACAM Launcher RC: TwinCAT > Runtime op **UserMode**, start de runtime, en maak trial licenses aan (TwinCAT > Create TwinCAT trial license).

Controle door Claude: `TcRegistry.xml` bevat `HeapMemSizeMB`, de UM-packages staan erop, de licentiemap bestaat, de runtime (AmsNetId uit `TcRegistry.xml`) bereikt Run.

## Fase 4: testen met de Launcher

1. Kies een backup en een setup met een User Mode-bootproject, bijvoorbeeld 4.11.36.4 (op `\\vasoftware\setups\VACAM\Vacam-4.11` staat `VACAMSetup-4.11.36.4-usermode.zip`) of een recente develop/RC.
2. Machine version, TwinCAT boot project uit de setup, Runtime UserMode, VASIM rc.
3. Start. Verwacht: geen "ADS transition did not reach target state run", VACAM en VASIM starten, de referentierun lukt.
4. Bij een CNC-machine (V912, V623): de NC-bestandsmap opnieuw instellen in de CNC-instellingen van de User Mode runtime (stappen op de User Mode-pagina, "CNC MACHINES").

Controle door Claude: in het VACAM-log geen "Skipping Port_851 ... user mode", de PLC (poort 851 op de UmRT) staat in Run.

## Fase 5 (optioneel): ontwikkelomgeving

Alleen nodig om PLC-broncode te openen of te bouwen (bijvoorbeeld de vacam-simulation-skill met `-ControlProgramSources`): workloads via de package manager, oude PLC-bibliotheken van de share, ESI-bestanden. Zie het deel "TwinCAT development environment installation" op de installatiepagina.

## Na afloop

- Claude werkt het eigen geheugen bij (de laptop draait dan alleen User Mode, kernel mode is weg).
- Hyper-V kan dan aan; de kernel-driver `TcRTime` die de fout "RTIME: incompatible software detected" gaf, is weg.
- Daarna de VM volgens de README van `claude-dotfiles-SMWS`, met de eerdere afspraken: eerst een zip-backup van `~/.claude`, `install.ps1` niet draaien, alleen `vacam-ui`, `jira-fetch-ticket-data` en `vacam-analyse-ticket` koppelen.
- Open vraag aan Rick Bulthuis: kan TwinCAT in kernel mode met realtime starten in een Hyper-V-VM? De repro-VM van de share draait User Mode.
