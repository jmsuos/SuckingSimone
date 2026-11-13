# Sucking Simone

![Sucking Simone](SuckingSimone.png)

Een open, bloatware-vrij alternatief voor CCleaner. Eén PowerShell-script met een grafische interface.

- Geen account, licentie, "Pro"-upsell of advertenties
- Geen telemetrie, achtergronddienst, tray-icoon of automatische updater
- Niets te installeren: Windows 10/11 heeft alles al aan boord
- Alles staat leesbaar in `SuckingSimone.ps1`; het logo en icoon staan ernaast (`SuckingSimone.png` / `.ico`)

## Starten

1. Pak de map uit, bijvoorbeeld naar `C:\Tools\SuckingSimone`.
2. Dubbelklik op **Start Sucking Simone.bat** en klik bij de UAC-melding op *Ja*.

Krijg je een melding over "Mark of the Web" of een geblokkeerd script? Klik dan met rechts op `SuckingSimone.ps1` → *Eigenschappen* → vink **Blokkering opheffen** aan.

## Taal / Language

Sucking Simone is er in het **Nederlands** en het **Engels**. Standaard volgt het programma de taal van je systeem. Je kiest de taal zelf in **Opties → Taal / Language** en klikt dan op *Nu herstarten*.

*Sucking Simone is available in **Dutch** and **English**. By default it follows your system language. To change it, go to **Options → Language / Taal** and click *Restart now*.*

## Functies

| Tab | Wat het doet |
|---|---|
| **Overzicht** | Snelle controle: hoeveel rommel er is, opstartprogramma's, beschikbare updates, vrije schijfruimte en het laatste herstelpunt. Daarna met één klik opschonen. |
| **Opschonen** | Analyseren en opschonen van onder andere: Windows-temp, prullenbak, miniatuurcache, foutrapporten, geheugendumps, shadercache, logbestanden, Windows Update-cache, Delivery Optimization, Prefetch, recente documenten, jumplists, DNS-cache, klembord en gebeurtenislogboeken. Voor Chrome, Edge, Brave, Vivaldi, Opera (GX) en Firefox: cache, geschiedenis, cookies en sessie. Voor Teams, Discord, Spotify, Steam, VS Code, Office, Java en NVIDIA: caches. Alleen geïnstalleerde browsers en apps worden getoond. |
| **Register** | Zoekt naar ongeldige verwijzingen: gedeelde DLL's, App Paths, verwijderprogramma's, opstartitems, MUI-cache, Installer-mappen, lettertypen en (optioneel) services. Voor elke reparatie wordt automatisch een `.reg`-back-up gemaakt, die je met één knop kunt terugzetten. |
| **Extra → Programma's verwijderen** | Bureaubladprogramma's en (optioneel) Store-apps verwijderen, repareren of een losse vermelding wissen. Met zoekveld. |
| **Extra → Software-updates** | Zoekt via `winget` naar verouderde software en werkt bij wat je aanvinkt, of alles tegelijk. |
| **Extra → Stuurprogramma's** | Overzicht van alle drivers, driver-updates via Windows Update, en een volledige back-up van je drivers. |
| **Extra → Opstarten** | Opstartitems uit het register, de opstartmappen en de Taakplanner in- of uitschakelen en verwijderen. Uitschakelen werkt op dezelfde manier als in Taakbeheer en is dus omkeerbaar. |
| **Extra → Contextmenu** | Shell-uitbreidingen in het rechtermuisknopmenu in- of uitschakelen. |
| **Extra → Browser-extensies** | Extensies in Chromium-browsers en Firefox bekijken en verwijderen. |
| **Extra → Schijfanalyse** | Laat per categorie zien wat ruimte inneemt (afbeeldingen, video, archieven, ...) plus de grootste bestanden. |
| **Extra → Dubbele bestanden** | Zoekt dubbele bestanden op naam, grootte, datum en/of inhoud (SHA-256). Verwijderen gaat via de prullenbak. |
| **Extra → Systeemherstel** | Herstelpunten bekijken, maken en verwijderen. Het nieuwste herstelpunt blijft altijd beschermd. |
| **Extra → Schijf wissen** | Vrije ruimte veilig overschrijven (`cipher /w`) of een complete niet-systeemschijf wissen met 1 tot 7 doorgangen. |
| **Opties** | Leeftijdsfilter voor temp-bestanden, veilig verwijderen (overschrijven), herstelpunt vóór registeropschoning, apps automatisch sluiten, uitsluitingen, logboek. |

Instellingen, het logboek en register-back-ups staan in `%APPDATA%\SuckingSimone`.

## Bewust weggelaten

- Account, licentie, upgrade-schermen, nieuws, aanbiedingen, "Smart Cleaning"-meldingen en de achtergrondmonitor
- **Cookies bewaren (whitelist)** en **Firefox-geschiedenis**: daarvoor moet het script SQLite-databases bewerken, en dat kan Windows niet zonder extra software. In Firefox staat de geschiedenis in hetzelfde bestand als je bladwijzers, dus die blijft onaangeroerd.
- **Performance Optimizer** ("apps in slaapstand zetten"): dat is in CCleaner een Pro-functie. Hier doe je hetzelfde via *Opstarten*.

## Goed om te weten

- Bij het opschonen worden bestanden echt verwijderd, niet naar de prullenbak verplaatst. Bij *Dubbele bestanden* en *Schijfanalyse* gaan ze wél naar de prullenbak.
- Bestanden die in gebruik zijn, worden overgeslagen. Hoeveel dat er zijn, zie je in de kolom *Resultaat*.
- Sucking Simone schoont het profiel op van de gebruiker die het programma start. Log je bij de UAC-melding in met een ander beheerdersaccount, dan wordt het profiel van dát account opgeschoond.
- Registeropschoning levert zelden merkbare snelheidswinst op. Gebruik het vooral om resten van verwijderde programma's op te ruimen.
