# Sucking Simone

![Sucking Simone](logo.png)

Een open, bloatware-vrij alternatief voor CCleaner, voor Windows en Linux. Beschikbaar in het Nederlands en het Engels.

*An open, bloat-free alternative to CCleaner for Windows and Linux. Available in Dutch and English. The app follows your system language; change it under **Options → Language**.*

- Geen account, licentie, upgrade-schermen, reclame of telemetrie
- Geen achtergronddienst, geen tray-icoon en geen automatische updater
- Niets te installeren: alles wat nodig is, zit al in Windows en Linux Mint
- Leesbare broncode, dus je kunt zelf nagaan wat het programma doet

| Map | Platform | Techniek | Starten |
|---|---|---|---|
| [`windows/`](windows/) | Windows 10/11 | C# + WinForms (.NET Framework 4.8) | Dubbelklik op `SuckingSimone.exe` |
| [`linux/`](linux/) | Linux Mint / Ubuntu | Python 3 + GTK3 | Eenmalig `bash installeer-snelkoppeling.sh`, daarna starten vanuit het menu |

Beide versies hebben dezelfde indeling:

- **Overzicht**: snelle controle van rommel, opstartprogramma's, vrije ruimte en updates
- **Opschonen**: systeem, browsers en apps
- **Register** (Windows) / **Restanten** (Linux): ongeldige verwijzingen opruimen, altijd met back-up
- **Extra**:
  - programma's verwijderen
  - software-updates
  - stuurprogramma's
  - opstarten
  - contextmenu
  - browser-extensies
  - schijfanalyse
  - dubbele bestanden
  - systeemherstel
  - schijf wissen
- **Opties**: taal (Nederlands/English), uitsluitingen, veilig verwijderen, logboek

Meer uitleg staat in de `LEESMIJ.md` in elke map.
