# Bestanden uitwisselen tussen VM en laptop

Geldt voor de Hyper-V VM `vacam-debug-reproduce-machine` (Windows 10, gebruiker `test`, geen domein) op mijn laptop.

| Route | Richting | Wanneer |
| --- | --- | --- |
| Enhanced session (clipboard + laptop-drives) | beide | Ik werk zelf in de VM |
| Netwerkschijven in de VM (H:, O:) | beide | Setups en bestanden van de shares |
| PowerShell Direct (`Copy-Item -ToSession / -FromSession`) | beide | Vanaf de laptop, ook zonder open VM-venster |
| `Obsidian-out` + `vm-fetch-obsidian.ps1` | VM naar laptop | Documenten die Claude in de VM maakt |

---

## 1. Enhanced session: clipboard en laptop-drives

Niets in te stellen op host of VM, het gaat via het vmconnect-dialoog:

1. Open de VM in Hyper-V Manager (Connect).
2. In het dialoog: **Show Options** > **Local Resources**.
3. Vink **Clipboard** aan.
4. **More...** > vink **Drives** aan (of alleen C:).
5. **Save my settings for future connections** en Connect.

### Session-instellingen later aanpassen

Na "Save my settings" verschijnt het dialoog niet meer. Aanpassen (andere drives, clipboard uit, audio) gaat via PowerShell op de laptop, als administrator:

```powershell
vmconnect.exe localhost "vacam-debug-reproduce-machine" /edit
```

Dat opent het dialoog met **Display** en **Local Resources**. Sluit eerst een open VM-venster.

Niet via Hyper-V Manager: de optie **Edit Session Settings...** in het rechtermuisknopmenu staat er wel, maar opent bij mij het gewone **Settings**-scherm (hardware), zonder Local Resources.

### Gebruik

In de VM staat de laptop-C: dan onder `\\tsclient\C`, bijvoorbeeld:

```
\\tsclient\C\DevOps\hnsoftwaredevelopment\Obsidian\Testing
```

Let op:

- Alleen beschikbaar zolang het enhanced-venster openstaat.
- Netwerkschijven van de laptop komen niet mee, alleen lokale drives.
- Sluiten van een enhanced-venster vergrendelt de console. Voor UI-tests zonder toezicht (VACAM-automatisering) een **basic session** gebruiken.

## 2. Netwerkschijven in de VM

Op het VM-bureaublad staat `Netwerkschijven koppelen.ps1`. Vraagt mijn eigen login (`VOORTMAN\herbert.nijkamp`), zet die in Credential Manager en koppelt de schijven.

| Schijf | Share | Werkt in de VM |
| --- | --- | --- |
| H: | `\\vsm-fs-svr02.voortman.local\...` (FQDN) | ja |
| O: | `\\vasoftware\...` | ja |
| F:, G:, P:, S:, U:, Y: | `\\voortman.local\vsg\...` (DFS) | nee, de VM zit niet in het domein |

- De korte naam `vsm-fs-svr02` lost niet op, altijd de FQDN gebruiken.
- Klantdata (backups) blijft lokaal: niet naar de shares schrijven.

## 3. PowerShell Direct vanaf de laptop

Werkt zolang de VM draait, zonder netwerk en zonder open venster. Windows PowerShell op de laptop (als admin):

```powershell
$c = Get-Credential -UserName test -Message 'VM login'
$s = New-PSSession -VMName vacam-debug-reproduce-machine -Credential $c

# laptop -> VM
Copy-Item C:\Backups\V630\backup.zip -Destination C:\Temp\ -ToSession $s

# VM -> laptop
Copy-Item C:\Temp\result.json -Destination C:\Temp\ -FromSession $s

Remove-PSSession $s
```

Wachtwoord nooit in een script of bestand zetten, altijd `Get-Credential`.

## 4. Documenten van Claude in de VM naar Obsidian

De skills `ticket-test` en `rc-machine-test` kiezen in de VM zelf de doelmap:

1. Bestaat `\\tsclient\C\DevOps\hnsoftwaredevelopment\Obsidian\...` (enhanced session open): direct in de vault.
2. Anders: `C:\Users\test\Obsidian-out\` met dezelfde mappenstructuur als de vault (`Testing\Ticket-Testing\...`, `Testing\RC-Testing\...`).

Claude meldt in de chat welke van de twee gebruikt is.

Ophalen uit `Obsidian-out` op de laptop:

```powershell
powershell.exe -NoProfile -File "C:\DevOps\hnsoftwaredevelopment\Obsidian\Testing\RC-Testing\_tools\vm-fetch-obsidian.ps1" -WhatIf
powershell.exe -NoProfile -File "C:\DevOps\hnsoftwaredevelopment\Obsidian\Testing\RC-Testing\_tools\vm-fetch-obsidian.ps1"
```

- Vraagt de VM-login.
- `-WhatIf` laat alleen zien wat er zou gebeuren.
- Is het bestand in de vault nieuwer dan dat in de VM, dan wordt het niet overschreven (CONFLICT in de uitvoer).
- Opgehaalde bestanden worden in de VM verplaatst naar `Obsidian-out\_fetched\<datum-tijd>\`, zodat ze niet twee keer komen.

Of vraag het aan Claude op de laptop: "haal de documenten uit de VM".

## 5. Claude-skills en geheugen gelijk houden

Claude in de VM moet werken zoals op de laptop. Dat synchroniseert niet vanzelf.

| Wat | Laptop | VM |
| --- | --- | --- |
| Lokale skills | `C:\Users\herbert.nijkamp\.claude\skills\<naam>` | `C:\Users\test\.claude\skills\<naam>` |
| Geheugen | `C:\Users\herbert.nijkamp\.claude\projects\C--Git-Testing\memory` | `C:\Users\test\.claude\projects\C--Users-test\memory` |
| claude.ai-skills (`synced`) | automatisch, zelfde account | automatisch |
| Plugins (`vacam-simulation`, `voortman-plugins`) | via de plugin-marketplace | via de plugin-marketplace |

Na een nieuwe of gewijzigde skill of geheugenbestand: kopiëren met PowerShell Direct (zie 3), of vraag Claude op de laptop het te doen. De VM heeft in zijn geheugen-index een eigen regel (`vacam-435-simulation-start.md`), die bij het kopiëren blijft staan.

## 6. Niet naar de VM

- PractiTest-token (`C:\Users\herbert.nijkamp\Claude\practitest-access\credentials.env`), tenzij echt nodig.
- Wachtwoorden in bestanden of in Claude-geheugen.
- Mijn persoonlijke GitHub-login of de volledige Obsidian-vault.
