---
tags: [modelbouwer, syncfusion, KAN-87]
datum: 2026-12-04
---
# Syncfusion upgrade 32.1.21 naar 35.2.15 (KAN-87)

Doelversie: **35.2.15** (2026 Volume 3 SP1, 1 december 2026), de nieuwste op NuGet op 4 december 2026.
Doorlopen release notes: 32.1.22 t/m 32.2.8, 33.1.44 t/m 33.2.13, 34.1.29 t/m 34.2.9, 35.1.37 t/m 35.2.13.

## Gebruikte controls en packages

| Package | Gebruikt voor |
|---|---|
| SfGrid.WPF | SfDataGrid (alle lijsten), SfTreeGrid (Categorie, Opslaglocatie, Werksoort) |
| SfChart.WPF | SfChart en SfChart3D in Rapportages en de Grafieken-tab van Project |
| SfNavigationDrawer.WPF | Navigatiemenu links |
| Tools.WPF / Shared.WPF | TabControlExt, ComboBoxAdv, DoubleTextBox |
| XlsIO.Wpf, DataGridExcelExport, GridExcelExport, PivotTableExport | Excel-export |
| Licensing | Licentiesleutel |
| Telemetry (nieuw, komt automatisch mee) | Gebruiksgegevens tijdens ontwikkelen |

## Breaking changes en aandachtspunten per control

| Versie | Control | Wijziging | Gevolg voor Modelbouwer |
|---|---|---|---|
| 34.1.29 | Algemeen | Lokalisatie via resx; de assemblies Syncfusion.Tools.WPF.Resources en Syncfusion.Shared.WPF.Resources worden niet meer geleverd | Geen: de app gebruikt al resx (Resources\Languages\Syncfusion.SfGrid.WPF.nl.resx) en verwijst niet naar die assemblies. Nieuwe teksten (bijv. Filter Editor uit 35.1) kunnen in het Engels verschijnen tot ze in de nl-resx staan |
| 34.1.29 | Algemeen | Gantt, Scheduler, Diagram en Rich Text Editor los gelicenseerd | Geen: worden niet gebruikt |
| 34.1.32 | SfTreeGrid | Gemarkeerd als breaking: geen ArgumentOutOfRangeException meer bij AutoExpandMode=AllNodesExpanded met ColumnSizer | Controleren: boomgrids van Categorie, Opslaglocatie, Werksoort |
| 34.2.2 | Algemeen | Telemetrie (alleen tijdens ontwikkelen), Syncfusion.Telemetry is verplichte afhankelijkheid | Uitgezet met Telemetry.Disable() in App en in de unit tests |
| 35.2.13 | SfDataGrid | InvalidOperationException als het itemtype van een lege generieke collectie niet te bepalen is en SourceType niet is gezet | Controleren: schermen openen met een lege lijst. Alle ItemsSource zijn ObservableCollection van een concreet model, dus naar verwachting geen probleem |
| 35.1.37 | Gantt | Nieuwe standaardlook | Geen: niet gebruikt |
| alle | SfChart, SfChart3D, SfNavigationDrawer, TabControlExt, ComboBoxAdv, DoubleTextBox, XlsIO | Geen breaking changes, alleen bugfixes en nieuwe functies | Visueel controleren |

## Licentie

- Een sleutel hoort bij één hoofdversie. De oude sleutel (v32) werkt niet met 35.2: de nieuwe test `LocalKey_IsValidForTheSyncfusionVersionInUse` faalt dan.
- docs\SyncfusionLicense.txt bevat nu de nieuwe sleutel (uit SyncfusionLicense.new). De oude staat als backup in docs\SyncfusionLicense.v32.txt. Geen van deze bestanden staat in git.

## Resultaat proefupgrade

- Build: 0 fouten, 0 waarschuwingen.
- Unit tests: 739 geslaagd, ook de grid- en Excel-exporttests met de echte controls.
- Handmatige test door Herbert: zie checklist in KAN-87.
