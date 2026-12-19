<div align="center">

<img src="logo.png" alt="Sucking Simone" width="260">

# Sucking Simone

**Zuigt al je rommel weg. Geen account, geen licentie, geen reclame.**

*Sucks away all your junk. No account, no license, no ads.*

[![Nieuwste release](https://img.shields.io/github/v/release/jmsuos/SuckingSimone?label=release&color=e3136f&style=for-the-badge)](https://github.com/jmsuos/SuckingSimone/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/jmsuos/SuckingSimone/total?color=ff70a6&style=for-the-badge)](https://github.com/jmsuos/SuckingSimone/releases)
<br>
![Windows 10/11](https://img.shields.io/badge/Windows-10%20%2F%2011-760a42?style=flat-square&logo=windows&logoColor=white)
![Linux Mint / Ubuntu](https://img.shields.io/badge/Linux-Mint%20%2F%20Ubuntu-760a42?style=flat-square&logo=linux&logoColor=white)
![Nederlands / English](https://img.shields.io/badge/taal-NL%20%2F%20EN-760a42?style=flat-square)
![Geen telemetrie](https://img.shields.io/badge/telemetrie-geen-760a42?style=flat-square)

### [⬇️ Download de nieuwste versie](https://github.com/jmsuos/SuckingSimone/releases/latest)

</div>

<br>

Een open, bloatware-vrij alternatief voor CCleaner, voor **Windows** en **Linux**. Rommel opruimen, opstartprogramma's temmen, software bijwerken en zien wat je schijf vol zet. Zonder account, abonnement of "Pro"-knoppen.

*An open, bloat-free alternative to CCleaner for Windows and Linux. Available in Dutch and English: the app follows your system language, and you can change it under **Options → Language**. An English summary is at the [bottom of this page](#in-english).*

![Het overzicht van Sucking Simone](docs/screenshots/overzicht.png)

## ✨ Waarom Sucking Simone?

<table>
<tr>
<td width="50%" valign="top">

### 🧹 Alles in één
Opschonen, register, opstartprogramma's, updates, stuurprogramma's, schijfanalyse, dubbele bestanden, systeemherstel en schijf wissen.

</td>
<td width="50%" valign="top">

### 🚫 Geen bloat
Geen account, licentie, upgrade-schermen, reclame of telemetrie. Geen achtergronddienst, tray-icoon of automatische updater.

</td>
</tr>
<tr>
<td valign="top">

### 📦 Niets te installeren
Eén exe van ongeveer 1 MB op Windows. Op Linux een `.deb`-pakket of twee Python-bestanden. Alles wat nodig is, zit al in je systeem.

</td>
<td valign="top">

### 🔍 Open en leesbaar
De volledige broncode staat in deze repository. Je kunt zelf nagaan wat het programma doet, en het zelf bouwen.

</td>
</tr>
</table>

## 📑 Inhoud

- [Installeren](#-installeren)
- [Handleiding](#-handleiding)
  - [1. Het overzicht](#1-het-overzicht)
  - [2. Rommel opschonen](#2-rommel-opschonen)
  - [3. Het register (Windows) of restanten (Linux)](#3-het-register-windows-of-restanten-linux)
  - [4. Extra hulpmiddelen](#4-extra-hulpmiddelen)
  - [5. Opties](#5-opties)
  - [Veelgestelde vragen](#-veelgestelde-vragen)
- [Voor ontwikkelaars](#-voor-ontwikkelaars)
- [Licentie](#-licentie)
- [In English](#in-english)

## 🚀 Installeren

### Windows 10 / 11

1. Download **`SuckingSimone.exe`** bij [Releases](https://github.com/jmsuos/SuckingSimone/releases/latest).
2. Dubbelklik erop en klik bij de UAC-melding op **Ja**. Sucking Simone heeft beheerdersrechten nodig om systeemmappen op te schonen.
3. Klaar. Er is niets te installeren: het programma draait op .NET Framework 4.8, dat standaard in Windows zit.

> [!TIP]
> Zie je **"Windows heeft uw pc beschermd"** (SmartScreen)? Klik op *Meer informatie* → **Toch uitvoeren**. Die melding verschijnt bij elk programma zonder digitale handtekening.

### Linux Mint / Ubuntu / Debian

Download **`suckingsimone_<versie>_all.deb`** bij [Releases](https://github.com/jmsuos/SuckingSimone/releases) en installeer het:

```bash
sudo apt install ./suckingsimone_1.1_all.deb
```

Start Sucking Simone daarna vanuit het menu, als **gewone gebruiker** (dus niet met `sudo`). Voor systeemonderdelen, zoals de apt-cache, vraagt het programma zelf om je wachtwoord. Installeren zonder pakket kan ook: zie [`linux/LEESMIJ.md`](linux/LEESMIJ.md).

## 📖 Handleiding

De schermafbeeldingen hieronder komen uit de Windows-versie in het Engels. De Linux-versie heeft dezelfde indeling en dezelfde knoppen.

### 1. Het overzicht

Bij het starten opent Sucking Simone op het **Overzicht** (*Overview*). Hier zie je in één oogopslag hoe je pc ervoor staat.

1. Klik op **Snelle controle uitvoeren** (*Run quick check*). Sucking Simone telt hoeveel rommel er is, hoeveel programma's mee opstarten, of er software-updates klaarstaan en wanneer het laatste herstelpunt is gemaakt.
2. Elke kaart krijgt een gekleurd bolletje: 🟢 alles in orde, 🟠 er valt iets te winnen. Klik op een kaart om direct naar het bijbehorende onderdeel te gaan.
3. Klik op **Rommel opschonen** (*Clean up junk*) om meteen op te schonen met de standaardselectie.

Onder **Opslag** (*Storage*) staat per schijf hoeveel ruimte er nog vrij is.

### 2. Rommel opschonen

![Het tabblad Opschonen](docs/screenshots/opschonen.png)

Op het tabblad **Opschonen** (*Clean*) bepaal je zelf wat er weg mag.

1. **Kies links wat je wilt opschonen.** De onderdelen zijn gegroepeerd: Windows, elke geïnstalleerde browser en je apps. Alleen browsers en apps die op je pc staan, worden getoond. Wat standaard aangevinkt staat, is veilig voor iedereen.
2. **Klik op Analyseren** (*Analyze*). Er wordt nog niets verwijderd. Rechts zie je per onderdeel hoeveel bestanden en hoeveel ruimte het oplevert.
3. **Klik op Opschonen** (*Clean*). In de kolom *Resultaat* zie je wat er is opgeruimd en hoeveel bestanden zijn overgeslagen omdat ze in gebruik waren.

Met **Standaardselectie** (*Default selection*) zet je de vinkjes terug zoals ze oorspronkelijk stonden.

> [!WARNING]
> Bij het opschonen worden bestanden echt verwijderd, niet naar de prullenbak verplaatst. Vink **Cookies** en **Geschiedenis** alleen aan als je opnieuw wilt inloggen op websites en je browsergeschiedenis kwijt wilt.

> [!NOTE]
> Staat een browser open? Dan vraagt Sucking Simone of hij gesloten mag worden, want anders kunnen zijn bestanden niet worden opgeschoond. In de opties kun je instellen dat dit automatisch gebeurt.

### 3. Het register (Windows) of restanten (Linux)

![Het tabblad Register](docs/screenshots/register.png)

Programma's laten na het verwijderen vaak verwijzingen achter. Op het tabblad **Register** (*Registry*) ruim je die op.

1. Vink links aan welke soorten verwijzingen je wilt controleren. *Windows-services* staat standaard uit: zet die alleen aan als je weet wat je doet.
2. Klik op **Zoeken naar problemen** (*Scan for issues*).
3. Controleer de lijst, vink uit wat je wilt houden, en klik op **Geselecteerde oplossen** (*Fix selected*).

Voor elke reparatie maakt Sucking Simone automatisch een `.reg`-back-up, en standaard ook een systeemherstelpunt. Ging er iets mis? Klik op **Back-up terugzetten...** en kies de back-up.

Op Linux heet dit tabblad **Restanten**. Het vindt configuratieresten van verwijderde pakketten, kapotte menu-items en snelkoppelingen, en kapotte symbolische koppelingen. Ook daar wordt eerst een back-up gemaakt.

> [!NOTE]
> Registeropschoning maakt je pc zelden merkbaar sneller. Gebruik het vooral om resten van verwijderde programma's op te ruimen.

### 4. Extra hulpmiddelen

![Het tabblad Extra met de schijfanalyse](docs/screenshots/extra.png)

Onder **Extra** (*Tools*) staan losse hulpmiddelen, elk op een eigen tabblad:

| Tabblad | Wat je ermee doet |
|---|---|
| **Programma's verwijderen** | Programma's verwijderen of repareren, met zoekveld. Op Windows ook Store-apps; op Linux APT-, Flatpak- en Snap-programma's. |
| **Software-updates** | Zoekt verouderde software (via `winget` op Windows, APT/Flatpak/Snap op Linux). Werk bij wat je aanvinkt, of alles tegelijk. |
| **Stuurprogramma's** | Overzicht van je drivers, driver-updates via Windows Update en een back-up van al je drivers. |
| **Opstarten** | Programma's en taken die mee opstarten in- of uitschakelen. Uitschakelen is omkeerbaar, net als in Taakbeheer. |
| **Contextmenu** | Items in het rechtermuisknopmenu van de Verkenner (of Nemo) in- of uitschakelen. |
| **Browser-extensies** | Extensies van Chromium-browsers en Firefox bekijken en verwijderen. |
| **Schijfanalyse** | Een mappenboom op grootte, zoals TreeSize. Kies een schijf of map, klik op **Analyseren** en zie direct wat de meeste ruimte inneemt. Mappen en bestanden gaan met één klik naar de prullenbak. Het tweede tabblad toont de verdeling per bestandssoort en de grootste bestanden. |
| **Dubbele bestanden** | Zoekt dubbele bestanden op naam, grootte, datum en/of inhoud (SHA-256). Verwijderen gaat via de prullenbak. |
| **Systeemherstel** | Herstelpunten (Windows) of Timeshift-momentopnamen (Linux) bekijken, maken en verwijderen. De nieuwste blijft altijd beschermd. |
| **Schijf wissen** | Vrije ruimte veilig overschrijven, of een complete schijf die niet in gebruik is wissen. |

> [!CAUTION]
> **Schijf wissen** is onomkeerbaar. Controleer twee keer welke schijf je kiest.

### 5. Opties

![Het tabblad Opties](docs/screenshots/opties.png)

Op het tabblad **Opties** (*Options*) stel je in:

- **Leeftijdsfilter**: verwijder alleen tijdelijke bestanden die ouder zijn dan 24 uur (aanbevolen), zodat programma's die nu draaien niet in de war raken.
- **Veilig verwijderen**: bestanden eerst met nullen overschrijven. Dat is trager, maar maakt herstellen onmogelijk.
- **Herstelpunt vóór registeropschoning**: standaard aan.
- **Apps automatisch sluiten**: open browsers en apps sluiten zonder het eerst te vragen.
- **Taal / Language**: Nederlands of Engels. Klik daarna op *Nu herstarten*.
- **Uitsluitingen**: mappen en bestanden die nooit worden opgeschoond.
- **Logboek** en **back-upmap**: zie precies wat Sucking Simone heeft gedaan.

### ❓ Veelgestelde vragen

<details>
<summary><b>Is het veilig?</b></summary>

Wat standaard aangevinkt staat, is veilig voor iedereen: tijdelijke bestanden, caches en logbestanden die Windows en je programma's zelf weer aanmaken. Je ziet altijd eerst met *Analyseren* wat er weg gaat. Bij het register wordt voor elke reparatie een back-up gemaakt.
</details>

<details>
<summary><b>Waarom vraagt het om beheerdersrechten?</b></summary>

Mappen zoals `C:\Windows\Temp`, de Windows Update-cache en het systeemdeel van het register zijn alleen met beheerdersrechten op te schonen. Sucking Simone maakt alleen verbinding met internet als je zelf naar software- of driver-updates zoekt.
</details>

<details>
<summary><b>Sommige bestanden worden overgeslagen. Waarom?</b></summary>

Bestanden die op dat moment in gebruik zijn, kunnen niet worden verwijderd. Hoeveel dat er zijn, zie je in de kolom *Resultaat*. Sluit het betreffende programma en schoon opnieuw op, of herstart je pc.
</details>

<details>
<summary><b>Van welke gebruiker wordt het profiel opgeschoond?</b></summary>

Van de gebruiker die Sucking Simone start. Log je bij de UAC-melding in met een ander beheerdersaccount, dan wordt het profiel van dát account opgeschoond.
</details>

<details>
<summary><b>Waar staan mijn instellingen?</b></summary>

Op Windows in `%APPDATA%\SuckingSimone` (instellingen, logboek en register-back-ups). Op Linux in `~/.config/suckingsimone` en `~/.local/share/suckingsimone`.
</details>

<details>
<summary><b>Wat zit er bewust níet in?</b></summary>

Een account, licentie, upgrade-schermen, nieuws, aanbiedingen en een achtergrondmonitor. Ook **cookies bewaren** en **Firefox-geschiedenis** ontbreken: daarvoor moet het programma SQLite-databases bewerken, en dat kan niet zonder extra software. In Firefox staat de geschiedenis in hetzelfde bestand als je bladwijzers, dus dat bestand blijft onaangeroerd.
</details>

## 🛠️ Voor ontwikkelaars

| Map | Platform | Techniek |
|---|---|---|
| [`windows/`](windows/) | Windows 10/11 | C# + WinForms (.NET Framework 4.8) |
| [`linux/`](linux/) | Linux Mint / Ubuntu | Python 3 + GTK3 |

**Windows bouwen** (vereist de [.NET SDK](https://dotnet.microsoft.com/download) 8 of nieuwer):

```powershell
cd windows
dotnet build -c Release
```

**Linux-pakket bouwen:**

```bash
cd linux
python3 bouw-deb.py 1.1
```

Meer over de opbouw van de code, testopties en de bestanden per map staat in [`windows/LEESMIJ.md`](windows/LEESMIJ.md) en [`linux/LEESMIJ.md`](linux/LEESMIJ.md).

## 📜 Licentie

Sucking Simone valt onder de [MIT-licentie](LICENSE). Je mag de code gebruiken, aanpassen en verder verspreiden, ook commercieel, zolang de licentietekst erbij blijft. Er is geen garantie: gebruik is op eigen risico.

---

## In English

**Sucking Simone** is an open, bloat-free alternative to CCleaner for Windows 10/11 and Linux Mint / Ubuntu. No account, no license, no ads, no telemetry, no background service.

**Install:** download `SuckingSimone.exe` (Windows) or the `.deb` package (Linux) from [Releases](https://github.com/jmsuos/SuckingSimone/releases/latest). On Windows, double-click the exe and accept the UAC prompt; if SmartScreen appears, click *More info* → **Run anyway**. On Linux, run `sudo apt install ./suckingsimone_1.1_all.deb` and start it from the menu as a normal user.

**Quick guide:**

1. **Overview**: click *Run quick check* to see junk, startup programs, updates and the last restore point. Click a card to jump to that section, or *Clean up junk* to clean right away.
2. **Clean**: tick what you want to clean on the left, click *Analyze* to see what it frees up, then *Clean*. Files are deleted for real, not moved to the Recycle Bin.
3. **Registry** (Windows) / **Leftovers** (Linux): *Scan for issues*, review the list, then *Fix selected*. A backup is made before every fix.
4. **Tools**: uninstall programs, software updates, drivers, startup, context menu, browser extensions, a TreeSize-style disk analyzer, duplicate finder, system restore and drive wiper.
5. **Options**: age filter for temp files, secure deletion, restore point before registry fixes, exclusions, log, and **Language / Taal**.

**License:** [MIT](LICENSE). Provided as is, without warranty.

<div align="center">
<br>
<img src="windows/SuckingSimone.png" alt="" width="64">
<br>
<sub>Gemaakt zonder bloat · Made without bloat</sub>
</div>
