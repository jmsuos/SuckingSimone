# Sucking Simone voor Linux

![Sucking Simone](SuckingSimone.png)

De Linux-versie (Mint, Ubuntu) van Sucking Simone, met dezelfde indeling als de Windows-versie.

- Geen account, licentie, upgrade-schermen, reclame of telemetrie
- Geen achtergronddienst en geen tray-icoon
- Niets extra's nodig: Python 3 en GTK staan standaard op Linux Mint
- Twee leesbare bestanden: `suckingsimone.py` (het venster) en `ss_core.py` (de logica)

## Installeren met het .deb-pakket (makkelijkst)

Download `suckingsimone_<versie>_all.deb` bij [Releases](../../../releases) en installeer het met:

```bash
sudo apt install ./suckingsimone_1.0_all.deb
```

Sucking Simone staat daarna in het menu. Verwijderen gaat met `sudo apt remove suckingsimone`. Zelf een pakket bouwen kan met `python3 bouw-deb.py 1.0`; het resultaat komt in de map `dist/`.

## Installeren vanuit de map

1. Pak de map uit naar een vaste plek, bijvoorbeeld `~/Programma's/SuckingSimone`.
2. Open een terminal in die map en voer eenmalig uit:
   ```bash
   bash installeer-snelkoppeling.sh
   ```
   Sucking Simone staat daarna in het menu en op je bureaublad, met het eigen icoon.
3. Start het programma vanuit het menu. Je kunt het ook direct starten met `./start-sucking-simone.sh`.

Start het programma als **gewone gebruiker** (dus niet met `sudo`). Voor systeemonderdelen, zoals de apt-cache, vraagt het zelf om je wachtwoord.

## Taal / Language

Sucking Simone is er in het **Nederlands** en het **Engels**. Standaard volgt het programma de taal van je systeem. Je kiest de taal zelf in **Opties → Taal / Language** en klikt dan op *Nu herstarten*.

*Sucking Simone is available in **Dutch** and **English**. By default it follows your system language. To change it, go to **Options → Language / Taal** and click *Restart now*.*

## Functies

| Tab | Wat het doet |
|---|---|
| **Overzicht** | Snelle controle: rommel, opstartprogramma's, vrije ruimte, Timeshift en beschikbare updates. Daarna met één klik opschonen. |
| **Opschonen** | **Systeem**: apt-cache, overbodige pakketten (autoremove), journal ouder dan 14 dagen, oude logbestanden, crashrapporten, `/var/tmp`, DNS-cache, oude Snap-versies en ongebruikte Flatpak-onderdelen. **Gebruiker**: prullenbak, miniaturen, eigen bestanden in `/tmp`, recente bestanden, klembord en de volledige cache. **Browsers**: Chrome, Chromium, Edge, Brave, Vivaldi, Opera en Firefox (ook de Snap- en Flatpak-versies). **Apps**: Thunderbird, Spotify, Discord, VS Code, Steam, pip, npm, Yarn en Flatpak-caches. |
| **Restanten** | De Linux-tegenhanger van *Register*. Vindt configuratieresten van verwijderde pakketten, kapotte menu-items, bureaubladsnelkoppelingen en opstartitems, verwijzingen naar verdwenen recente bestanden en kapotte symbolische koppelingen. Voor elke reparatie wordt een back-up gemaakt, die je met één knop terugzet. |
| **Extra → Programma's verwijderen** | APT-, Flatpak- en Snap-programma's verwijderen, volledig verwijderen (inclusief instellingen) of opnieuw installeren. |
| **Extra → Software-updates** | Updates via APT, Flatpak en Snap, per stuk of alles tegelijk. |
| **Extra → Stuurprogramma's** | Overzicht van apparaten en hun stuurprogramma's, plus snelkoppelingen naar Stuurprogrammabeheer, firmware-updates (fwupd) en een hardware-overzicht. |
| **Extra → Opstarten** | Autostart-programma's en gebruikersservices in- of uitschakelen en verwijderen. |
| **Extra → Contextmenu** | Acties in het rechtermuisknopmenu van Nemo in- of uitschakelen. |
| **Extra → Browser-extensies** | Extensies van Chromium-browsers en Firefox bekijken en verwijderen. |
| **Extra → Schijfanalyse** | Wat neemt ruimte in, per categorie, plus de grootste bestanden. |
| **Extra → Dubbele bestanden** | Vergelijkt op naam, grootte, datum en/of inhoud (SHA-256). Verwijderen gaat naar de prullenbak. |
| **Extra → Systeemherstel** | Timeshift-momentopnamen bekijken, maken en verwijderen. De nieuwste is altijd beschermd. |
| **Extra → Schijf wissen** | Vrije ruimte overschrijven, of een complete schijf die niet in gebruik is wissen met `shred`. |
| **Opties** | Leeftijdsfilter, veilig verwijderen, momentopname vóór het opruimen van restanten, apps automatisch sluiten, uitsluitingen en het logboek. |

Instellingen staan in `~/.config/suckingsimone`. Het logboek en de back-ups staan in `~/.local/share/suckingsimone`.

## Goed om te weten

- Updates, verwijderen en schijf wissen gebeuren zichtbaar in een terminalvenster, zodat je precies ziet wat er gebeurt.
- Bij het opschonen worden bestanden echt verwijderd. Bij *Dubbele bestanden* en *Schijfanalyse* gaan ze naar de prullenbak.
- Eigen tijdelijke bestanden in `/tmp` van het afgelopen uur worden nooit verwijderd, ook niet als het leeftijdsfilter uit staat.
- Firefox-geschiedenis en "cookies bewaren" zitten er niet in, om dezelfde reden als in de Windows-versie.
