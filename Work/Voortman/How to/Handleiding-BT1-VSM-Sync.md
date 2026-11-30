# Handleiding BT1 naar VSM sync

Met deze twee scripts komen jouw tickets uit de kolom **IN TEST** van het BT1-board automatisch op je persoonlijke VSM-board.

| Script                 | Waarvoor                                                  |
| ---------------------- | --------------------------------------------------------- |
| `CredentialCheck.ps1`  | Credentials invoeren, testen en opslaan                   |
| `Sync-InTestToVsm.ps1` | Tickets kopiëren van BT1 naar VSM, handmatig of periodiek |

Zet beide scripts in dezelfde map, bijvoorbeeld `C:\Tools\BT1VsmSync`.

---

## 1. CredentialCheck.ps1

```powershell
.\CredentialCheck.ps1
```

Je krijgt een menu:

| Keuze | Wat er gebeurt                                                              |
| ----- | --------------------------------------------------------------------------- |
| 1     | Credentials voor **voortman.atlassian.net** invoeren en testen              |
| 2     | Credentials voor **hnsoftwaredevelopment.atlassian.net** invoeren en testen |
| 3     | De opgeslagen credentials van beide sites testen, zonder iets in te voeren  |

Bij keuze 1 en 2 vul je in:

- **Gebruikersnaam:** het e-mailadres van het account voor die site
- **Wachtwoord:** het API-token van dat account

Het script controleert eerst of inloggen lukt. Daarna kijkt het of je toegang hebt tot board 211 (voortman) of project VSM (hnsoftwaredevelopment). Werkt alles, dan kun je de credentials opslaan met `j`.

**Wanneer gebruik je dit?**

- Bij de eerste installatie
- Als de sync een `401 Unauthorized` geeft
- Als een API-token verlopen is en je een nieuw token hebt gemaakt

**API-token maken:** ga naar https://id.atlassian.com/manage-profile/security/api-tokens en klik op **Create API token**. Gebruik niet "with scopes". Let op: een token hoort bij het account waarmee je bent ingelogd. Voor voortman log je in met je voortman.net-adres, bij voorkeur in een privévenster.

---

## 2. Sync-InTestToVsm.ps1

### Wat het doet

1. Het zoekt de actieve sprint van BT1-board 211.
2. Het haalt de tickets op die in de kolom **IN TEST** staan en aan jou zijn toegewezen.
3. Per ticket kijkt het of er al een VSM-ticket bestaat. Dat herkent het aan een label met de BT1-key, of aan die key in de samenvatting.
4. Bestaat er nog geen ticket, dan maakt het `[BT1-1234] <samenvatting>` aan in een To Do-status (bij jou "Nog doen") en zet het op het VSM-board. Bij een Scrum-board komt het in de actieve sprint, bij een Kanban-board gaat het van de backlog naar het bord. Het nieuwe ticket krijgt:
   - een link naar het origineel in de beschrijving
   - een web link naar het origineel
   - de labels `bt1-sync` en `BT1-1234`
5. Bestaat het ticket al, dan verandert er niets. Het blijft in de kolom waar het staat.

### Gebruik

```powershell
# Proefdraaien: laat zien wat er zou gebeuren, maakt niets aan
.\Sync-InTestToVsm.ps1 -WhatIf

# Eenmalig uitvoeren
.\Sync-InTestToVsm.ps1

# Met extra uitvoer, bijvoorbeeld welke tickets al bestonden
.\Sync-InTestToVsm.ps1 -Verbose

# Periodiek laten draaien via Windows Taakplanner (elke 30 minuten)
.\Sync-InTestToVsm.ps1 -RegisterTask -IntervalMinutes 30
```

De geplande taak heet **BT1 IN TEST naar VSM** en staat in Taakplanner. Daar kun je hem pauzeren of verwijderen. De taak draait alleen als jij bent ingelogd, omdat de credentials aan jouw Windows-account vastzitten.

Gebruik je `-RegisterTask` opnieuw, dan wordt de bestaande taak overschreven. Zo pas je bijvoorbeeld het interval aan. Heb je het script verplaatst, voer dan `-RegisterTask` opnieuw uit vanaf de nieuwe plek.

### Parameters

| Parameter           | Standaard  | Uitleg                                                                                                              |
| ------------------- | ---------- | ------------------------------------------------------------------------------------------------------------------- |
| `-SourceBoardId`    | `211`      | Board waar het script tickets ophaalt                                                                               |
| `-SourceColumnName` | `IN TEST`  | Kolom op dat board                                                                                                  |
| `-OnlyActiveSprint` | `$true`    | `$false` kijkt ook buiten de actieve sprint                                                                         |
| `-TargetProjectKey` | `VSM`      | Project waar tickets worden aangemaakt                                                                              |
| `-TargetIssueType`  | `Task`     | Type van het nieuwe ticket, bijvoorbeeld `Story`                                                                    |
| `-TargetBoardId`    | `2`        | VSM-board waar het ticket op moet komen                                                                             |
| `-TargetTodoStatus` | leeg       | Leeg = elke status in de categorie To Do. Vul een naam in (zoals `Nog doen`) om een specifieke status af te dwingen |
| `-SyncLabel`        | `bt1-sync` | Label op elk gesynchroniseerd ticket                                                                                |
| `-IntervalMinutes`  | `30`       | Interval voor `-RegisterTask`                                                                                       |

Voorbeeld:

```powershell
.\Sync-InTestToVsm.ps1 -TargetIssueType 'Story' -WhatIf
```

---

## Bestanden en logging

Alles staat in `%APPDATA%\BT1VsmSync`:

| Bestand           | Inhoud                                                                        |
| ----------------- | ----------------------------------------------------------------------------- |
| `cred-source.xml` | Credentials voortman (versleuteld, alleen leesbaar voor jouw Windows-account) |
| `cred-target.xml` | Credentials hnsoftwaredevelopment (versleuteld)                               |
| `sync.log`        | Eén regel per actie, met datum en tijd                                        |

Een voorbeeld uit `sync.log`:

```
2026-11-30 14:30:02 [INFO] Actieve sprint: BT1 Sprint 235
2026-11-30 14:30:03 [INFO] Gevonden in 'IN TEST': 2 ticket(s)
2026-11-30 14:30:05 [INFO] BT1-2020 aangemaakt als VSM-41
2026-11-30 14:30:05 [INFO] Klaar: 1 aangemaakt, 1 bestonden al
```

---

## Problemen oplossen

| Melding                                | Oorzaak                                               | Oplossing                                                                                                           |
| -------------------------------------- | ----------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------- |
| `401 Unauthorized`                     | Token verlopen, fout of van het verkeerde account     | `CredentialCheck.ps1`, keuze 3. Daarna de site die faalt opnieuw invoeren                                           |
| `Geen credentials gevonden`            | Credentials nooit opgeslagen                          | `CredentialCheck.ps1`, keuze 1 en 2                                                                                 |
| `Kolom 'IN TEST' niet gevonden`        | Kolomnaam op het board is gewijzigd                   | De melding toont de beschikbare kolommen. Geef de juiste naam mee met `-SourceColumnName`                           |
| `Geen actieve sprint`                  | Sprint is afgesloten en de nieuwe is nog niet gestart | Niets doen, de volgende run pakt de nieuwe sprint                                                                   |
| `geen transitie naar een To Do-status` | Workflow van VSM kan niet terug naar To Do            | Controleer de workflow van VSM, of geef een statusnaam mee met `-TargetTodoStatus` (in jouw taal, zoals `Nog doen`) |
| `geen actieve sprint op VSM-board`     | Er loopt geen sprint op je VSM-board                  | Start een sprint, of verplaats het ticket zelf vanuit de backlog                                                    |
| Script mag niet starten                | Execution policy                                      | `powershell -ExecutionPolicy Bypass -File .\Sync-InTestToVsm.ps1`                                                   |
| Ticket dubbel op VSM                   | Handmatig ticket zonder BT1-key in de samenvatting    | Zet de BT1-key in de samenvatting of voeg het label met de key toe, bijvoorbeeld `BT1-2020`                         |
