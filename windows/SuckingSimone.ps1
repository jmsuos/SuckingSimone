#Requires -Version 5.1
<#
    Sucking Simone - een open, bloatware-vrij alternatief voor CCleaner
    -----------------------------------------------------------------
    * Geen account, geen licentie, geen telemetrie, geen advertenties
    * Geen achtergronddiensten, geen tray-icoon, geen automatische updates
    * Alles staat in dit ene script: lees zelf na wat het doet

    Functies:
      Overzicht (snelle controle), Opschonen, Register, Programma's verwijderen,
      Software-updates (winget), Stuurprogramma's, Opstarten, Contextmenu,
      Browser-extensies, Schijfanalyse, Dubbele bestanden, Systeemherstel,
      Schijf wissen, Opties (uitsluitingen, veilig verwijderen, ...)

    Instellingen, logboek en register-back-ups: %APPDATA%\SuckingSimone
#>

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName Microsoft.VisualBasic
Add-Type -AssemblyName System.Management

# =====================================================================
#  Taal / Language  (Nederlandse tekst = sleutel, $script:EN = Engelse vertaling)
# =====================================================================
$script:ScriptPath = $PSCommandPath
$script:EN = New-Object 'System.Collections.Generic.Dictionary[string,string]'
$script:EN['Sucking Simone heeft beheerdersrechten nodig om systeembestanden en het register op te schonen.'] = 'Sucking Simone needs administrator rights to clean system files and the registry.'
$script:EN['Scannen'] = 'Scanning'
$script:EN["De volgende programma's zijn nog geopend: {0}`n`nJa = nu sluiten en daarna opschonen`nNee = deze onderdelen overslaan`nAnnuleren = stoppen"] = "The following programs are still open: {0}`n`nYes = close them now and then clean`nNo = skip these items`nCancel = stop"
$script:EN['Vink eerst een of meer onderdelen aan.'] = 'Tick one or more items first.'
$script:EN["Weet je zeker dat je {0} onderdelen wilt opschonen?`nVerwijderde bestanden komen niet in de prullenbak."] = "Are you sure you want to clean {0} items?`nDeleted files do not go to the Recycle Bin."
$script:EN['Analyseren'] = 'Analyze'
$script:EN['Opschonen'] = 'Clean'
$script:EN['Wordt opgeschoond'] = 'Will be cleaned'
$script:EN['Uitgevoerd'] = 'Done'
$script:EN['Opgeschoond'] = 'Cleaned'
$script:EN['Fout: '] = 'Error: '
$script:EN['Analyse voltooid: {0} kan worden vrijgemaakt ({1:N0} bestanden).'] = 'Analysis complete: {0} can be freed ({1:N0} files).'
$script:EN['Opschonen voltooid: {0} vrijgemaakt ({1:N0} bestanden verwijderd'] = 'Cleaning complete: {0} freed ({1:N0} files deleted'
$script:EN[', {0} in gebruik en overgeslagen'] = ', {0} in use and skipped'
$script:EN['Ontbrekend gedeeld bestand'] = 'Missing shared file'
$script:EN['Programma bestaat niet meer'] = 'Program no longer exists'
$script:EN['Verwijderprogramma ontbreekt: {0}'] = 'Uninstaller missing: {0}'
$script:EN['Register (gebruiker)'] = 'Registry (user)'
$script:EN['Register (alle gebruikers)'] = 'Registry (all users)'
$script:EN['Register (32-bit)'] = 'Registry (32-bit)'
$script:EN['Opstartmap (gebruiker)'] = 'Startup folder (user)'
$script:EN['Opstartmap (alle gebruikers)'] = 'Startup folder (all users)'
$script:EN['Opstartprogramma bestaat niet meer: {0}'] = 'Startup program no longer exists: {0}'
$script:EN['Verwijst naar ontbrekend programma'] = 'Points to a missing program'
$script:EN['Map bestaat niet meer'] = 'Folder no longer exists'
$script:EN['Lettertypebestand ontbreekt: {0}'] = 'Font file missing: {0}'
$script:EN['Service-bestand ontbreekt: {0}'] = 'Service file missing: {0}'
$script:EN['Back-up van het register maken...'] = 'Backing up the registry...'
$script:EN['Register: {0} problemen opgelost, {1} mislukt. Back-up: {2}'] = 'Registry: {0} issues fixed, {1} failed. Backup: {2}'
$script:EN['Herstelpunt maken (dit kan even duren)...'] = 'Creating restore point (this may take a while)...'
$script:EN["Kon geen herstelpunt maken:`n{0}`n`nControleer of Systeembescherming aan staat voor het systeemstation."] = "Could not create a restore point:`n{0}`n`nCheck that System Protection is turned on for the system drive."
$script:EN['Herstelpunt gemaakt: {0}'] = 'Restore point created: {0}'
$script:EN['Gereed'] = 'Ready'
$script:EN['Programma-installatie'] = 'Program install'
$script:EN['Programma verwijderd'] = 'Program removed'
$script:EN['Systeemcontrolepunt'] = 'System checkpoint'
$script:EN['Stuurprogramma'] = 'Driver'
$script:EN['Instellingen gewijzigd'] = 'Settings changed'
$script:EN['Geannuleerd'] = 'Cancelled'
$script:EN['Taakplanner {0}'] = 'Task Scheduler {0}'
$script:EN['Bestanden'] = 'Files'
$script:EN['Bestanden en mappen'] = 'Files and folders'
$script:EN['Mappen'] = 'Folders'
$script:EN['Mapachtergrond'] = 'Folder background'
$script:EN['Map (Folder)'] = 'Folder'
$script:EN['Stations'] = 'Drives'
$script:EN['{0} {1} - zuigt je pc schoon'] = '{0} {1} - sucks your PC clean'
$script:EN['Overzicht'] = 'Overview'
$script:EN['Zuigt al je rommel weg. Geen account, geen licentie, geen reclame.'] = 'Sucks away all your junk. No account, no license, no ads.'
$script:EN['Snelle controle uitvoeren'] = 'Run quick check'
$script:EN['Rommel opschonen'] = 'Clean up junk'
$script:EN['Klik op "Snelle controle uitvoeren" voor een overzicht van rommel, opstartprogramma''s, updates en schijfruimte.'] = 'Click "Run quick check" for an overview of junk, startup programs, updates and disk space.'
$script:EN['Onderdeel'] = 'Item'
$script:EN['Grootte'] = 'Size'
$script:EN['Resultaat'] = 'Result'
$script:EN['Standaardselectie'] = 'Default selection'
$script:EN['Register'] = 'Registry'
$script:EN['Probleem'] = 'Problem'
$script:EN['Gegevens'] = 'Data'
$script:EN['Registersleutel'] = 'Registry key'
$script:EN['Waarde'] = 'Value'
$script:EN['Zoeken naar problemen'] = 'Scan for issues'
$script:EN['Geselecteerde oplossen'] = 'Fix selected'
$script:EN['Alles (de)selecteren'] = '(De)select all'
$script:EN['Back-up terugzetten...'] = 'Restore backup...'
$script:EN['Openen in Regedit'] = 'Open in Regedit'
$script:EN["Voor elke reparatie wordt automatisch een .reg-back-up gemaakt in:`n{0}"] = "Before every repair a .reg backup is made automatically in:`n{0}"
$script:EN['Register controleren: {0}'] = 'Checking registry: {0}'
$script:EN['Er zijn geen problemen geselecteerd.'] = 'No issues are selected.'
$script:EN["{0} registerproblemen oplossen?`nEr wordt eerst een back-up gemaakt."] = "Fix {0} registry issues?`nA backup will be made first."
$script:EN['Sucking Simone - voor registeropschoning'] = 'Sucking Simone - before registry cleanup'
$script:EN['Registerbestanden (*.reg)|*.reg'] = 'Registry files (*.reg)|*.reg'
$script:EN['De back-up is teruggezet.'] = 'The backup has been restored.'
$script:EN['Register-back-up teruggezet: {0}'] = 'Registry backup restored: {0}'
$script:EN['Terugzetten is (deels) mislukt.'] = 'Restoring (partly) failed.'
$script:EN['Extra'] = 'Tools'
$script:EN['Programma''s verwijderen'] = 'Uninstall programs'
$script:EN['Naam'] = 'Name'
$script:EN['Uitgever'] = 'Publisher'
$script:EN['Versie'] = 'Version'
$script:EN['Geinstalleerd'] = 'Installed'
$script:EN['Soort'] = 'Type'
$script:EN['Store-apps tonen'] = 'Show Store apps'
$script:EN['Verwijderen'] = 'Remove'
$script:EN['Wijzigen/Repareren'] = 'Modify/Repair'
$script:EN['Vermelding wissen'] = 'Delete entry'
$script:EN['Map openen'] = 'Open folder'
$script:EN['Vernieuwen'] = 'Refresh'
$script:EN['Zoeken:'] = 'Search:'
$script:EN['{0} programma''s'] = '{0} programs'
$script:EN['Programma''s ophalen...'] = 'Loading programs...'
$script:EN['Wil je ''{0}'' verwijderen?'] = 'Do you want to uninstall ''{0}''?'
$script:EN['Dit programma heeft geen verwijderopdracht. Gebruik eventueel "Vermelding wissen".'] = 'This program has no uninstall command. You can use "Delete entry" instead.'
$script:EN['Bezig met verwijderen van {0}...'] = 'Uninstalling {0}...'
$script:EN['Programma verwijderd: {0}'] = 'Program uninstalled: {0}'
$script:EN['Verwijderen mislukt: {0}'] = 'Uninstall failed: {0}'
$script:EN['Dit programma biedt geen wijzig- of reparatieoptie.'] = 'This program has no modify or repair option.'
$script:EN['Alleen beschikbaar voor bureaubladprogramma''s.'] = 'Only available for desktop programs.'
$script:EN["Alleen de vermelding van '{0}' uit de lijst wissen?`nHet programma zelf wordt niet verwijderd. Er wordt een back-up gemaakt."] = "Only delete the entry of '{0}' from the list?`nThe program itself is not removed. A backup will be made."
$script:EN['Programmavermelding gewist: {0} (back-up {1})'] = 'Program entry deleted: {0} (backup {1})'
$script:EN['Installatiemap onbekend.'] = 'Install folder unknown.'
$script:EN['Software-updates'] = 'Software updates'
$script:EN['Huidige versie'] = 'Current version'
$script:EN['Nieuwe versie'] = 'New version'
$script:EN['Bron'] = 'Source'
$script:EN['Controleren op updates'] = 'Check for updates'
$script:EN['Geselecteerde bijwerken'] = 'Update selected'
$script:EN['Alles bijwerken'] = 'Update all'
$script:EN['Werkt via winget (ingebouwd in Windows 10/11).'] = 'Works through winget (built into Windows 10/11).'
$script:EN['Zoeken naar software-updates (winget)...'] = 'Looking for software updates (winget)...'
$script:EN["winget is niet gevonden.`nInstalleer 'App Installer' (App-installatieprogramma) via de Microsoft Store."] = "winget was not found.`nInstall 'App Installer' from the Microsoft Store."
$script:EN['winget niet gevonden'] = 'winget not found'
$script:EN['Vink eerst een of meer programma''s aan.'] = 'Tick one or more programs first.'
$script:EN['Updates worden geinstalleerd (zie het aparte venster)...'] = 'Installing updates (see the separate window)...'
$script:EN['Software bijgewerkt: {0}'] = 'Software updated: {0}'
$script:EN['winget is niet gevonden.'] = 'winget was not found.'
$script:EN['Alle beschikbare updates installeren?'] = 'Install all available updates?'
$script:EN['Alle updates worden geinstalleerd (zie het aparte venster)...'] = 'Installing all updates (see the separate window)...'
$script:EN['Alle software bijgewerkt via winget'] = 'All software updated via winget'
$script:EN['Stuurprogramma''s'] = 'Drivers'
$script:EN['Apparaat'] = 'Device'
$script:EN['Fabrikant'] = 'Manufacturer'
$script:EN['Datum'] = 'Date'
$script:EN['Klasse'] = 'Class'
$script:EN['Lijst laden'] = 'Load list'
$script:EN['Driver-updates zoeken (Windows Update)'] = 'Find driver updates (Windows Update)'
$script:EN['Back-up van stuurprogramma''s...'] = 'Back up drivers...'
$script:EN['Apparaatbeheer'] = 'Device Manager'
$script:EN['Stuurprogramma''s ophalen...'] = 'Loading drivers...'
$script:EN['{0} stuurprogramma''s'] = '{0} drivers'
$script:EN['Kies een (lege) map voor de back-up van alle stuurprogramma''s van derden'] = 'Choose an (empty) folder for the backup of all third-party drivers'
$script:EN['Stuurprogramma''s exporteren...'] = 'Exporting drivers...'
$script:EN['Klaar.'] = 'Done.'
$script:EN['Opstarten'] = 'Startup'
$script:EN['Locatie'] = 'Location'
$script:EN['Opdracht'] = 'Command'
$script:EN['Inschakelen'] = 'Enable'
$script:EN['Uitschakelen'] = 'Disable'
$script:EN['Locatie openen'] = 'Open location'
$script:EN['Uit'] = 'Off'
$script:EN['Aan'] = 'On'
$script:EN['Opstartitem {0}: {1}'] = 'Startup item {0}: {1}'
$script:EN['ingeschakeld'] = 'enabled'
$script:EN['uitgeschakeld'] = 'disabled'
$script:EN["{0} opstartitem(s) definitief verwijderen?`nTip: uitschakelen is omkeerbaar, verwijderen niet."] = "Permanently remove {0} startup item(s)?`nTip: disabling can be undone, removing cannot."
$script:EN['Opstartitem verwijderd: {0}'] = 'Startup item removed: {0}'
$script:EN['Contextmenu'] = 'Context menu'
$script:EN['Waar'] = 'Where'
$script:EN['Omschrijving'] = 'Description'
$script:EN['Bestand'] = 'File'
$script:EN['Uitbreidingen in het klassieke rechtermuisknopmenu van Verkenner.'] = 'Extensions in the classic right-click menu of File Explorer.'
$script:EN['''{0}'' kan niet worden in- of uitgeschakeld.'] = '''{0}'' cannot be enabled or disabled.'
$script:EN['Contextmenu {0}: {1}'] = 'Context menu {0}: {1}'
$script:EN['Browser-extensies'] = 'Browser extensions'
$script:EN['Profiel'] = 'Profile'
$script:EN['Sluit de browser voordat je extensies verwijdert.'] = 'Close the browser before removing extensions.'
$script:EN['{0} extensies gevonden'] = '{0} extensions found'
$script:EN['{0} extensie(s) verwijderen?'] = 'Remove {0} extension(s)?'
$script:EN['Extensie verwijderd: {0} - {1}'] = 'Extension removed: {0} - {1}'
$script:EN['Schijfanalyse'] = 'Disk analyzer'
$script:EN['Bladeren...'] = 'Browse...'
$script:EN['Stoppen'] = 'Stop'
$script:EN['Tonen in Verkenner'] = 'Show in Explorer'
$script:EN['Naar prullenbak'] = 'Move to Recycle Bin'
$script:EN['Map:'] = 'Folder:'
$script:EN['Categorie'] = 'Category'
$script:EN['Gewijzigd'] = 'Modified'
$script:EN['Map'] = 'Folder'
$script:EN['Deze map bestaat niet.'] = 'This folder does not exist.'
$script:EN['Alles'] = 'All'
$script:EN['Analyse klaar: {0:N0} bestanden, {1}'] = 'Analysis done: {0:N0} files, {1}'
$script:EN['{0} bestand(en) naar de prullenbak verplaatsen?'] = 'Move {0} file(s) to the Recycle Bin?'
$script:EN['Dubbele bestanden'] = 'Duplicate finder'
$script:EN['Inhoud'] = 'Content'
$script:EN['Verborgen/systeem overslaan'] = 'Skip hidden/system'
$script:EN['Zoeken'] = 'Search'
$script:EN['Vergelijk op:'] = 'Match by:'
$script:EN['Alles behalve de eerste selecteren'] = 'Select all but the first'
$script:EN['Selectie wissen'] = 'Clear selection'
$script:EN['Geselecteerde naar prullenbak'] = 'Move selected to Recycle Bin'
$script:EN['Kies minstens een vergelijkingscriterium.'] = 'Choose at least one match criterion.'
$script:EN['Bestanden verzamelen'] = 'Collecting files'
$script:EN['Inhoud vergelijken: groep {0} van {1}'] = 'Comparing content: group {0} of {1}'
$script:EN['Groep {0}: {1} x {2}'] = 'Group {0}: {1} x {2}'
$script:EN['Vink eerst de bestanden aan die weg mogen.'] = 'First tick the files that can go.'
$script:EN['In ''{0}'' zijn ALLE exemplaren geselecteerd. Toch doorgaan?'] = 'In ''{0}'' ALL copies are selected. Continue anyway?'
$script:EN['Dubbele bestanden: {0} naar prullenbak'] = 'Duplicate files: {0} moved to Recycle Bin'
$script:EN['Systeemherstel'] = 'System restore'
$script:EN['Datum en tijd'] = 'Date and time'
$script:EN['Nr.'] = 'No.'
$script:EN['Herstelpunt maken'] = 'Create restore point'
$script:EN['Systeemherstel openen'] = 'Open System Restore'
$script:EN['Systeembescherming...'] = 'System Protection...'
$script:EN['Geen herstelpunten gevonden (of Systeembescherming staat uit).'] = 'No restore points found (or System Protection is off).'
$script:EN['Omschrijving van het herstelpunt:'] = 'Restore point description:'
$script:EN['Handmatig herstelpunt (Sucking Simone)'] = 'Manual restore point (Sucking Simone)'
$script:EN['Het meest recente herstelpunt kan niet worden verwijderd (veiligheidsmaatregel).'] = 'The most recent restore point cannot be deleted (safety measure).'
$script:EN['{0} herstelpunt(en) verwijderen?'] = 'Delete {0} restore point(s)?'
$script:EN['Herstelpunt verwijderd: {0}'] = 'Restore point deleted: {0}'
$script:EN['{0} herstelpunt(en) konden niet aan een schaduwkopie worden gekoppeld en zijn niet verwijderd.'] = '{0} restore point(s) could not be matched to a shadow copy and were not deleted.'
$script:EN['Schijf wissen'] = 'Drive wiper'
$script:EN["Overschrijf vrije ruimte zodat eerder verwijderde bestanden niet meer te herstellen zijn, of wis een complete (niet-systeem) schijf.`n"] = "Overwrite free space so previously deleted files can no longer be recovered, or wipe an entire (non-system) drive.`n"
$script:EN['Let op: bij SSD''s is ''Vrije ruimte'' minder zinvol; TRIM regelt dit meestal al. Hele schijf wissen is ONOMKEERBAAR.'] = 'Note: on SSDs ''Free space'' is less useful; TRIM usually takes care of this already. Wiping an entire drive CANNOT be undone.'
$script:EN['Alleen vrije ruimte (cipher /w, 3 doorgangen: 0x00, 0xFF, willekeurig)'] = 'Free space only (cipher /w, 3 passes: 0x00, 0xFF, random)'
$script:EN['Hele schijf (volledig formatteren met nullen, kies aantal doorgangen)'] = 'Entire drive (full format with zeros, choose number of passes)'
$script:EN['Doorgangen (hele schijf):'] = 'Passes (entire drive):'
$script:EN['Wissen starten'] = 'Start wiping'
$script:EN['Stations vernieuwen'] = 'Refresh drives'
$script:EN['Station:'] = 'Drive:'
$script:EN['Lokaal station'] = 'Local disk'
$script:EN['Vrije ruimte op {0} overschrijven? Dit kan lang duren. Bestaande bestanden blijven intact.'] = 'Overwrite free space on {0}? This can take a long time. Existing files stay intact.'
$script:EN['Vrije ruimte wissen gestart op {0}'] = 'Free space wipe started on {0}'
$script:EN['Het Windows-station kan niet volledig worden gewist.'] = 'The Windows drive cannot be wiped entirely.'
$script:EN["ALLE GEGEVENS op station {0}: worden onherroepelijk vernietigd.`n`nTyp de stationsletter ({0}) ter bevestiging:"] = "ALL DATA on drive {0}: will be destroyed permanently.`n`nType the drive letter ({0}) to confirm:"
$script:EN['Geannuleerd.'] = 'Cancelled.'
$script:EN['Doorgang {0} van {1} - station {2}: wordt volledig overschreven...'] = 'Pass {0} of {1} - drive {2}: is being overwritten completely...'
$script:EN['Druk op Enter om te sluiten'] = 'Press Enter to close'
$script:EN['Hele schijf wissen gestart op {0}: ({1} doorgangen)'] = 'Entire drive wipe started on {0}: ({1} passes)'
$script:EN['Opties'] = 'Options'
$script:EN['Tijdelijke Windows-bestanden alleen verwijderen als ze ouder zijn dan 24 uur (aanbevolen)'] = 'Only delete temporary Windows files older than 24 hours (recommended)'
$script:EN['Veilig verwijderen: bestanden eerst overschrijven met nullen (trager)'] = 'Secure deletion: overwrite files with zeros first (slower)'
$script:EN['Systeemherstelpunt maken voordat registerproblemen worden opgelost'] = 'Create a system restore point before fixing registry issues'
$script:EN['Geopende browsers/apps automatisch sluiten bij opschonen (zonder te vragen)'] = 'Automatically close open browsers/apps when cleaning (without asking)'
$script:EN['Uitsluitingen (deze mappen/bestanden worden nooit opgeschoond):'] = 'Exclusions (these folders/files are never cleaned):'
$script:EN['Map toevoegen...'] = 'Add folder...'
$script:EN['Bestand toevoegen...'] = 'Add file...'
$script:EN['Logboek openen'] = 'Open log'
$script:EN['Back-upmap openen'] = 'Open backup folder'
$script:EN["Sucking Simone {0} - geen account, geen licentie, geen telemetrie, geen advertenties.`nInstellingen: {1}"] = "Sucking Simone {0} - no account, no license, no telemetry, no ads.`nSettings: {1}"
$script:EN['Automatisch (systeemtaal)'] = 'Automatic (system language)'
$script:EN['Nu herstarten'] = 'Restart now'
$script:EN['Taal / Language:'] = 'Language / Taal:'
$script:EN['De nieuwe taal wordt gebruikt na een herstart.'] = 'The new language will be used after a restart.'
$script:EN['Logboek aangemaakt'] = 'Log created'
$script:EN['Rommel meten...'] = 'Measuring junk...'
$script:EN['Rommel (geselecteerde onderdelen):   {0}'] = 'Junk (selected items):   {0}'
$script:EN['Opstartprogramma''s tellen...'] = 'Counting startup programs...'
$script:EN['Opstartprogramma''s ingeschakeld:   {0}  (plus {1} geplande taken van derden)'] = 'Startup programs enabled:   {0}  (plus {1} third-party scheduled tasks)'
$script:EN['  <- weinig ruimte!'] = '  <- low on space!'
$script:EN['Station {0}  {1} vrij van {2} ({3}%){4}'] = 'Drive {0}  {1} free of {2} ({3}%){4}'
$script:EN['Laatste herstelpunt:   {0}'] = 'Last restore point:   {0}'
$script:EN['Laatste herstelpunt:   geen gevonden'] = 'Last restore point:   none found'
$script:EN['Software-updates zoeken (winget)...'] = 'Looking for software updates (winget)...'
$script:EN['Software-updates:   winget niet beschikbaar'] = 'Software updates:   winget not available'
$script:EN['Software-updates beschikbaar:   {0}'] = 'Software updates available:   {0}'
$script:EN['Snelle controle voltooid'] = 'Quick check completed'
$script:EN['Tijdelijke bestanden (gebruiker)'] = 'Temporary files (user)'
$script:EN['Tijdelijke bestanden (Windows)'] = 'Temporary files (Windows)'
$script:EN['Prullenbak legen'] = 'Empty Recycle Bin'
$script:EN['Miniatuur- en pictogramcache'] = 'Thumbnail and icon cache'
$script:EN['Internetcache (INetCache)'] = 'Internet cache (INetCache)'
$script:EN['Windows-foutrapportage'] = 'Windows Error Reporting'
$script:EN['Geheugendumps'] = 'Memory dumps'
$script:EN['DirectX/GPU-shadercache'] = 'DirectX/GPU shader cache'
$script:EN['Windows-logbestanden'] = 'Windows log files'
$script:EN['Windows Update-downloadcache'] = 'Windows Update download cache'
$script:EN['Delivery Optimization-cache'] = 'Delivery Optimization cache'
$script:EN['Prefetch-gegevens'] = 'Prefetch data'
$script:EN['Windows bouwt Prefetch opnieuw op; de eerste starts van programma''s kunnen daarna iets trager zijn.'] = 'Windows rebuilds Prefetch; the first starts of programs may be slightly slower afterwards.'
$script:EN['Recente documenten'] = 'Recent documents'
$script:EN['Jumplists (taakbalk)'] = 'Jump lists (taskbar)'
$script:EN['DNS-cache'] = 'DNS cache'
$script:EN['Klembord'] = 'Clipboard'
$script:EN['Windows-gebeurtenislogboeken'] = 'Windows event logs'
$script:EN['Gebeurtenislogboeken zijn nuttig bij het oplossen van problemen. Weet je zeker dat je ze wilt wissen?'] = 'Event logs are useful for troubleshooting. Are you sure you want to clear them?'
$script:EN['Door cookies te verwijderen word je op (bijna) alle websites uitgelogd.'] = 'Deleting cookies will sign you out of (almost) all websites.'
$script:EN['Je open tabbladen worden bij de volgende start niet meer hersteld.'] = 'Your open tabs will not be restored the next time you start the browser.'
$script:EN['Internetcache'] = 'Internet cache'
$script:EN['Geschiedenis en downloadlijst'] = 'History and download list'
$script:EN['Sessie (open tabbladen)'] = 'Session (open tabs)'
$script:EN['Formuliergeschiedenis'] = 'Form history'
$script:EN['Toepassingen'] = 'Applications'
$script:EN['Steam (webcache)'] = 'Steam (web cache)'
$script:EN['Microsoft Office (documentcache)'] = 'Microsoft Office (document cache)'
$script:EN['NVIDIA (installatieresten)'] = 'NVIDIA (installer leftovers)'
$script:EN['Gedeelde DLL''s'] = 'Shared DLLs'
$script:EN['Toepassingspaden'] = 'Application paths'
$script:EN['Programma-installaties'] = 'Program installations'
$script:EN['Opstartvermeldingen'] = 'Startup entries'
$script:EN['MUI-cache'] = 'MUI cache'
$script:EN['Installer-mappen'] = 'Installer folders'
$script:EN['Lettertypen'] = 'Fonts'
$script:EN['Windows-services'] = 'Windows services'
$script:EN['Gedeelde DLL''s (SharedDLLs)'] = 'Shared DLLs (SharedDLLs)'
$script:EN['Toepassingspaden (App Paths)'] = 'Application paths (App Paths)'
$script:EN['Programma-installaties (Uninstall)'] = 'Program installations (Uninstall)'
$script:EN['Opstartvermeldingen (Run)'] = 'Startup entries (Run)'
$script:EN['Windows-services (geavanceerd)'] = 'Windows services (advanced)'
$script:EN['Afbeeldingen'] = 'Images'
$script:EN['Muziek'] = 'Music'
$script:EN['Documenten'] = 'Documents'
$script:EN['Archieven'] = 'Archives'
$script:EN['E-mail'] = 'Email'
$script:EN['Programma''s'] = 'Programs'
$script:EN['Overig'] = 'Other'
$script:EN['Bureaublad'] = 'Desktop'
$script:EN['Store-app'] = 'Store app'
$script:EN['Klaar. Dit venster sluit over 5 seconden.'] = 'Done. This window will close in 5 seconds.'
$script:EN['{0}... {1:N0} bestanden ({2})'] = '{0}... {1:N0} files ({2})'
$script:EN["Kon '{0}' niet wijzigen: {1}"] = "Could not change '{0}': {1}"
$script:EN["Kon '{0}' niet verwijderen: {1}"] = "Could not remove '{0}': {1}"
$script:EN['{0} groepen met dubbele bestanden, {1} te winnen'] = '{0} groups of duplicate files, {1} to gain'
$script:EN['{0} {1} - {2} vrij van {3}'] = '{0} {1} - {2} free of {3}'
function Get-SystemLang {
    try { if ((Get-UICulture).TwoLetterISOLanguageName -eq 'nl' -or (Get-Culture).TwoLetterISOLanguageName -eq 'nl') { return 'nl' } } catch { }
    return 'en'
}
$script:Lang = Get-SystemLang
function T([string]$s) {
    if ($script:Lang -eq 'en' -and $s -and $script:EN.ContainsKey($s)) { return $script:EN[$s] }
    return $s
}

# =====================================================================
#  Beheerdersrechten / STA / 64-bit
# =====================================================================
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$isAdmin  = (New-Object Security.Principal.WindowsPrincipal($identity)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$isSta    = [Threading.Thread]::CurrentThread.GetApartmentState() -eq [Threading.ApartmentState]::STA
$needs64  = [Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess
if (-not $isAdmin -or -not $isSta -or $needs64) {
    $psExe = Join-Path $env:windir 'System32\WindowsPowerShell\v1.0\powershell.exe'
    if ($needs64) { $psExe = Join-Path $env:windir 'Sysnative\WindowsPowerShell\v1.0\powershell.exe' }
    $argLine = "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$PSCommandPath`""
    try {
        if ($isAdmin) { Start-Process -FilePath $psExe -ArgumentList $argLine }
        else { Start-Process -FilePath $psExe -ArgumentList $argLine -Verb RunAs }
    } catch {
        [void][Windows.Forms.MessageBox]::Show((T 'Sucking Simone heeft beheerdersrechten nodig om systeembestanden en het register op te schonen.'), 'Sucking Simone', 'OK', 'Warning')
    }
    exit
}

[Windows.Forms.Application]::EnableVisualStyles()

# =====================================================================
#  Paden, instellingen, logboek
# =====================================================================
$script:AppName      = 'Sucking Simone'
$script:AppVersion   = '1.0'
$script:AppDir       = Join-Path $env:APPDATA 'SuckingSimone'
$oldDir = Join-Path $env:APPDATA 'Schoonmaker'
if ((Test-Path -LiteralPath $oldDir) -and -not (Test-Path -LiteralPath $script:AppDir)) {
    try { Copy-Item -LiteralPath $oldDir -Destination $script:AppDir -Recurse -Force } catch { }   # oude instellingen meenemen
}
$script:Here         = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $PSCommandPath }
$script:IconFile     = Join-Path $script:Here 'SuckingSimone.ico'
$script:LogoFile     = Join-Path $script:Here 'SuckingSimone.png'
$script:BackupDir    = Join-Path $script:AppDir 'Back-ups'
$script:LogFile      = Join-Path $script:AppDir 'logboek.txt'
$script:SettingsFile = Join-Path $script:AppDir 'instellingen.json'
New-Item -ItemType Directory -Force -Path $script:BackupDir | Out-Null

$script:Opt = [ordered]@{
    AgeFilter             = $true    # Windows-tijdelijke bestanden alleen ouder dan 24 uur
    Secure                = $false   # bestanden overschrijven voor verwijderen
    RestorePointBeforeReg = $false   # herstelpunt maken voor registeropschoning
    AutoClose             = $false   # browsers/apps automatisch sluiten
    Exclusions            = @()      # mappen/bestanden die nooit worden opgeschoond
    Selected              = $null    # aangevinkte onderdelen (null = standaard)
    Lang                  = 'auto'   # auto / nl / en
}
if (Test-Path -LiteralPath $script:SettingsFile) {
    try {
        $j = Get-Content -LiteralPath $script:SettingsFile -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($p in $j.PSObject.Properties) { $script:Opt[$p.Name] = $p.Value }
    } catch { }
}
$script:Opt.Exclusions = @($script:Opt.Exclusions | Where-Object { $_ })
if ($script:Opt.Lang -eq 'nl' -or $script:Opt.Lang -eq 'en') { $script:Lang = [string]$script:Opt.Lang }
if ($null -ne $script:Opt.Selected) { $script:Opt.Selected = @($script:Opt.Selected) }

function Save-Settings {
    try {
        [pscustomobject]$script:Opt | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $script:SettingsFile -Encoding UTF8
    } catch { }
}

function Write-Log([string]$Text) {
    try { Add-Content -LiteralPath $script:LogFile -Value ("{0}  {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Text) -Encoding UTF8 } catch { }
}

# =====================================================================
#  Algemene hulpfuncties
# =====================================================================
function Format-Size([double]$Bytes) {
    if ($Bytes -lt 0)    { return '-' }
    if ($Bytes -ge 1TB)  { return ('{0:N2} TB' -f ($Bytes / 1TB)) }
    if ($Bytes -ge 1GB)  { return ('{0:N2} GB' -f ($Bytes / 1GB)) }
    if ($Bytes -ge 1MB)  { return ('{0:N1} MB' -f ($Bytes / 1MB)) }
    if ($Bytes -ge 1KB)  { return ('{0:N0} KB' -f ($Bytes / 1KB)) }
    return ('{0:N0} B' -f $Bytes)
}

function Show-Info([string]$Text)  { [void][Windows.Forms.MessageBox]::Show($Text, $script:AppName, 'OK', 'Information') }
function Show-Warn([string]$Text)  { [void][Windows.Forms.MessageBox]::Show($Text, $script:AppName, 'OK', 'Warning') }
function Confirm-Action([string]$Text) {
    return ([Windows.Forms.MessageBox]::Show($Text, $script:AppName, 'YesNo', 'Question') -eq [Windows.Forms.DialogResult]::Yes)
}

function Set-Status([string]$Text) {
    if ($script:lblStatus) { $script:lblStatus.Text = $Text }
    [Windows.Forms.Application]::DoEvents()
}

function Set-Progress([int]$Value, [int]$Max) {
    if (-not $script:pbStatus) { return }
    if ($Max -le 0) { $script:pbStatus.Value = 0; $script:pbStatus.Visible = $false; return }
    $script:pbStatus.Visible = $true
    $script:pbStatus.Maximum = $Max
    $script:pbStatus.Value = [Math]::Min([Math]::Max($Value, 0), $Max)
}

function Test-Excluded([string]$Path) {
    foreach ($e in $script:Opt.Exclusions) {
        if ($e -and $Path.StartsWith([string]$e, [StringComparison]::OrdinalIgnoreCase)) { return $true }
    }
    return $false
}

function Open-InExplorer([string]$Path) {
    if (-not $Path) { return }
    if (Test-Path -LiteralPath $Path -PathType Leaf) { Start-Process explorer.exe "/select,`"$Path`"" }
    elseif (Test-Path -LiteralPath $Path) { Start-Process explorer.exe "`"$Path`"" }
}

function Open-RegeditAt([string]$Key) {
    try {
        $k = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Applets\Regedit'
        if (-not (Test-Path $k)) { New-Item -Path $k -Force | Out-Null }
        Set-ItemProperty -Path $k -Name LastKey -Value ("Computer\" + $Key)
        Start-Process regedit.exe '-m'
    } catch { }
}

function Remove-ToRecycleBin([string]$Path) {
    [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($Path, 'OnlyErrorDialogs', 'SendToRecycleBin')
}

function Get-RegBase([string]$Hive) {
    switch ($Hive) {
        'HKEY_LOCAL_MACHINE' { return [Microsoft.Win32.Registry]::LocalMachine }
        'HKEY_CURRENT_USER'  { return [Microsoft.Win32.Registry]::CurrentUser }
        'HKEY_CLASSES_ROOT'  { return [Microsoft.Win32.Registry]::ClassesRoot }
        'HKEY_USERS'         { return [Microsoft.Win32.Registry]::Users }
    }
    return $null
}

function Open-RegKey([string]$Full, [bool]$Write = $false) {
    $parts = $Full -split '\\', 2
    $base = Get-RegBase $parts[0]
    if (-not $base) { return $null }
    if ($parts.Count -lt 2 -or -not $parts[1]) { return $base }
    try { return $base.OpenSubKey($parts[1], $Write) } catch { return $null }
}

function New-LVItem([object[]]$Cols) {
    $li = New-Object Windows.Forms.ListViewItem([string]$Cols[0])
    for ($i = 1; $i -lt $Cols.Count; $i++) { [void]$li.SubItems.Add([string]$Cols[$i]) }
    return $li
}

# Snelle recursieve bestandswandeling (slaat junctions/symlinks over)
$script:CancelWalk = $false
function Invoke-FileWalk([string]$Root, [scriptblock]$OnFile, [string]$Label = (T 'Scannen')) {
    $script:CancelWalk = $false
    $stack = New-Object System.Collections.Generic.Stack[string]
    $stack.Push($Root)
    $n = 0
    while ($stack.Count -gt 0 -and -not $script:CancelWalk) {
        $d = $stack.Pop()
        $di = New-Object IO.DirectoryInfo($d)
        try {
            foreach ($f in $di.EnumerateFiles()) {
                & $OnFile $f
                $n++
                if (($n % 400) -eq 0) {
                    Set-Status ((T '{0}... {1:N0} bestanden ({2})') -f $Label, $n, $d)
                    if ($script:CancelWalk) { break }
                }
            }
        } catch { }
        try {
            foreach ($s in $di.EnumerateDirectories()) {
                if (-not ($s.Attributes -band [IO.FileAttributes]::ReparsePoint)) { $stack.Push($s.FullName) }
            }
        } catch { }
    }
    return $n
}

# =====================================================================
#  OPSCHONEN - definitie van onderdelen
# =====================================================================
$script:CleanItems = New-Object System.Collections.ArrayList

function Test-AnyPathExists([string[]]$Paths) {
    foreach ($p in $Paths) {
        $x = [Environment]::ExpandEnvironmentVariables($p)
        if ($x.EndsWith('\*')) { $probe = $x.Substring(0, $x.Length - 2) } else { $probe = Split-Path -Path $x -Parent }
        if ($probe -and (Test-Path -Path $probe)) { return $true }
    }
    return $false
}

function Add-CleanItem {
    param(
        [string]$Cat, [string]$Name, [string[]]$Paths = @(), [bool]$Default = $true,
        [string[]]$Proc = @(), [bool]$Age = $false, [scriptblock]$Action = $null,
        [string]$Warn = $null, [string[]]$Services = @(), [bool]$Detect = $false
    )
    if ($Detect -and -not (Test-AnyPathExists $Paths)) { return }
    [void]$script:CleanItems.Add([pscustomobject]@{
        Key = "$Cat|$Name"; Cat = $Cat; Name = $Name; Paths = $Paths; Default = $Default; Proc = $Proc
        Age = $Age; Action = $Action; Warn = $Warn; Services = $Services
    })
}

function Join-Rel([string[]]$Roots, [string[]]$Rels) {
    $o = New-Object System.Collections.Generic.List[string]
    foreach ($r in $Roots) { foreach ($x in $Rels) { $o.Add("$r\$x") } }
    return , $o.ToArray()
}

# ---- Windows ----
$W = 'Windows'
Add-CleanItem $W 'Tijdelijke bestanden (gebruiker)' @('%TEMP%\*') -Age $true
Add-CleanItem $W 'Tijdelijke bestanden (Windows)'  @('%WINDIR%\Temp\*') -Age $true

$sid = $identity.User.Value
$rbPaths = @([IO.DriveInfo]::GetDrives() | Where-Object { $_.DriveType -eq 'Fixed' -and $_.IsReady } |
    ForEach-Object { "$($_.RootDirectory.FullName)`$Recycle.Bin\$sid\`$*" })
Add-CleanItem $W 'Prullenbak legen' $rbPaths -Action { param($i) Clear-RecycleBin -Force -ErrorAction SilentlyContinue }

Add-CleanItem $W 'Miniatuur- en pictogramcache' @(
    '%LOCALAPPDATA%\Microsoft\Windows\Explorer\thumbcache_*.db',
    '%LOCALAPPDATA%\Microsoft\Windows\Explorer\iconcache_*.db')
Add-CleanItem $W 'Internetcache (INetCache)' @('%LOCALAPPDATA%\Microsoft\Windows\INetCache\*')
Add-CleanItem $W 'Windows-foutrapportage' @(
    '%PROGRAMDATA%\Microsoft\Windows\WER\ReportArchive\*',
    '%PROGRAMDATA%\Microsoft\Windows\WER\ReportQueue\*',
    '%PROGRAMDATA%\Microsoft\Windows\WER\Temp\*',
    '%LOCALAPPDATA%\Microsoft\Windows\WER\*')
Add-CleanItem $W 'Geheugendumps' @('%WINDIR%\MEMORY.DMP', '%WINDIR%\Minidump\*', '%LOCALAPPDATA%\CrashDumps\*')
Add-CleanItem $W 'DirectX/GPU-shadercache' @(
    '%LOCALAPPDATA%\D3DSCache\*', '%LOCALAPPDATA%\NVIDIA\DXCache\*', '%LOCALAPPDATA%\NVIDIA\GLCache\*',
    '%LOCALAPPDATA%\AMD\DxCache\*', '%LOCALAPPDATA%\AMD\GLCache\*', '%LOCALAPPDATA%\Intel\ShaderCache\*')
Add-CleanItem $W 'Windows-logbestanden' @(
    '%WINDIR%\Logs\CBS\*.log', '%WINDIR%\Logs\DISM\*.log', '%WINDIR%\Logs\MoSetup\*.log',
    '%WINDIR%\Panther\*.log', '%WINDIR%\*.log', '%WINDIR%\Debug\*.log') -Age $true
Add-CleanItem $W 'Windows Update-downloadcache' @('%WINDIR%\SoftwareDistribution\Download\*') -Default $false -Services @('wuauserv', 'bits')
Add-CleanItem $W 'Delivery Optimization-cache' @('%WINDIR%\ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Cache\*') -Default $false -Action {
    param($i)
    if (Get-Command Delete-DeliveryOptimizationCache -ErrorAction SilentlyContinue) { Delete-DeliveryOptimizationCache -Force -ErrorAction SilentlyContinue }
    else { [void](Remove-ItemFiles $i) }
}
Add-CleanItem $W 'Prefetch-gegevens' @('%WINDIR%\Prefetch\*.pf') -Default $false -Warn 'Windows bouwt Prefetch opnieuw op; de eerste starts van programma''s kunnen daarna iets trager zijn.'
Add-CleanItem $W 'Recente documenten' @('%APPDATA%\Microsoft\Windows\Recent\*.lnk') -Default $false
Add-CleanItem $W 'Jumplists (taakbalk)' @('%APPDATA%\Microsoft\Windows\Recent\AutomaticDestinations\*', '%APPDATA%\Microsoft\Windows\Recent\CustomDestinations\*') -Default $false
Add-CleanItem $W 'DNS-cache' @() -Action { param($i) try { Clear-DnsClientCache -ErrorAction Stop } catch { & ipconfig.exe /flushdns | Out-Null } }
Add-CleanItem $W 'Klembord' @() -Default $false -Action { param($i) [Windows.Forms.Clipboard]::Clear() }
Add-CleanItem $W 'Windows-gebeurtenislogboeken' @() -Default $false -Warn 'Gebeurtenislogboeken zijn nuttig bij het oplossen van problemen. Weet je zeker dat je ze wilt wissen?' -Action {
    param($i)
    $sess = [System.Diagnostics.Eventing.Reader.EventLogSession]::GlobalSession
    foreach ($log in $sess.GetLogNames()) { try { $sess.ClearLog($log) } catch { } }
}

# ---- Browsers (Chromium) ----
$script:ChromiumBrowsers = @(
    @{ N = 'Google Chrome';  D = '%LOCALAPPDATA%\Google\Chrome\User Data';              P = 'chrome';  Single = $false },
    @{ N = 'Microsoft Edge'; D = '%LOCALAPPDATA%\Microsoft\Edge\User Data';             P = 'msedge';  Single = $false },
    @{ N = 'Brave';          D = '%LOCALAPPDATA%\BraveSoftware\Brave-Browser\User Data'; P = 'brave';   Single = $false },
    @{ N = 'Vivaldi';        D = '%LOCALAPPDATA%\Vivaldi\User Data';                    P = 'vivaldi'; Single = $false },
    @{ N = 'Opera';          D = '%APPDATA%\Opera Software\Opera Stable';                P = 'opera';   Single = $true },
    @{ N = 'Opera GX';       D = '%APPDATA%\Opera Software\Opera GX Stable';             P = 'opera';   Single = $true }
)
$msgCookies = 'Door cookies te verwijderen word je op (bijna) alle websites uitgelogd.'
$msgSession = 'Je open tabbladen worden bij de volgende start niet meer hersteld.'
foreach ($b in $script:ChromiumBrowsers) {
    if ($b.Single) { $roots = @($b.D, ($b.D -replace '%APPDATA%', '%LOCALAPPDATA%')) } else { $roots = @("$($b.D)\*") }
    if (-not (Test-Path -Path ([Environment]::ExpandEnvironmentVariables($b.D)))) { continue }
    Add-CleanItem $b.N 'Internetcache' (Join-Rel $roots @('Cache\*', 'Code Cache\*', 'GPUCache\*', 'Service Worker\CacheStorage\*', 'Service Worker\ScriptCache\*', 'DawnCache\*', 'DawnGraphiteCache\*', 'DawnWebGPUCache\*')) -Proc @($b.P)
    Add-CleanItem $b.N 'Geschiedenis en downloadlijst' (Join-Rel $roots @('History', 'History-journal', 'Visited Links', 'Top Sites', 'Top Sites-journal', 'Shortcuts', 'Shortcuts-journal')) -Default $false -Proc @($b.P)
    Add-CleanItem $b.N 'Cookies' (Join-Rel $roots @('Network\Cookies', 'Network\Cookies-journal', 'Cookies', 'Cookies-journal')) -Default $false -Proc @($b.P) -Warn $msgCookies
    Add-CleanItem $b.N 'Sessie (open tabbladen)' (Join-Rel $roots @('Sessions\*', 'Current Session', 'Current Tabs', 'Last Session', 'Last Tabs')) -Default $false -Proc @($b.P) -Warn $msgSession
}

# ---- Firefox ----
$ffRoots = @('%APPDATA%\Mozilla\Firefox\Profiles\*', '%LOCALAPPDATA%\Mozilla\Firefox\Profiles\*')
if (Test-Path -Path ([Environment]::ExpandEnvironmentVariables('%APPDATA%\Mozilla\Firefox\Profiles'))) {
    $F = 'Mozilla Firefox'
    Add-CleanItem $F 'Internetcache' (Join-Rel $ffRoots @('cache2\*', 'startupCache\*', 'thumbnails\*', 'jumpListCache\*', 'shader-cache\*')) -Proc @('firefox')
    Add-CleanItem $F 'Cookies' (Join-Rel $ffRoots @('cookies.sqlite', 'cookies.sqlite-wal', 'cookies.sqlite-shm')) -Default $false -Proc @('firefox') -Warn $msgCookies
    Add-CleanItem $F 'Formuliergeschiedenis' (Join-Rel $ffRoots @('formhistory.sqlite')) -Default $false -Proc @('firefox')
    Add-CleanItem $F 'Sessie (open tabbladen)' (Join-Rel $ffRoots @('sessionstore.jsonlz4', 'sessionstore-backups\*')) -Default $false -Proc @('firefox') -Warn $msgSession
}

# ---- Toepassingen (alleen als ze geinstalleerd zijn) ----
$A = 'Toepassingen'
Add-CleanItem $A 'Microsoft Teams (cache)' @(
    '%APPDATA%\Microsoft\Teams\Cache\*', '%APPDATA%\Microsoft\Teams\Code Cache\*', '%APPDATA%\Microsoft\Teams\GPUCache\*',
    '%LOCALAPPDATA%\Packages\MSTeams_8wekyb3d8bbwe\LocalCache\Microsoft\MSTeams\EBWebView\Default\Cache\*',
    '%LOCALAPPDATA%\Packages\MSTeams_8wekyb3d8bbwe\LocalCache\Microsoft\MSTeams\EBWebView\Default\Code Cache\*') -Proc @('ms-teams', 'Teams') -Detect $true
Add-CleanItem $A 'Discord (cache)' @('%APPDATA%\discord\Cache\*', '%APPDATA%\discord\Code Cache\*', '%APPDATA%\discord\GPUCache\*') -Proc @('Discord') -Detect $true
Add-CleanItem $A 'Spotify (cache)' @('%LOCALAPPDATA%\Spotify\Storage\*', '%LOCALAPPDATA%\Spotify\Data\*') -Proc @('Spotify') -Detect $true
Add-CleanItem $A 'Steam (webcache)' @('%LOCALAPPDATA%\Steam\htmlcache\*') -Proc @('steam', 'steamwebhelper') -Detect $true
Add-CleanItem $A 'Visual Studio Code (cache)' @('%APPDATA%\Code\Cache\*', '%APPDATA%\Code\CachedData\*', '%APPDATA%\Code\Code Cache\*', '%APPDATA%\Code\GPUCache\*') -Proc @('Code') -Detect $true
Add-CleanItem $A 'Microsoft Office (documentcache)' @('%LOCALAPPDATA%\Microsoft\Office\16.0\OfficeFileCache\*') -Default $false -Proc @('WINWORD', 'EXCEL', 'POWERPNT', 'OUTLOOK') -Detect $true
Add-CleanItem $A 'Java (cache)' @('%USERPROFILE%\AppData\LocalLow\Sun\Java\Deployment\cache\*') -Detect $true
Add-CleanItem $A 'NVIDIA (installatieresten)' @('%PROGRAMDATA%\NVIDIA Corporation\Downloader\*', '%PROGRAMDATA%\NVIDIA Corporation\NetService\*') -Detect $true

# =====================================================================
#  OPSCHONEN - engine
# =====================================================================
function Get-ItemFiles($Item) {
    $files = New-Object System.Collections.Generic.List[IO.FileInfo]
    $dirs  = New-Object System.Collections.Generic.List[string]
    $cut = $null
    if ($Item.Age -and $script:Opt.AgeFilter) { $cut = (Get-Date).AddHours(-24) }
    foreach ($p in $Item.Paths) {
        $x = [Environment]::ExpandEnvironmentVariables($p)
        $targets = @(Get-Item -Path $x -Force -ErrorAction SilentlyContinue)
        foreach ($t in $targets) {
            if ($null -eq $t) { continue }
            if (Test-Excluded $t.FullName) { continue }
            if ($t.PSIsContainer) {
                if ($t.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
                $dirs.Add($t.FullName)
                foreach ($f in @(Get-ChildItem -LiteralPath $t.FullName -Recurse -Force -File -ErrorAction SilentlyContinue)) {
                    if ($cut -and $f.LastWriteTime -gt $cut) { continue }
                    if ($script:Opt.Exclusions.Count -gt 0 -and (Test-Excluded $f.FullName)) { continue }
                    $files.Add($f)
                }
            } elseif ($t -is [IO.FileInfo]) {
                if ($cut -and $t.LastWriteTime -gt $cut) { continue }
                $files.Add($t)
            }
        }
        [Windows.Forms.Application]::DoEvents()
    }
    $sum = 0L
    foreach ($f in $files) { $sum += $f.Length }
    return [pscustomobject]@{ Files = $files; Dirs = $dirs; Bytes = $sum }
}

function Invoke-SecureOverwrite([string]$Path, [long]$Length) {
    $fs = $null
    try {
        $fs = [IO.File]::Open($Path, 'Open', 'Write', 'None')
        $buf = New-Object byte[] 65536
        $left = $Length
        while ($left -gt 0) {
            $n = [int][Math]::Min([long]$left, [long]65536)
            $fs.Write($buf, 0, $n)
            $left -= $n
        }
        $fs.Flush()
    } catch { } finally { if ($fs) { $fs.Close() } }
}

function Remove-EmptyDirs([string]$Dir) {
    $sub = @(Get-ChildItem -LiteralPath $Dir -Recurse -Force -Directory -ErrorAction SilentlyContinue |
        Where-Object { -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) } |
        Sort-Object { $_.FullName.Length } -Descending)
    foreach ($s in $sub) { try { [IO.Directory]::Delete($s.FullName, $false) } catch { } }
    try { [IO.Directory]::Delete($Dir, $false) } catch { }
}

function Remove-ItemFiles($Item) {
    $r = Get-ItemFiles $Item
    $bytes = 0L; $count = 0; $failed = 0
    foreach ($f in $r.Files) {
        try {
            if ($f.Attributes -band [IO.FileAttributes]::ReadOnly) { $f.Attributes = [IO.FileAttributes]::Normal }
            if ($script:Opt.Secure) { Invoke-SecureOverwrite $f.FullName $f.Length }
            [IO.File]::Delete($f.FullName)
            if (-not [IO.File]::Exists($f.FullName)) { $bytes += $f.Length; $count++ } else { $failed++ }
        } catch { $failed++ }
        if ((($count + $failed) % 300) -eq 0) { [Windows.Forms.Application]::DoEvents() }
    }
    foreach ($d in $r.Dirs) { Remove-EmptyDirs $d }
    return [pscustomobject]@{ Bytes = $bytes; Files = $count; Failed = $failed }
}

function Resolve-RunningApps($Items) {
    $procNames = @($Items | ForEach-Object { $_.Proc } | Where-Object { $_ } | Select-Object -Unique)
    if ($procNames.Count -eq 0) { return , @($Items) }
    $running = @(Get-Process -Name $procNames -ErrorAction SilentlyContinue)
    if ($running.Count -eq 0) { return , @($Items) }
    $names = (@($running | Select-Object -ExpandProperty ProcessName -Unique)) -join ', '
    if ($script:Opt.AutoClose) { $ans = [Windows.Forms.DialogResult]::Yes }
    else {
        $ans = [Windows.Forms.MessageBox]::Show(
            ((T "De volgende programma's zijn nog geopend: {0}`n`nJa = nu sluiten en daarna opschonen`nNee = deze onderdelen overslaan`nAnnuleren = stoppen") -f $names),
            $script:AppName, 'YesNoCancel', 'Warning')
    }
    if ($ans -eq [Windows.Forms.DialogResult]::Cancel) { return $null }
    if ($ans -eq [Windows.Forms.DialogResult]::Yes) {
        $running | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Milliseconds 1500
        return , @($Items)
    }
    $runSet = @($running | ForEach-Object { $_.ProcessName })
    return , @($Items | Where-Object { -not (@($_.Proc | Where-Object { $runSet -contains $_ }).Count) })
}

function Get-CheckedCleanItems {
    $list = New-Object System.Collections.ArrayList
    foreach ($cn in $script:treeClean.Nodes) {
        foreach ($n in $cn.Nodes) { if ($n.Checked -and $n.Tag) { [void]$list.Add($n.Tag) } }
    }
    return $list
}

function Invoke-CleanRun([bool]$Analyze, [bool]$Quiet = $false) {
    $items = @(Get-CheckedCleanItems)
    if ($items.Count -eq 0) { if (-not $Quiet) { Show-Info (T 'Vink eerst een of meer onderdelen aan.') }; return 0L }
    if (-not $Analyze) {
        if (-not $Quiet -and -not (Confirm-Action ((T "Weet je zeker dat je {0} onderdelen wilt opschonen?`nVerwijderde bestanden komen niet in de prullenbak.") -f $items.Count))) { return 0L }
        $items = Resolve-RunningApps $items
        if ($null -eq $items) { return 0L }
        $items = @($items)
    }
    $script:form.Cursor = [Windows.Forms.Cursors]::WaitCursor
    $lv = $script:lvClean
    $lv.BeginUpdate(); $lv.Items.Clear(); $lv.EndUpdate()
    $totB = 0L; $totF = 0; $totFail = 0; $i = 0
    foreach ($it in $items) {
        $i++; Set-Progress $i $items.Count
        Set-Status ("{0}: {1} - {2}" -f ($(if ($Analyze) { T 'Analyseren' } else { T 'Opschonen' })), (T $it.Cat), (T $it.Name))
        $b = -1; $fc = '-'; $res = ''
        try {
            if ($Analyze) {
                if ($it.Paths.Count -gt 0) { $r = Get-ItemFiles $it; $b = $r.Bytes; $fc = $r.Files.Count }
                $res = (T 'Wordt opgeschoond')
            } else {
                foreach ($svc in $it.Services) { Stop-Service -Name $svc -Force -ErrorAction SilentlyContinue }
                if ($it.Action) {
                    $pre = $null
                    if ($it.Paths.Count -gt 0) { $pre = Get-ItemFiles $it }
                    & $it.Action $it
                    if ($pre) {
                        $post = Get-ItemFiles $it
                        $b = [Math]::Max([long]0, [long]($pre.Bytes - $post.Bytes)); $fc = [Math]::Max(0, $pre.Files.Count - $post.Files.Count)
                    }
                    $res = (T 'Uitgevoerd')
                } else {
                    $r = Remove-ItemFiles $it
                    $b = $r.Bytes; $fc = $r.Files; $totFail += $r.Failed
                    if ($r.Failed -gt 0) { $res = "$($r.Failed) overgeslagen (in gebruik)" } else { $res = (T 'Opgeschoond') }
                }
                foreach ($svc in $it.Services) { Start-Service -Name $svc -ErrorAction SilentlyContinue }
            }
        } catch { $res = (T 'Fout: ') + $_.Exception.Message }
        if ($b -gt 0) { $totB += $b }
        if ($fc -is [int] -or $fc -is [long]) { $totF += $fc }
        $li = New-LVItem @(('{0} - {1}' -f (T $it.Cat), (T $it.Name)), $fc, (Format-Size $b), $res)
        $li.Tag = $b
        [void]$lv.Items.Add($li)
    }
    Set-Progress 0 0
    $script:form.Cursor = [Windows.Forms.Cursors]::Default
    if ($Analyze) {
        $msg = (T "Analyse voltooid: {0} kan worden vrijgemaakt ({1:N0} bestanden).") -f (Format-Size $totB), $totF
    } else {
        $msg = (T "Opschonen voltooid: {0} vrijgemaakt ({1:N0} bestanden verwijderd") -f (Format-Size $totB), $totF
        if ($totFail -gt 0) { $msg += ((T ', {0} in gebruik en overgeslagen') -f $totFail) }
        $msg += ')'
        Write-Log $msg
    }
    $script:lblCleanSum.Text = $msg
    Set-Status $msg
    return $totB
}

# =====================================================================
#  REGISTER
# =====================================================================
$script:RegIssues = New-Object System.Collections.ArrayList

function Get-ExeFromCommand([string]$Cmd) {
    if ([string]::IsNullOrWhiteSpace($Cmd)) { return $null }
    $c = [Environment]::ExpandEnvironmentVariables($Cmd.Trim())
    if ($c.StartsWith('"')) {
        $end = $c.IndexOf('"', 1)
        if ($end -gt 1) { return $c.Substring(1, $end - 1) } else { return $null }
    }
    $m = [regex]::Match($c, '^(.+?\.(exe|com|bat|cmd|dll|scr|cpl|msc|vbs|js|ps1|lnk))(\s|,|$)', 'IgnoreCase')
    if ($m.Success) { return $m.Groups[1].Value }
    return ($c -split '\s+')[0]
}

function Test-FileExists([string]$P) {
    if ([string]::IsNullOrWhiteSpace($P)) { return $true }
    $P = [Environment]::ExpandEnvironmentVariables($P.Trim().Trim('"'))
    if ($P -match '^\\\\') { return $true }                          # netwerkpad: niet controleren
    if ($P -notmatch '^[A-Za-z]:\\') {
        if ($P.Contains('\')) { return $true }                         # relatief pad: onbekend, niet melden
        try {
            if (Test-Path -LiteralPath (Join-Path $env:windir "System32\$P")) { return $true }
            if (Test-Path -LiteralPath (Join-Path $env:windir $P)) { return $true }
            return [bool](Get-Command -Name $P -CommandType Application -ErrorAction SilentlyContinue)
        } catch { return $true }
    }
    try {
        if (Test-Path -LiteralPath $P) { return $true }
        if ($P -match '\\System32\\') {
            $alt = $P -replace '\\System32\\', '\SysWOW64\'
            if (Test-Path -LiteralPath $alt) { return $true }
        }
        return $false
    } catch { return $true }
}

function Add-RegIssue($Cat, $Problem, $Key, $Value, $Data) {
    [void]$script:RegIssues.Add([pscustomobject]@{ Cat = $Cat; Problem = $Problem; Key = $Key; Value = $Value; Data = $Data })
}

function Find-RegSharedDlls {
    foreach ($kp in @('HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\SharedDLLs', 'HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\SharedDLLs')) {
        $k = Open-RegKey $kp; if (-not $k) { continue }
        foreach ($n in $k.GetValueNames()) {
            if ($n -and -not (Test-FileExists $n)) { Add-RegIssue "Gedeelde DLL's" (T 'Ontbrekend gedeeld bestand') $kp $n $n }
        }
        $k.Close()
    }
}

function Find-RegAppPaths {
    foreach ($kp in @('HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths', 'HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\App Paths', 'HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\App Paths')) {
        $k = Open-RegKey $kp; if (-not $k) { continue }
        foreach ($n in $k.GetSubKeyNames()) {
            try {
                $sk = $k.OpenSubKey($n); if (-not $sk) { continue }
                $v = [string]$sk.GetValue(''); $sk.Close()
                $exe = Get-ExeFromCommand $v
                if ($exe -and -not (Test-FileExists $exe)) { Add-RegIssue 'Toepassingspaden' (T 'Programma bestaat niet meer') "$kp\$n" $null $exe }
            } catch { }
        }
        $k.Close()
    }
}

$script:UninstallRoots = @(
    'HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall',
    'HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall',
    'HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Uninstall')

function Find-RegUninstall {
    foreach ($kp in $script:UninstallRoots) {
        $k = Open-RegKey $kp; if (-not $k) { continue }
        foreach ($n in $k.GetSubKeyNames()) {
            try {
                $sk = $k.OpenSubKey($n); if (-not $sk) { continue }
                $dn = [string]$sk.GetValue('DisplayName'); $us = [string]$sk.GetValue('UninstallString'); $sk.Close()
                if (-not $dn -or -not $us -or $us -match 'msiexec') { continue }
                $exe = Get-ExeFromCommand $us
                if ($exe -and -not (Test-FileExists $exe)) { Add-RegIssue 'Programma-installaties' ((T 'Verwijderprogramma ontbreekt: {0}') -f $dn) "$kp\$n" $null $exe }
            } catch { }
        }
        $k.Close()
    }
}

$script:RunSources = @(
    @{ Key = 'HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Run';              Approved = 'HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run';   Label = (T 'Register (gebruiker)') },
    @{ Key = 'HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Run';             Approved = 'HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run';  Label = (T 'Register (alle gebruikers)') },
    @{ Key = 'HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'; Approved = 'HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run32'; Label = (T 'Register (32-bit)') }
)
$script:FolderSources = @(
    @{ Path = (Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\Startup');     Approved = 'HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder';  Label = (T 'Opstartmap (gebruiker)') },
    @{ Path = (Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs\StartUp'); Approved = 'HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder'; Label = (T 'Opstartmap (alle gebruikers)') }
)

function Find-RegRun {
    foreach ($s in $script:RunSources) {
        $k = Open-RegKey $s.Key; if (-not $k) { continue }
        foreach ($n in $k.GetValueNames()) {
            if (-not $n) { continue }
            $exe = Get-ExeFromCommand ([string]$k.GetValue($n))
            if ($exe -and -not (Test-FileExists $exe)) { Add-RegIssue 'Opstartvermeldingen' ((T 'Opstartprogramma bestaat niet meer: {0}') -f $n) $s.Key $n $exe }
        }
        $k.Close()
    }
}

function Find-RegMuiCache {
    $kp = 'HKEY_CURRENT_USER\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\MuiCache'
    $k = Open-RegKey $kp; if (-not $k) { return }
    foreach ($n in $k.GetValueNames()) {
        $m = [regex]::Match($n, '^([A-Za-z]:\\.+?\.exe)\.(FriendlyAppName|ApplicationCompany)$', 'IgnoreCase')
        if ($m.Success -and -not (Test-FileExists $m.Groups[1].Value)) { Add-RegIssue 'MUI-cache' (T 'Verwijst naar ontbrekend programma') $kp $n $m.Groups[1].Value }
    }
    $k.Close()
}

function Find-RegInstallerFolders {
    $kp = 'HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Installer\Folders'
    $k = Open-RegKey $kp; if (-not $k) { return }
    foreach ($n in $k.GetValueNames()) {
        if ($n -match '^[A-Za-z]:\\') {
            try { if (-not (Test-Path -LiteralPath $n)) { Add-RegIssue 'Installer-mappen' (T 'Map bestaat niet meer') $kp $n $n } } catch { }
        }
    }
    $k.Close()
}

function Find-RegFonts {
    foreach ($kp in @('HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts', 'HKEY_CURRENT_USER\Software\Microsoft\Windows NT\CurrentVersion\Fonts')) {
        $k = Open-RegKey $kp; if (-not $k) { continue }
        foreach ($n in $k.GetValueNames()) {
            $d = [string]$k.GetValue($n); if (-not $d) { continue }
            $d = [Environment]::ExpandEnvironmentVariables($d)
            try {
                if ($d -match '^[A-Za-z]:\\') { $ok = Test-Path -LiteralPath $d }
                else { $ok = (Test-Path -LiteralPath (Join-Path $env:windir "Fonts\$d")) -or (Test-Path -LiteralPath (Join-Path $env:LOCALAPPDATA "Microsoft\Windows\Fonts\$d")) }
                if (-not $ok) { Add-RegIssue 'Lettertypen' ((T 'Lettertypebestand ontbreekt: {0}') -f $n) $kp $n $d }
            } catch { }
        }
        $k.Close()
    }
}

function Find-RegServices {
    $kp = 'HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Services'
    $k = Open-RegKey $kp; if (-not $k) { return }
    foreach ($n in $k.GetSubKeyNames()) {
        try {
            $sk = $k.OpenSubKey($n); if (-not $sk) { continue }
            $type = $sk.GetValue('Type'); $img = [string]$sk.GetValue('ImagePath', $null, 'DoNotExpandEnvironmentNames'); $sk.Close()
            if (-not $img -or -not ($type -eq 16 -or $type -eq 32)) { continue }
            $p = $img -replace '^\\SystemRoot\\', ($env:windir + '\') -replace '^\\\?\?\\', '' -replace '^(?i)system32\\', ($env:windir + '\System32\')
            $exe = Get-ExeFromCommand $p
            if ($exe -and -not (Test-FileExists $exe)) { Add-RegIssue 'Windows-services' ((T 'Service-bestand ontbreekt: {0}') -f $n) "$kp\$n" $null $exe }
        } catch { }
    }
    $k.Close()
}

$script:RegChecks = [ordered]@{
    "Gedeelde DLL's (SharedDLLs)"            = @{ Fn = 'Find-RegSharedDlls';       Default = $true }
    'Toepassingspaden (App Paths)'           = @{ Fn = 'Find-RegAppPaths';         Default = $true }
    'Programma-installaties (Uninstall)'     = @{ Fn = 'Find-RegUninstall';        Default = $true }
    'Opstartvermeldingen (Run)'              = @{ Fn = 'Find-RegRun';              Default = $true }
    'MUI-cache'                              = @{ Fn = 'Find-RegMuiCache';         Default = $true }
    'Installer-mappen'                       = @{ Fn = 'Find-RegInstallerFolders'; Default = $true }
    'Lettertypen'                            = @{ Fn = 'Find-RegFonts';            Default = $true }
    'Windows-services (geavanceerd)'         = @{ Fn = 'Find-RegServices';         Default = $false }
}

function Backup-RegKeys([string[]]$Keys) {
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $backup = Join-Path $script:BackupDir "register-$stamp.reg"
    $sb = New-Object Text.StringBuilder
    [void]$sb.AppendLine('Windows Registry Editor Version 5.00')
    foreach ($k in $Keys) {
        $tmp = [IO.Path]::GetTempFileName()
        & reg.exe export "$k" "$tmp" /y 2>&1 | Out-Null
        if ((Test-Path -LiteralPath $tmp) -and (Get-Item -LiteralPath $tmp).Length -gt 0) {
            $lines = Get-Content -LiteralPath $tmp -Encoding Unicode | Select-Object -Skip 1
            foreach ($l in $lines) { [void]$sb.AppendLine($l) }
        }
        Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
    }
    [IO.File]::WriteAllText($backup, $sb.ToString(), [Text.Encoding]::Unicode)
    return $backup
}

function Repair-RegIssues($Issues) {
    $keys = @($Issues | ForEach-Object { $_.Key } | Select-Object -Unique)
    Set-Status (T 'Back-up van het register maken...')
    $backup = Backup-RegKeys $keys
    $ok = 0; $fail = 0
    foreach ($is in $Issues) {
        try {
            if ($is.Cat -eq 'Windows-services') {
                $svc = $is.Key.Substring($is.Key.LastIndexOf('\') + 1)
                & sc.exe delete "$svc" | Out-Null
                if ($LASTEXITCODE -eq 0) { $ok++ } else { $fail++ }
                continue
            }
            if ($null -ne $is.Value) {
                $k = Open-RegKey $is.Key $true
                if ($k) { $k.DeleteValue([string]$is.Value, $false); $k.Close(); $ok++ } else { $fail++ }
            } else {
                $idx = $is.Key.LastIndexOf('\')
                $pk = Open-RegKey $is.Key.Substring(0, $idx) $true
                if ($pk) { $pk.DeleteSubKeyTree($is.Key.Substring($idx + 1), $false); $pk.Close(); $ok++ } else { $fail++ }
            }
        } catch { $fail++ }
    }
    Write-Log ((T 'Register: {0} problemen opgelost, {1} mislukt. Back-up: {2}') -f $ok, $fail, $backup)
    return [pscustomobject]@{ Ok = $ok; Fail = $fail; Backup = $backup }
}

# =====================================================================
#  SYSTEEMHERSTEL
# =====================================================================
function New-RestorePointSafe([string]$Desc) {
    $rk = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
    $prev = $null
    try { $prev = (Get-ItemProperty -Path $rk -Name SystemRestorePointCreationFrequency -ErrorAction Stop).SystemRestorePointCreationFrequency } catch { }
    try { New-ItemProperty -Path $rk -Name SystemRestorePointCreationFrequency -Value 0 -PropertyType DWord -Force | Out-Null } catch { }
    $ok = $false; $err = ''
    try {
        Set-Status (T 'Herstelpunt maken (dit kan even duren)...')
        Checkpoint-Computer -Description $Desc -RestorePointType MODIFY_SETTINGS -ErrorAction Stop
        $ok = $true
    } catch { $err = $_.Exception.Message }
    try {
        if ($null -ne $prev) { Set-ItemProperty -Path $rk -Name SystemRestorePointCreationFrequency -Value $prev }
        else { Remove-ItemProperty -Path $rk -Name SystemRestorePointCreationFrequency -ErrorAction SilentlyContinue }
    } catch { }
    if (-not $ok) { Show-Warn ((T "Kon geen herstelpunt maken:`n{0}`n`nControleer of Systeembescherming aan staat voor het systeemstation.") -f $err) }
    else { Write-Log ((T 'Herstelpunt gemaakt: {0}') -f $Desc) }
    Set-Status (T 'Gereed')
    return $ok
}

function Get-RestorePointList {
    $list = New-Object System.Collections.ArrayList
    try { $rps = @(Get-ComputerRestorePoint -ErrorAction Stop) } catch { return , $list }
    $types = @{ 0 = (T 'Programma-installatie'); 1 = (T 'Programma verwijderd'); 7 = (T 'Systeemcontrolepunt'); 10 = (T 'Stuurprogramma'); 12 = (T 'Instellingen gewijzigd'); 13 = (T 'Geannuleerd') }
    foreach ($r in $rps) {
        $dt = [Management.ManagementDateTimeConverter]::ToDateTime($r.CreationTime)
        $t = $types[[int]$r.RestorePointType]; if (-not $t) { $t = [string]$r.RestorePointType }
        [void]$list.Add([pscustomobject]@{ Seq = [int]$r.SequenceNumber; Time = $dt; Desc = $r.Description; Type = $t })
    }
    return , $list
}

# =====================================================================
#  PROGRAMMA'S
# =====================================================================
function Get-InstalledPrograms([bool]$IncludeStore) {
    $list = New-Object System.Collections.ArrayList
    $seen = @{}
    foreach ($root in $script:UninstallRoots) {
        $rk = Open-RegKey $root; if (-not $rk) { continue }
        foreach ($n in $rk.GetSubKeyNames()) {
            try {
                $sk = $rk.OpenSubKey($n); if (-not $sk) { continue }
                $dn = [string]$sk.GetValue('DisplayName')
                $skip = (-not $dn) -or ($sk.GetValue('SystemComponent') -eq 1) -or $sk.GetValue('ParentKeyName') -or ([string]$sk.GetValue('ReleaseType') -match 'Update|Hotfix')
                if (-not $skip) {
                    $ver = [string]$sk.GetValue('DisplayVersion')
                    $dedupe = "$dn|$ver"
                    if (-not $seen.ContainsKey($dedupe)) {
                        $seen[$dedupe] = 1
                        $size = $sk.GetValue('EstimatedSize'); if ($size) { $size = [long]$size * 1KB } else { $size = -1 }
                        $date = [string]$sk.GetValue('InstallDate')
                        if ($date -match '^(\d{4})(\d{2})(\d{2})$') { $date = "$($Matches[3])-$($Matches[2])-$($Matches[1])" }
                        [void]$list.Add([pscustomobject]@{
                            Type = 'Bureaublad'; Name = $dn; Publisher = [string]$sk.GetValue('Publisher'); Version = $ver
                            Size = $size; Date = $date; Uninstall = [string]$sk.GetValue('UninstallString')
                            Modify = [string]$sk.GetValue('ModifyPath'); Key = "$root\$n"; Package = $null
                            Location = [string]$sk.GetValue('InstallLocation')
                        })
                    }
                }
                $sk.Close()
            } catch { }
        }
        $rk.Close()
    }
    if ($IncludeStore) {
        try {
            foreach ($p in @(Get-AppxPackage -PackageTypeFilter Main -ErrorAction Stop | Where-Object { -not $_.NonRemovable -and $_.SignatureKind -ne 'System' })) {
                [void]$list.Add([pscustomobject]@{
                    Type = 'Store-app'; Name = $p.Name; Publisher = ($p.Publisher -replace '^CN=([^,]+).*', '$1'); Version = [string]$p.Version
                    Size = -1; Date = ''; Uninstall = $null; Modify = $null; Key = $null; Package = $p.PackageFullName; Location = $p.InstallLocation
                })
            }
        } catch { }
    }
    return , @($list | Sort-Object Name)
}

# =====================================================================
#  SOFTWARE-UPDATES (winget)
# =====================================================================
function Get-WingetPath {
    $c = Get-Command winget.exe -ErrorAction SilentlyContinue
    if ($c) { return $c.Source }
    $p = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\winget.exe'
    if (Test-Path -LiteralPath $p) { return $p }
    return $null
}

function Get-Column([string]$Line, [int[]]$Starts, [int]$K) {
    $a = $Starts[$K]
    if ($a -ge $Line.Length) { return '' }
    if ($K + 1 -lt $Starts.Count) { $b = [Math]::Min($Starts[$K + 1], $Line.Length) } else { $b = $Line.Length }
    return $Line.Substring($a, $b - $a).Trim()
}

function Get-WingetUpgrades {
    $wg = Get-WingetPath
    if (-not $wg) { return $null }
    $prev = $null
    try { $prev = [Console]::OutputEncoding; [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch { }
    try { $raw = @(& $wg upgrade --include-unknown --accept-source-agreements --disable-interactivity 2>$null) }
    finally { if ($prev) { try { [Console]::OutputEncoding = $prev } catch { } } }
    $lines = @($raw | ForEach-Object { $s = [string]$_; $ix = $s.LastIndexOf("`r"); if ($ix -ge 0) { $s = $s.Substring($ix + 1) }; $s })
    $res = New-Object System.Collections.ArrayList
    for ($i = 1; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -notmatch '^\s*-{10,}\s*$') { continue }
        $hdr = $lines[$i - 1]
        $starts = @([regex]::Matches($hdr, '\S+') | ForEach-Object { $_.Index })
        if ($starts.Count -lt 4) { continue }
        for ($j = $i + 1; $j -lt $lines.Count; $j++) {
            $l = $lines[$j]
            if ($l.Length -lt $starts[3] -or $l -match '^\s*-{10,}') { break }
            $id = Get-Column $l $starts 1
            $avail = Get-Column $l $starts 3
            if (-not $id -or $id -match '\s' -or -not $avail) { continue }
            $src = ''; if ($starts.Count -ge 5) { $src = Get-Column $l $starts 4 }
            [void]$res.Add([pscustomobject]@{ Name = (Get-Column $l $starts 0); Id = $id; Version = (Get-Column $l $starts 2); Available = $avail; Source = $src })
        }
    }
    return , $res
}

function Start-EncodedPowerShell([string]$Command, [bool]$Wait = $true) {
    $enc = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($Command))
    $p = Start-Process -FilePath powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -EncodedCommand $enc" -PassThru
    if ($Wait) {
        while (-not $p.HasExited) { Start-Sleep -Milliseconds 300; [Windows.Forms.Application]::DoEvents() }
    }
}

# =====================================================================
#  OPSTARTEN / CONTEXTMENU
# =====================================================================
$script:Wsh = New-Object -ComObject WScript.Shell

function Get-ApprovedState([string]$ApprovedKey, [string]$Name) {
    $k = Open-RegKey $ApprovedKey; if (-not $k) { return $true }
    $v = $k.GetValue($Name); $k.Close()
    if ($v -is [byte[]] -and $v.Length -gt 0) { return (($v[0] -band 1) -eq 0) }
    return $true
}

function Set-ApprovedState([string]$ApprovedKey, [string]$Name, [bool]$Enabled) {
    $parts = $ApprovedKey -split '\\', 2
    $k = (Get-RegBase $parts[0]).CreateSubKey($parts[1])
    $b = New-Object byte[] 12
    if ($Enabled) { $b[0] = 2 } else { $b[0] = 3; [BitConverter]::GetBytes((Get-Date).ToFileTime()).CopyTo($b, 4) }
    $k.SetValue($Name, $b, [Microsoft.Win32.RegistryValueKind]::Binary)
    $k.Close()
}

function Get-StartupEntries {
    $list = New-Object System.Collections.ArrayList
    foreach ($s in $script:RunSources) {
        $k = Open-RegKey $s.Key; if (-not $k) { continue }
        foreach ($n in $k.GetValueNames()) {
            if (-not $n) { continue }
            [void]$list.Add([pscustomobject]@{ Kind = 'Run'; Name = $n; Command = [string]$k.GetValue($n); Location = $s.Label
                Enabled = (Get-ApprovedState $s.Approved $n); Approved = $s.Approved; ApprovedName = $n; Key = $s.Key; Path = $null; TaskName = $null; TaskPath = $null })
        }
        $k.Close()
    }
    foreach ($s in $script:FolderSources) {
        if (-not (Test-Path -LiteralPath $s.Path)) { continue }
        foreach ($f in @(Get-ChildItem -LiteralPath $s.Path -File -Force -ErrorAction SilentlyContinue)) {
            if ($f.Name -eq 'desktop.ini') { continue }
            $target = $f.FullName
            if ($f.Extension -eq '.lnk') { try { $sc = $script:Wsh.CreateShortcut($f.FullName); $target = ($sc.TargetPath + ' ' + $sc.Arguments).Trim() } catch { } }
            [void]$list.Add([pscustomobject]@{ Kind = 'Folder'; Name = $f.BaseName; Command = $target; Location = $s.Label
                Enabled = (Get-ApprovedState $s.Approved $f.Name); Approved = $s.Approved; ApprovedName = $f.Name; Key = $null; Path = $f.FullName; TaskName = $null; TaskPath = $null })
        }
    }
    try {
        foreach ($t in @(Get-ScheduledTask -ErrorAction Stop | Where-Object { $_.TaskPath -notlike '\Microsoft\*' })) {
            $cmd = (@($t.Actions) | ForEach-Object { ([string]$_.Execute + ' ' + [string]$_.Arguments).Trim() }) -join ' ; '
            [void]$list.Add([pscustomobject]@{ Kind = 'Task'; Name = $t.TaskName; Command = $cmd; Location = ((T 'Taakplanner {0}') -f $t.TaskPath)
                Enabled = ([string]$t.State -ne 'Disabled'); Approved = $null; ApprovedName = $null; Key = $null; Path = $null; TaskName = $t.TaskName; TaskPath = $t.TaskPath })
        }
    } catch { }
    return $list
}

$script:ContextRoots = @(
    @{ K = '*\shellex\ContextMenuHandlers';                    L = (T 'Bestanden') },
    @{ K = 'AllFilesystemObjects\shellex\ContextMenuHandlers'; L = (T 'Bestanden en mappen') },
    @{ K = 'Directory\shellex\ContextMenuHandlers';            L = (T 'Mappen') },
    @{ K = 'Directory\Background\shellex\ContextMenuHandlers'; L = (T 'Mapachtergrond') },
    @{ K = 'Folder\shellex\ContextMenuHandlers';               L = (T 'Map (Folder)') },
    @{ K = 'Drive\shellex\ContextMenuHandlers';                L = (T 'Stations') }
)

function Get-ContextMenuEntries {
    $list = New-Object System.Collections.ArrayList
    $cr = [Microsoft.Win32.Registry]::ClassesRoot
    foreach ($r in $script:ContextRoots) {
        $rk = $null; try { $rk = $cr.OpenSubKey($r.K) } catch { }
        if (-not $rk) { continue }
        foreach ($n in $rk.GetSubKeyNames()) {
            try {
                $sk = $rk.OpenSubKey($n); if (-not $sk) { continue }
                $def = [string]$sk.GetValue(''); $sk.Close()
                $clsid = ''
                $m = [regex]::Match($def, '\{[0-9A-Fa-f\-]{36}\}')
                if ($m.Success) { $clsid = $m.Value } elseif ($n -match '^\{[0-9A-Fa-f\-]{36}\}$') { $clsid = $n }
                $desc = ''; $file = ''
                if ($clsid) {
                    $ck = $cr.OpenSubKey("CLSID\$clsid")
                    if ($ck) {
                        $desc = [string]$ck.GetValue('')
                        $ik = $ck.OpenSubKey('InprocServer32'); if ($ik) { $file = [string]$ik.GetValue(''); $ik.Close() }
                        $ck.Close()
                    }
                }
                [void]$list.Add([pscustomobject]@{ Name = $n; Where = $r.L; Desc = $desc; File = $file; Enabled = (-not $def.StartsWith('-'))
                    Toggleable = [bool]$m.Success; Key = "$($r.K)\$n"; Default = $def })
            } catch { }
        }
        $rk.Close()
    }
    return $list
}

# =====================================================================
#  BROWSER-EXTENSIES
# =====================================================================
function Resolve-ExtName([string]$VerDir, $Manifest) {
    $name = [string]$Manifest.name
    $m = [regex]::Match($name, '^__MSG_(.+)__$')
    if ($m.Success) {
        $key = $m.Groups[1].Value
        $loc = 'en'; if ($Manifest.default_locale) { $loc = [string]$Manifest.default_locale }
        foreach ($l in @('nl', $loc, 'en', 'en_US')) {
            $mf = Join-Path $VerDir "_locales\$l\messages.json"
            if (Test-Path -LiteralPath $mf) {
                try {
                    $j = Get-Content -LiteralPath $mf -Raw -Encoding UTF8 | ConvertFrom-Json
                    $p = $j.PSObject.Properties | Where-Object { $_.Name -eq $key } | Select-Object -First 1
                    if ($p -and $p.Value.message) { return [string]$p.Value.message }
                } catch { }
            }
        }
    }
    return $name
}

function Get-BrowserExtensions {
    $list = New-Object System.Collections.ArrayList
    foreach ($b in $script:ChromiumBrowsers) {
        $base = [Environment]::ExpandEnvironmentVariables($b.D)
        if (-not (Test-Path -LiteralPath $base)) { continue }
        if ($b.Single) { $profiles = @(Get-Item -LiteralPath $base) }
        else { $profiles = @(Get-ChildItem -LiteralPath $base -Directory -ErrorAction SilentlyContinue | Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'Extensions') }) }
        foreach ($pr in $profiles) {
            $extRoot = Join-Path $pr.FullName 'Extensions'
            foreach ($ext in @(Get-ChildItem -LiteralPath $extRoot -Directory -ErrorAction SilentlyContinue)) {
                $ver = Get-ChildItem -LiteralPath $ext.FullName -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 1
                if (-not $ver) { continue }
                $mfPath = Join-Path $ver.FullName 'manifest.json'
                if (-not (Test-Path -LiteralPath $mfPath)) { continue }
                try {
                    $mf = Get-Content -LiteralPath $mfPath -Raw -Encoding UTF8 | ConvertFrom-Json
                    [void]$list.Add([pscustomobject]@{ Browser = $b.N; Profile = $pr.Name; Name = (Resolve-ExtName $ver.FullName $mf); Version = [string]$mf.version
                        Id = $ext.Name; Path = $ext.FullName; ProfileDir = $pr.FullName; Proc = $b.P; Kind = 'Chromium' })
                } catch { }
            }
        }
    }
    $ffBase = Join-Path $env:APPDATA 'Mozilla\Firefox\Profiles'
    foreach ($pr in @(Get-ChildItem -LiteralPath $ffBase -Directory -ErrorAction SilentlyContinue)) {
        $ej = Join-Path $pr.FullName 'extensions.json'
        if (-not (Test-Path -LiteralPath $ej)) { continue }
        try {
            $j = Get-Content -LiteralPath $ej -Raw -Encoding UTF8 | ConvertFrom-Json
            foreach ($a in @($j.addons)) {
                if ($a.type -ne 'extension' -or $a.location -ne 'app-profile') { continue }
                $nm = [string]$a.defaultLocale.name; if (-not $nm) { $nm = [string]$a.id }
                [void]$list.Add([pscustomobject]@{ Browser = 'Mozilla Firefox'; Profile = $pr.Name; Name = $nm; Version = [string]$a.version
                    Id = [string]$a.id; Path = [string]$a.path; ProfileDir = $pr.FullName; Proc = 'firefox'; Kind = 'Firefox' })
            }
        } catch { }
    }
    return $list
}

# =====================================================================
#  SCHIJFANALYSE - categorieen
# =====================================================================
$script:ExtCat = @{}
$catDefs = [ordered]@{
    'Afbeeldingen'  = 'jpg jpeg png gif bmp tif tiff webp heic heif raw cr2 cr3 nef arw dng psd svg ico'
    'Muziek'        = 'mp3 wav flac aac ogg wma m4a opus aiff mid'
    'Video'         = 'mp4 mkv avi mov wmv flv webm m4v mpg mpeg ts 3gp vob'
    'Documenten'    = 'pdf doc docx xls xlsx ppt pptx txt rtf odt ods odp csv md epub one'
    'Archieven'     = 'zip rar 7z tar gz tgz bz2 xz iso cab img vhd vhdx'
    'E-mail'        = 'pst ost eml msg mbox'
    "Programma's"   = 'exe dll msi msix appx sys'
}
foreach ($c in $catDefs.Keys) { foreach ($e in ($catDefs[$c] -split ' ')) { $script:ExtCat[".$e"] = $c } }

# =====================================================================
#  USER INTERFACE
# =====================================================================
$script:FontUI    = New-Object Drawing.Font('Segoe UI', 9)
$script:FontBig   = New-Object Drawing.Font('Segoe UI Semibold', 16)
$script:FontMid   = New-Object Drawing.Font('Segoe UI', 11)
$script:FontTitle = New-Object Drawing.Font('Segoe Script', 26, [Drawing.FontStyle]::Bold)

# Kleuren uit het logo
$script:Pink      = [Drawing.Color]::FromArgb(227, 22, 111)
$script:PinkDark  = [Drawing.Color]::FromArgb(156, 15, 79)
$script:PinkLight = [Drawing.Color]::FromArgb(253, 236, 244)
$script:PinkSoft  = [Drawing.Color]::FromArgb(248, 200, 222)

function New-Button([string]$Text, [int]$Width = 150) {
    $b = New-Object Windows.Forms.Button
    $b.Text = $Text; $b.Width = $Width; $b.Height = 30
    $b.FlatStyle = 'Flat'; $b.BackColor = $script:Pink; $b.ForeColor = [Drawing.Color]::White
    $b.FlatAppearance.BorderSize = 0
    $b.FlatAppearance.MouseOverBackColor = $script:PinkDark
    $b.FlatAppearance.MouseDownBackColor = $script:PinkDark
    $b.Cursor = [Windows.Forms.Cursors]::Hand
    return $b
}
function New-Label([string]$Text, [bool]$Auto = $true) {
    $l = New-Object Windows.Forms.Label
    $l.Text = $Text; $l.AutoSize = $Auto; $l.Margin = New-Object Windows.Forms.Padding(3, 8, 3, 0)
    return $l
}
function New-ListView([string[]]$Columns, [int[]]$Widths, [bool]$Check = $false) {
    $lv = New-Object Windows.Forms.ListView
    $lv.View = 'Details'; $lv.FullRowSelect = $true; $lv.CheckBoxes = $Check; $lv.Dock = 'Fill'; $lv.HideSelection = $false
    for ($i = 0; $i -lt $Columns.Count; $i++) { [void]$lv.Columns.Add($Columns[$i], $Widths[$i]) }
    return $lv
}
function New-Bar([string]$Dock = 'Top') {
    $p = New-Object Windows.Forms.FlowLayoutPanel
    $p.Dock = $Dock; $p.Height = 40; $p.Padding = New-Object Windows.Forms.Padding(2, 4, 2, 0); $p.WrapContents = $false
    return $p
}
function New-Tab([string]$Text) {
    $t = New-Object Windows.Forms.TabPage
    $t.Text = $Text; $t.Padding = New-Object Windows.Forms.Padding(6); $t.UseVisualStyleBackColor = $false; $t.BackColor = $script:PinkLight
    return $t
}
function Add-Ctl($Parent, [object[]]$Ctls) { foreach ($c in $Ctls) { [void]$Parent.Controls.Add($c) } }
function Get-SelectedTags($Lv, [bool]$UseChecks = $false) {
    $r = New-Object System.Collections.ArrayList
    if ($UseChecks) { foreach ($i in $Lv.CheckedItems) { [void]$r.Add($i.Tag) } }
    else { foreach ($i in $Lv.SelectedItems) { [void]$r.Add($i.Tag) } }
    return $r
}

$script:form = New-Object Windows.Forms.Form
$form.Text = (T '{0} {1} - zuigt je pc schoon') -f $script:AppName, $script:AppVersion
$form.BackColor = $script:PinkLight
$form.Size = New-Object Drawing.Size(1180, 760)
$form.MinimumSize = New-Object Drawing.Size(940, 600)
$form.StartPosition = 'CenterScreen'
$form.Font = $script:FontUI
try {
    if (Test-Path -LiteralPath $script:IconFile) { $form.Icon = New-Object Drawing.Icon($script:IconFile) }
    else { $form.Icon = [Drawing.Icon]::ExtractAssociatedIcon((Join-Path $env:windir 'System32\cleanmgr.exe')) }
} catch { }

$statusStrip = New-Object Windows.Forms.StatusStrip
$script:lblStatus = New-Object Windows.Forms.ToolStripStatusLabel
$lblStatus.Spring = $true; $lblStatus.TextAlign = 'MiddleLeft'; $lblStatus.Text = (T 'Gereed')
$script:pbStatus = New-Object Windows.Forms.ToolStripProgressBar
$pbStatus.Width = 220
$pbStatus.Visible = $false
$statusStrip.BackColor = $script:Pink
$lblStatus.ForeColor = [Drawing.Color]::White
$statusStrip.Items.AddRange([Windows.Forms.ToolStripItem[]]@($lblStatus, $pbStatus))

$tabs = New-Object Windows.Forms.TabControl
$tabs.Dock = 'Fill'
$tabs.Padding = New-Object Drawing.Point(14, 6)

# ---------------------------------------------------------------------
#  Tab: Overzicht
# ---------------------------------------------------------------------
$tabHome = New-Tab (T 'Overzicht')
$homePanel = New-Object Windows.Forms.FlowLayoutPanel
$homePanel.Dock = 'Fill'; $homePanel.FlowDirection = 'TopDown'; $homePanel.WrapContents = $false; $homePanel.AutoScroll = $true
$homePanel.Padding = New-Object Windows.Forms.Padding(20)
$lblHomeTitle = New-Label 'Sucking Simone'; $lblHomeTitle.Font = $script:FontTitle; $lblHomeTitle.ForeColor = $script:PinkDark
$lblHomeSub = New-Label (T 'Zuigt al je rommel weg. Geen account, geen licentie, geen reclame.')
$lblHomeSub.ForeColor = $script:Pink; $lblHomeSub.Font = $script:FontMid
$lblHomeOS = New-Label ''
try {
    $os = Get-CimInstance Win32_OperatingSystem
    $cpu = (Get-CimInstance Win32_Processor | Select-Object -First 1).Name
    $lblHomeOS.Text = "{0} ({1})`n{2}`n{3} werkgeheugen" -f $os.Caption, $os.Version, $cpu, (Format-Size ([double]$os.TotalVisibleMemorySize * 1KB))
} catch { }
$homeBtns = New-Object Windows.Forms.FlowLayoutPanel
$homeBtns.AutoSize = $true; $homeBtns.Margin = New-Object Windows.Forms.Padding(0, 16, 0, 8)
$btnHealth = New-Button (T 'Snelle controle uitvoeren') 200
$btnHomeClean = New-Button (T 'Rommel opschonen') 160
$btnHomeClean.Enabled = $false
Add-Ctl $homeBtns @($btnHealth, $btnHomeClean)
$lblHealth = New-Label (T 'Klik op "Snelle controle uitvoeren" voor een overzicht van rommel, opstartprogramma''s, updates en schijfruimte.')
$lblHealth.Font = $script:FontMid
$lblHealth.MaximumSize = New-Object Drawing.Size(620, 0)
Add-Ctl $homePanel @($lblHomeTitle, $lblHomeSub, $lblHomeOS, $homeBtns, $lblHealth)
$picLogo = New-Object Windows.Forms.PictureBox
$picLogo.Dock = 'Left'; $picLogo.Width = 440; $picLogo.SizeMode = 'Zoom'; $picLogo.BackColor = [Drawing.Color]::Transparent
$picLogo.Padding = New-Object Windows.Forms.Padding(10)
if (Test-Path -LiteralPath $script:LogoFile) {
    try {
        $bytes = [IO.File]::ReadAllBytes($script:LogoFile)           # via geheugen, zodat het bestand niet vergrendeld raakt
        $picLogo.Image = [Drawing.Image]::FromStream((New-Object IO.MemoryStream(, $bytes)))
    } catch { }
}
Add-Ctl $tabHome @($homePanel, $picLogo)
$homePanel.BringToFront()

# ---------------------------------------------------------------------
#  Tab: Opschonen
# ---------------------------------------------------------------------
$tabClean = New-Tab (T 'Opschonen')
$splitClean = New-Object Windows.Forms.SplitContainer
$splitClean.Size = New-Object Drawing.Size(1100, 600)
$splitClean.Dock = 'Fill'; $splitClean.FixedPanel = 'Panel1'; $splitClean.SplitterDistance = 330
$script:treeClean = New-Object Windows.Forms.TreeView
$treeClean.CheckBoxes = $true; $treeClean.Dock = 'Fill'; $treeClean.HideSelection = $false
$script:lvClean = New-ListView @((T 'Onderdeel'), (T 'Bestanden'), (T 'Grootte'), (T 'Resultaat')) @(330, 90, 110, 260)
$barClean = New-Bar 'Bottom'
$btnAnalyze = New-Button (T 'Analyseren') 120
$btnClean = New-Button (T 'Opschonen') 120
$btnCheckAll = New-Button (T 'Standaardselectie') 130
$script:lblCleanSum = New-Label ''
Add-Ctl $barClean @($btnAnalyze, $btnClean, $btnCheckAll, $lblCleanSum)
Add-Ctl $splitClean.Panel1 @($treeClean)
Add-Ctl $splitClean.Panel2 @($lvClean)
Add-Ctl $tabClean @($splitClean, $barClean)
$splitClean.BringToFront()

function Initialize-CleanTree([bool]$UseDefaults = $false) {
    $treeClean.BeginUpdate()
    $treeClean.Nodes.Clear()
    $cats = @($script:CleanItems | ForEach-Object { $_.Cat } | Select-Object -Unique)
    foreach ($c in $cats) {
        $cn = $treeClean.Nodes.Add((T $c))
        foreach ($it in @($script:CleanItems | Where-Object { $_.Cat -eq $c })) {
            $n = $cn.Nodes.Add((T $it.Name)); $n.Tag = $it
            if (-not $UseDefaults -and $null -ne $script:Opt.Selected) { $n.Checked = ($script:Opt.Selected -contains $it.Key) }
            else { $n.Checked = $it.Default }
        }
        $allOn = $true; foreach ($x in $cn.Nodes) { if (-not $x.Checked) { $allOn = $false } }
        $cn.Checked = $allOn
        $cn.Expand()
    }
    $treeClean.EndUpdate()
    if ($treeClean.Nodes.Count -gt 0) { $treeClean.Nodes[0].EnsureVisible() }
}

$treeClean.add_AfterCheck({
    param($s, $e)
    if ($e.Action -eq [Windows.Forms.TreeViewAction]::Unknown) { return }
    $n = $e.Node
    if ($n.Nodes.Count -gt 0) {
        foreach ($c in $n.Nodes) { $c.Checked = $n.Checked }
    } else {
        if ($n.Checked -and $n.Tag -and $n.Tag.Warn) {
            $r = [Windows.Forms.MessageBox]::Show((T ([string]$n.Tag.Warn)), $script:AppName, 'OKCancel', 'Warning')
            if ($r -eq [Windows.Forms.DialogResult]::Cancel) { $n.Checked = $false; return }
        }
        $p = $n.Parent
        if ($p) { $all = $true; foreach ($c in $p.Nodes) { if (-not $c.Checked) { $all = $false } }; $p.Checked = $all }
    }
})
$btnAnalyze.add_Click({ [void](Invoke-CleanRun -Analyze $true) })
$btnClean.add_Click({ [void](Invoke-CleanRun -Analyze $false) })
$btnCheckAll.add_Click({ Initialize-CleanTree -UseDefaults $true })

# ---------------------------------------------------------------------
#  Tab: Register
# ---------------------------------------------------------------------
$tabReg = New-Tab (T 'Register')
$splitReg = New-Object Windows.Forms.SplitContainer
$splitReg.Size = New-Object Drawing.Size(1100, 600)
$splitReg.Dock = 'Fill'; $splitReg.FixedPanel = 'Panel1'; $splitReg.SplitterDistance = 270
$clbReg = New-Object Windows.Forms.CheckedListBox
$clbReg.Dock = 'Fill'; $clbReg.CheckOnClick = $true; $clbReg.IntegralHeight = $false
$script:RegCheckKeys = @($script:RegChecks.Keys)
foreach ($k in $script:RegCheckKeys) { $idx = $clbReg.Items.Add((T $k)); $clbReg.SetItemChecked($idx, $script:RegChecks[$k].Default) }
$lvReg = New-ListView @((T 'Probleem'), (T 'Gegevens'), (T 'Registersleutel'), (T 'Waarde')) @(300, 260, 380, 160) $true
$barReg = New-Bar 'Bottom'
$btnRegScan = New-Button (T 'Zoeken naar problemen') 170
$btnRegFix = New-Button (T 'Geselecteerde oplossen') 170
$btnRegAll = New-Button (T 'Alles (de)selecteren') 140
$btnRegRestore = New-Button (T 'Back-up terugzetten...') 160
$btnRegOpen = New-Button (T 'Openen in Regedit') 140
$lblRegSum = New-Label ''
Add-Ctl $barReg @($btnRegScan, $btnRegFix, $btnRegAll, $btnRegOpen, $btnRegRestore, $lblRegSum)
$lblRegInfo = New-Label ((T "Voor elke reparatie wordt automatisch een .reg-back-up gemaakt in:`n{0}") -f $script:BackupDir) $false
$lblRegInfo.Dock = 'Bottom'; $lblRegInfo.Height = 50; $lblRegInfo.ForeColor = [Drawing.Color]::DimGray
Add-Ctl $splitReg.Panel1 @($clbReg, $lblRegInfo)
$clbReg.BringToFront()
Add-Ctl $splitReg.Panel2 @($lvReg)
Add-Ctl $tabReg @($splitReg, $barReg)
$splitReg.BringToFront()

$btnRegScan.add_Click({
    $script:RegIssues.Clear()
    $lvReg.Items.Clear()
    $form.Cursor = [Windows.Forms.Cursors]::WaitCursor
    $i = 0; $total = $clbReg.CheckedIndices.Count
    foreach ($ci in @($clbReg.CheckedIndices)) {
        $name = $script:RegCheckKeys[$ci]
        $i++; Set-Progress $i $total; Set-Status ((T 'Register controleren: {0}') -f (T $name))
        & $script:RegChecks[[string]$name].Fn
    }
    $lvReg.BeginUpdate()
    foreach ($is in $script:RegIssues) {
        $li = New-LVItem @(('[{0}] {1}' -f (T $is.Cat), $is.Problem), $is.Data, $is.Key, $is.Value)
        $li.Tag = $is; $li.Checked = $true
        [void]$lvReg.Items.Add($li)
    }
    $lvReg.EndUpdate()
    Set-Progress 0 0; $form.Cursor = [Windows.Forms.Cursors]::Default
    $lblRegSum.Text = "$($script:RegIssues.Count) problemen gevonden"
    Set-Status $lblRegSum.Text
})
$btnRegAll.add_Click({
    $state = ($lvReg.CheckedItems.Count -lt $lvReg.Items.Count)
    $lvReg.BeginUpdate(); foreach ($i in $lvReg.Items) { $i.Checked = $state }; $lvReg.EndUpdate()
})
$btnRegFix.add_Click({
    $sel = @(Get-SelectedTags $lvReg $true)
    if ($sel.Count -eq 0) { Show-Info (T 'Er zijn geen problemen geselecteerd.'); return }
    if (-not (Confirm-Action ((T "{0} registerproblemen oplossen?`nEr wordt eerst een back-up gemaakt.") -f $sel.Count))) { return }
    if ($script:Opt.RestorePointBeforeReg) { [void](New-RestorePointSafe (T 'Sucking Simone - voor registeropschoning')) }
    $form.Cursor = [Windows.Forms.Cursors]::WaitCursor
    $r = Repair-RegIssues $sel
    $form.Cursor = [Windows.Forms.Cursors]::Default
    Show-Info ("{0} problemen opgelost, {1} mislukt.`n`nBack-up opgeslagen als:`n{2}" -f $r.Ok, $r.Fail, $r.Backup)
    $btnRegScan.PerformClick()
})
$btnRegOpen.add_Click({ if ($lvReg.SelectedItems.Count -gt 0) { Open-RegeditAt $lvReg.SelectedItems[0].Tag.Key } })
$btnRegRestore.add_Click({
    $dlg = New-Object Windows.Forms.OpenFileDialog
    $dlg.InitialDirectory = $script:BackupDir; $dlg.Filter = (T 'Registerbestanden (*.reg)|*.reg')
    if ($dlg.ShowDialog() -eq 'OK') {
        & reg.exe import "$($dlg.FileName)" 2>&1 | Out-Null
        if ($LASTEXITCODE -eq 0) { Show-Info (T 'De back-up is teruggezet.'); Write-Log ((T 'Register-back-up teruggezet: {0}') -f $dlg.FileName) }
        else { Show-Warn (T 'Terugzetten is (deels) mislukt.') }
    }
})

# ---------------------------------------------------------------------
#  Tab: Extra (met sub-tabs)
# ---------------------------------------------------------------------
$tabTools = New-Tab (T 'Extra')
$toolTabs = New-Object Windows.Forms.TabControl
$toolTabs.Dock = 'Fill'
$toolTabs.Multiline = $true
$toolTabs.Padding = New-Object Drawing.Point(10, 5)
Add-Ctl $tabTools @($toolTabs)

# ---- Programma's verwijderen ----
$tProg = New-Tab (T "Programma's verwijderen")
$lvProg = New-ListView @((T 'Naam'), (T 'Uitgever'), (T 'Versie'), (T 'Grootte'), (T 'Geinstalleerd'), (T 'Soort')) @(330, 200, 110, 90, 100, 90)
$barProg = New-Bar 'Top'
$txtProgSearch = New-Object Windows.Forms.TextBox; $txtProgSearch.Width = 220; $txtProgSearch.Margin = New-Object Windows.Forms.Padding(3, 6, 3, 0)
$chkStore = New-Object Windows.Forms.CheckBox; $chkStore.Text = (T 'Store-apps tonen'); $chkStore.AutoSize = $true; $chkStore.Margin = New-Object Windows.Forms.Padding(8, 8, 3, 0)
$btnProgUn = New-Button (T 'Verwijderen') 110
$btnProgMod = New-Button (T 'Wijzigen/Repareren') 140
$btnProgEntry = New-Button (T 'Vermelding wissen') 130
$btnProgFolder = New-Button (T 'Map openen') 100
$btnProgRefresh = New-Button (T 'Vernieuwen') 100
Add-Ctl $barProg @((New-Label (T 'Zoeken:')), $txtProgSearch, $chkStore, $btnProgUn, $btnProgMod, $btnProgEntry, $btnProgFolder, $btnProgRefresh)
Add-Ctl $tProg @($lvProg, $barProg)
$lvProg.BringToFront()
$script:ProgList = @()

function Show-Programs {
    $f = $txtProgSearch.Text.Trim()
    $lvProg.BeginUpdate(); $lvProg.Items.Clear()
    foreach ($p in $script:ProgList) {
        if ($f -and ($p.Name -notlike "*$f*") -and ($p.Publisher -notlike "*$f*")) { continue }
        $li = New-LVItem @($p.Name, $p.Publisher, $p.Version, (Format-Size $p.Size), $p.Date, (T $p.Type))
        $li.Tag = $p
        [void]$lvProg.Items.Add($li)
    }
    $lvProg.EndUpdate()
    Set-Status ((T "{0} programma's") -f $lvProg.Items.Count)
}
function Update-Programs {
    $form.Cursor = [Windows.Forms.Cursors]::WaitCursor; Set-Status (T "Programma's ophalen...")
    $script:ProgList = Get-InstalledPrograms $chkStore.Checked
    Show-Programs
    $form.Cursor = [Windows.Forms.Cursors]::Default
}
$txtProgSearch.add_TextChanged({ Show-Programs })
$chkStore.add_CheckedChanged({ Update-Programs })
$btnProgRefresh.add_Click({ Update-Programs })
$lvProg.add_DoubleClick({ $btnProgUn.PerformClick() })
$btnProgUn.add_Click({
    if ($lvProg.SelectedItems.Count -eq 0) { return }
    $p = $lvProg.SelectedItems[0].Tag
    if (-not (Confirm-Action ((T "Wil je '{0}' verwijderen?") -f $p.Name))) { return }
    try {
        if ($p.Type -eq 'Store-app') {
            Remove-AppxPackage -Package $p.Package -ErrorAction Stop
        } else {
            $us = $p.Uninstall
            if (-not $us) { Show-Warn (T 'Dit programma heeft geen verwijderopdracht. Gebruik eventueel "Vermelding wissen".'); return }
            if ($us -match '(?i)msiexec(\.exe)?\s+/I\s*\{') { $us = $us -replace '(?i)/I\s*\{', '/X{' }
            Set-Status ((T 'Bezig met verwijderen van {0}...') -f $p.Name)
            $proc = Start-Process -FilePath cmd.exe -ArgumentList "/c `"$us`"" -PassThru
            while (-not $proc.HasExited) { Start-Sleep -Milliseconds 300; [Windows.Forms.Application]::DoEvents() }
        }
        Write-Log ((T 'Programma verwijderd: {0}') -f $p.Name)
    } catch { Show-Warn ((T 'Verwijderen mislukt: {0}') -f $_.Exception.Message) }
    Update-Programs
})
$btnProgMod.add_Click({
    if ($lvProg.SelectedItems.Count -eq 0) { return }
    $p = $lvProg.SelectedItems[0].Tag
    $cmd = $p.Modify
    if (-not $cmd -and $p.Uninstall -match '(?i)msiexec.*(\{[0-9A-F\-]{36}\})') { $cmd = "msiexec.exe /I$($Matches[1])" }
    if (-not $cmd) { Show-Info (T 'Dit programma biedt geen wijzig- of reparatieoptie.'); return }
    Start-Process -FilePath cmd.exe -ArgumentList "/c `"$cmd`""
})
$btnProgEntry.add_Click({
    if ($lvProg.SelectedItems.Count -eq 0) { return }
    $p = $lvProg.SelectedItems[0].Tag
    if (-not $p.Key) { Show-Info (T 'Alleen beschikbaar voor bureaubladprogramma''s.'); return }
    if (-not (Confirm-Action ((T "Alleen de vermelding van '{0}' uit de lijst wissen?`nHet programma zelf wordt niet verwijderd. Er wordt een back-up gemaakt.") -f $p.Name))) { return }
    $bk = Backup-RegKeys @($p.Key)
    $idx = $p.Key.LastIndexOf('\'); $pk = Open-RegKey $p.Key.Substring(0, $idx) $true
    if ($pk) { $pk.DeleteSubKeyTree($p.Key.Substring($idx + 1), $false); $pk.Close() }
    Write-Log ((T 'Programmavermelding gewist: {0} (back-up {1})') -f $p.Name, $bk)
    Update-Programs
})
$btnProgFolder.add_Click({
    if ($lvProg.SelectedItems.Count -eq 0) { return }
    $p = $lvProg.SelectedItems[0].Tag
    if ($p.Location -and (Test-Path -LiteralPath $p.Location)) { Open-InExplorer $p.Location } else { Show-Info (T 'Installatiemap onbekend.') }
})

# ---- Software-updates ----
$tUpd = New-Tab (T 'Software-updates')
$lvUpd = New-ListView @((T 'Naam'), 'Id', (T 'Huidige versie'), (T 'Nieuwe versie'), (T 'Bron')) @(300, 260, 130, 130, 80) $true
$barUpd = New-Bar 'Top'
$btnUpdCheck = New-Button (T 'Controleren op updates') 170
$btnUpdSel = New-Button (T 'Geselecteerde bijwerken') 170
$btnUpdAll = New-Button (T 'Alles bijwerken') 130
$lblUpd = New-Label (T 'Werkt via winget (ingebouwd in Windows 10/11).')
Add-Ctl $barUpd @($btnUpdCheck, $btnUpdSel, $btnUpdAll, $lblUpd)
Add-Ctl $tUpd @($lvUpd, $barUpd)
$lvUpd.BringToFront()

function Update-UpdateList {
    $form.Cursor = [Windows.Forms.Cursors]::WaitCursor; Set-Status (T 'Zoeken naar software-updates (winget)...')
    $lvUpd.Items.Clear()
    $u = Get-WingetUpgrades
    $form.Cursor = [Windows.Forms.Cursors]::Default
    if ($null -eq $u) { Show-Warn (T "winget is niet gevonden.`nInstalleer 'App Installer' (App-installatieprogramma) via de Microsoft Store."); Set-Status (T 'winget niet gevonden'); return -1 }
    $lvUpd.BeginUpdate()
    foreach ($x in $u) { $li = New-LVItem @($x.Name, $x.Id, $x.Version, $x.Available, $x.Source); $li.Tag = $x; $li.Checked = $true; [void]$lvUpd.Items.Add($li) }
    $lvUpd.EndUpdate()
    Set-Status "$($u.Count) updates beschikbaar"
    return $u.Count
}
$btnUpdCheck.add_Click({ [void](Update-UpdateList) })
$btnUpdSel.add_Click({
    $sel = @(Get-SelectedTags $lvUpd $true)
    if ($sel.Count -eq 0) { Show-Info (T 'Vink eerst een of meer programma''s aan.'); return }
    $wg = Get-WingetPath
    $ids = ($sel | ForEach-Object { "'" + ($_.Id -replace "'", "''") + "'" }) -join ','
    $cmd = "`$ids = @($ids); foreach(`$i in `$ids){ Write-Host ('==> ' + `$i) -ForegroundColor Cyan; & '$wg' upgrade --id `$i -e --accept-source-agreements --accept-package-agreements --silent }; Write-Host ''; Write-Host '$(T 'Klaar. Dit venster sluit over 5 seconden.')'; Start-Sleep 5"
    Set-Status (T 'Updates worden geinstalleerd (zie het aparte venster)...')
    Start-EncodedPowerShell $cmd $true
    Write-Log ((T 'Software bijgewerkt: {0}') -f $ids)
    [void](Update-UpdateList)
})
$btnUpdAll.add_Click({
    $wg = Get-WingetPath
    if (-not $wg) { Show-Warn (T 'winget is niet gevonden.'); return }
    if (-not (Confirm-Action (T 'Alle beschikbare updates installeren?'))) { return }
    $cmd = "& '$wg' upgrade --all --include-unknown --accept-source-agreements --accept-package-agreements --silent; Write-Host ''; Write-Host '$(T 'Klaar. Dit venster sluit over 5 seconden.')'; Start-Sleep 5"
    Set-Status (T 'Alle updates worden geinstalleerd (zie het aparte venster)...')
    Start-EncodedPowerShell $cmd $true
    Write-Log (T 'Alle software bijgewerkt via winget')
    [void](Update-UpdateList)
})

# ---- Stuurprogramma's ----
$tDrv = New-Tab (T "Stuurprogramma's")
$lvDrv = New-ListView @((T 'Apparaat'), (T 'Fabrikant'), (T 'Versie'), (T 'Datum'), (T 'Klasse')) @(340, 200, 140, 100, 130)
$barDrv = New-Bar 'Top'
$btnDrvLoad = New-Button (T 'Lijst laden') 100
$btnDrvWU = New-Button (T 'Driver-updates zoeken (Windows Update)') 260
$btnDrvBackup = New-Button (T "Back-up van stuurprogramma's...") 210
$btnDrvMgr = New-Button (T 'Apparaatbeheer') 120
Add-Ctl $barDrv @($btnDrvLoad, $btnDrvWU, $btnDrvBackup, $btnDrvMgr)
Add-Ctl $tDrv @($lvDrv, $barDrv)
$lvDrv.BringToFront()
$btnDrvLoad.add_Click({
    $form.Cursor = [Windows.Forms.Cursors]::WaitCursor; Set-Status (T "Stuurprogramma's ophalen...")
    $lvDrv.BeginUpdate(); $lvDrv.Items.Clear()
    try {
        foreach ($d in @(Get-CimInstance Win32_PnPSignedDriver -ErrorAction Stop | Where-Object { $_.DeviceName } | Sort-Object DeviceName)) {
            $dt = ''; if ($d.DriverDate) { $dt = ([datetime]$d.DriverDate).ToString('dd-MM-yyyy') }
            [void]$lvDrv.Items.Add((New-LVItem @($d.DeviceName, $d.Manufacturer, $d.DriverVersion, $dt, $d.DeviceClass)))
        }
    } catch { }
    $lvDrv.EndUpdate(); $form.Cursor = [Windows.Forms.Cursors]::Default
    Set-Status ((T "{0} stuurprogramma's") -f $lvDrv.Items.Count)
})
$btnDrvWU.add_Click({ Start-Process 'ms-settings:windowsupdate-optionalupdates' })
$btnDrvMgr.add_Click({ Start-Process devmgmt.msc })
$btnDrvBackup.add_Click({
    $dlg = New-Object Windows.Forms.FolderBrowserDialog
    $dlg.Description = (T "Kies een (lege) map voor de back-up van alle stuurprogramma's van derden")
    if ($dlg.ShowDialog() -ne 'OK') { return }
    $dest = $dlg.SelectedPath -replace "'", "''"
    $msgExp = (T "Stuurprogramma's exporteren...") -replace "'", "''"; $msgDone = (T 'Klaar.') -replace "'", "''"
    Start-EncodedPowerShell "Write-Host '$msgExp'; Export-WindowsDriver -Online -Destination '$dest' | Out-Null; Write-Host '$msgDone'; Start-Sleep 4" $true
    Open-InExplorer $dlg.SelectedPath
})

# ---- Opstarten ----
$tStart = New-Tab (T 'Opstarten')
$lvStart = New-ListView @('Status', (T 'Naam'), (T 'Locatie'), (T 'Opdracht')) @(90, 230, 220, 520)
$barStart = New-Bar 'Top'
$btnStOn = New-Button (T 'Inschakelen') 100
$btnStOff = New-Button (T 'Uitschakelen') 100
$btnStDel = New-Button (T 'Verwijderen') 100
$btnStLoc = New-Button (T 'Locatie openen') 120
$btnStRef = New-Button (T 'Vernieuwen') 100
Add-Ctl $barStart @($btnStOn, $btnStOff, $btnStDel, $btnStLoc, $btnStRef)
Add-Ctl $tStart @($lvStart, $barStart)
$lvStart.BringToFront()

function Update-Startup {
    $lvStart.BeginUpdate(); $lvStart.Items.Clear()
    foreach ($e in (Get-StartupEntries)) {
        $st = (T 'Uit'); if ($e.Enabled) { $st = (T 'Aan') }
        $li = New-LVItem @($st, $e.Name, $e.Location, $e.Command); $li.Tag = $e
        if (-not $e.Enabled) { $li.ForeColor = [Drawing.Color]::Gray }
        [void]$lvStart.Items.Add($li)
    }
    $lvStart.EndUpdate()
}
function Set-StartupEnabled([bool]$On) {
    foreach ($e in (Get-SelectedTags $lvStart)) {
        try {
            if ($e.Kind -eq 'Task') {
                if ($On) { Enable-ScheduledTask -TaskName $e.TaskName -TaskPath $e.TaskPath -ErrorAction Stop | Out-Null }
                else { Disable-ScheduledTask -TaskName $e.TaskName -TaskPath $e.TaskPath -ErrorAction Stop | Out-Null }
            } else { Set-ApprovedState $e.Approved $e.ApprovedName $On }
            Write-Log ((T 'Opstartitem {0}: {1}') -f ($(if ($On) { T 'ingeschakeld' } else { T 'uitgeschakeld' })), $e.Name)
        } catch { Show-Warn ((T "Kon '{0}' niet wijzigen: {1}") -f $e.Name, $_.Exception.Message) }
    }
    Update-Startup
}
$btnStOn.add_Click({ Set-StartupEnabled $true })
$btnStOff.add_Click({ Set-StartupEnabled $false })
$btnStRef.add_Click({ Update-Startup })
$btnStDel.add_Click({
    $sel = @(Get-SelectedTags $lvStart)
    if ($sel.Count -eq 0) { return }
    if (-not (Confirm-Action ((T "{0} opstartitem(s) definitief verwijderen?`nTip: uitschakelen is omkeerbaar, verwijderen niet.") -f $sel.Count))) { return }
    foreach ($e in $sel) {
        try {
            switch ($e.Kind) {
                'Run' {
                    [void](Backup-RegKeys @($e.Key))
                    $k = Open-RegKey $e.Key $true; if ($k) { $k.DeleteValue($e.Name, $false); $k.Close() }
                    $a = Open-RegKey $e.Approved $true; if ($a) { $a.DeleteValue($e.ApprovedName, $false); $a.Close() }
                }
                'Folder' { Remove-ToRecycleBin $e.Path }
                'Task'   { Unregister-ScheduledTask -TaskName $e.TaskName -TaskPath $e.TaskPath -Confirm:$false -ErrorAction Stop }
            }
            Write-Log ((T 'Opstartitem verwijderd: {0}') -f $e.Name)
        } catch { Show-Warn ((T "Kon '{0}' niet verwijderen: {1}") -f $e.Name, $_.Exception.Message) }
    }
    Update-Startup
})
$btnStLoc.add_Click({
    if ($lvStart.SelectedItems.Count -eq 0) { return }
    $e = $lvStart.SelectedItems[0].Tag
    switch ($e.Kind) {
        'Run'    { Open-RegeditAt $e.Key }
        'Folder' { Open-InExplorer $e.Path }
        'Task'   { Start-Process taskschd.msc }
    }
})

# ---- Contextmenu ----
$tCtx = New-Tab (T 'Contextmenu')
$lvCtx = New-ListView @('Status', (T 'Naam'), (T 'Waar'), (T 'Omschrijving'), (T 'Bestand')) @(70, 220, 140, 230, 400)
$barCtx = New-Bar 'Top'
$btnCxOn = New-Button (T 'Inschakelen') 100
$btnCxOff = New-Button (T 'Uitschakelen') 100
$btnCxRef = New-Button (T 'Vernieuwen') 100
$lblCx = New-Label (T 'Uitbreidingen in het klassieke rechtermuisknopmenu van Verkenner.')
Add-Ctl $barCtx @($btnCxOn, $btnCxOff, $btnCxRef, $lblCx)
Add-Ctl $tCtx @($lvCtx, $barCtx)
$lvCtx.BringToFront()
function Update-Context {
    $lvCtx.BeginUpdate(); $lvCtx.Items.Clear()
    foreach ($e in (Get-ContextMenuEntries)) {
        $st = (T 'Uit'); if ($e.Enabled) { $st = (T 'Aan') }
        $li = New-LVItem @($st, $e.Name, $e.Where, $e.Desc, $e.File); $li.Tag = $e
        if (-not $e.Enabled) { $li.ForeColor = [Drawing.Color]::Gray }
        [void]$lvCtx.Items.Add($li)
    }
    $lvCtx.EndUpdate()
}
function Set-ContextEnabled([bool]$On) {
    foreach ($e in (Get-SelectedTags $lvCtx)) {
        if (-not $e.Toggleable) { Show-Info ((T "'{0}' kan niet worden in- of uitgeschakeld.") -f $e.Name); continue }
        try {
            $k = [Microsoft.Win32.Registry]::ClassesRoot.OpenSubKey($e.Key, $true)
            $v = $e.Default.TrimStart('-')
            if (-not $On) { $v = '-' + $v }
            $k.SetValue('', $v); $k.Close()
            Write-Log ((T 'Contextmenu {0}: {1}') -f $e.Name, $v)
        } catch { Show-Warn ((T "Kon '{0}' niet wijzigen: {1}") -f $e.Name, $_.Exception.Message) }
    }
    Update-Context
}
$btnCxOn.add_Click({ Set-ContextEnabled $true })
$btnCxOff.add_Click({ Set-ContextEnabled $false })
$btnCxRef.add_Click({ Update-Context })

# ---- Browser-extensies ----
$tExt = New-Tab (T 'Browser-extensies')
$lvExt = New-ListView @('Browser', (T 'Profiel'), (T 'Naam'), (T 'Versie'), 'Id') @(130, 120, 330, 90, 300)
$barExt = New-Bar 'Top'
$btnExRef = New-Button (T 'Vernieuwen') 100
$btnExDel = New-Button (T 'Verwijderen') 100
$btnExDir = New-Button (T 'Map openen') 100
Add-Ctl $barExt @($btnExRef, $btnExDel, $btnExDir, (New-Label (T 'Sluit de browser voordat je extensies verwijdert.')))
Add-Ctl $tExt @($lvExt, $barExt)
$lvExt.BringToFront()
function Update-Extensions {
    $form.Cursor = [Windows.Forms.Cursors]::WaitCursor
    $lvExt.BeginUpdate(); $lvExt.Items.Clear()
    foreach ($e in (Get-BrowserExtensions)) { $li = New-LVItem @($e.Browser, $e.Profile, $e.Name, $e.Version, $e.Id); $li.Tag = $e; [void]$lvExt.Items.Add($li) }
    $lvExt.EndUpdate(); $form.Cursor = [Windows.Forms.Cursors]::Default
    Set-Status ((T '{0} extensies gevonden') -f $lvExt.Items.Count)
}
$btnExRef.add_Click({ Update-Extensions })
$btnExDir.add_Click({ if ($lvExt.SelectedItems.Count -gt 0) { Open-InExplorer $lvExt.SelectedItems[0].Tag.Path } })
$btnExDel.add_Click({
    $sel = @(Get-SelectedTags $lvExt)
    if ($sel.Count -eq 0) { return }
    if (-not (Confirm-Action ((T '{0} extensie(s) verwijderen?') -f $sel.Count))) { return }
    $sel = Resolve-RunningApps @($sel)
    if ($null -eq $sel) { return }
    foreach ($e in @($sel)) {
        try {
            Remove-Item -LiteralPath $e.Path -Recurse -Force -ErrorAction Stop
            if ($e.Kind -eq 'Chromium') {
                foreach ($sub in @('Local Extension Settings', 'Sync Extension Settings', 'Managed Extension Settings')) {
                    $p = Join-Path $e.ProfileDir "$sub\$($e.Id)"
                    if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue }
                }
            }
            Write-Log ((T 'Extensie verwijderd: {0} - {1}') -f $e.Browser, $e.Name)
        } catch { Show-Warn ((T "Kon '{0}' niet verwijderen: {1}") -f $e.Name, $_.Exception.Message) }
    }
    Update-Extensions
})

# ---- Schijfanalyse ----
$tDisk = New-Tab (T 'Schijfanalyse')
$barDisk = New-Bar 'Top'
$txtDiskPath = New-Object Windows.Forms.TextBox; $txtDiskPath.Width = 300; $txtDiskPath.Text = "$env:SystemDrive\"; $txtDiskPath.Margin = New-Object Windows.Forms.Padding(3, 6, 3, 0)
$btnDiskBrowse = New-Button (T 'Bladeren...') 90
$btnDiskRun = New-Button (T 'Analyseren') 100
$btnDiskStop = New-Button (T 'Stoppen') 80
$btnDiskShow = New-Button (T 'Tonen in Verkenner') 140
$btnDiskDel = New-Button (T 'Naar prullenbak') 120
Add-Ctl $barDisk @((New-Label (T 'Map:')), $txtDiskPath, $btnDiskBrowse, $btnDiskRun, $btnDiskStop, $btnDiskShow, $btnDiskDel)
$splitDisk = New-Object Windows.Forms.SplitContainer
$splitDisk.Size = New-Object Drawing.Size(1000, 600)
$splitDisk.Dock = 'Fill'; $splitDisk.FixedPanel = 'Panel1'; $splitDisk.SplitterDistance = 340
$lvDiskCat = New-ListView @((T 'Categorie'), (T 'Bestanden'), (T 'Grootte'), '%') @(130, 80, 80, 45)
$lvDiskFiles = New-ListView @((T 'Bestand'), (T 'Grootte'), (T 'Gewijzigd'), (T 'Map')) @(260, 90, 120, 420)
Add-Ctl $splitDisk.Panel1 @($lvDiskCat)
Add-Ctl $splitDisk.Panel2 @($lvDiskFiles)
Add-Ctl $tDisk @($splitDisk, $barDisk)
$splitDisk.BringToFront()
$script:DiskBig = New-Object System.Collections.Generic.List[IO.FileInfo]

function Show-DiskFiles([string]$Cat) {
    $lvDiskFiles.BeginUpdate(); $lvDiskFiles.Items.Clear()
    $src = $script:DiskBig
    $n = 0
    foreach ($f in $src) {
        if ($Cat -and $Cat -ne 'Alles') {
            $c = $script:ExtCat[$f.Extension.ToLower()]; if (-not $c) { $c = 'Overig' }
            if ($c -ne $Cat) { continue }
        }
        $li = New-LVItem @($f.Name, (Format-Size $f.Length), $f.LastWriteTime.ToString('dd-MM-yyyy'), $f.DirectoryName); $li.Tag = $f.FullName
        [void]$lvDiskFiles.Items.Add($li)
        $n++; if ($n -ge 1500) { break }
    }
    $lvDiskFiles.EndUpdate()
}
$btnDiskBrowse.add_Click({
    $dlg = New-Object Windows.Forms.FolderBrowserDialog
    if ($dlg.ShowDialog() -eq 'OK') { $txtDiskPath.Text = $dlg.SelectedPath }
})
$btnDiskStop.add_Click({ $script:CancelWalk = $true })
$btnDiskRun.add_Click({
    $root = $txtDiskPath.Text.Trim()
    if (-not (Test-Path -LiteralPath $root)) { Show-Warn (T 'Deze map bestaat niet.'); return }
    $script:DiskStats = @{}
    $script:DiskTotal = 0L
    $script:DiskBig.Clear()
    $lvDiskCat.Items.Clear(); $lvDiskFiles.Items.Clear()
    $form.Cursor = [Windows.Forms.Cursors]::AppStarting
    $count = Invoke-FileWalk $root {
        param($f)
        $c = $script:ExtCat[$f.Extension.ToLower()]; if (-not $c) { $c = 'Overig' }
        $st = $script:DiskStats[$c]
        if (-not $st) { $st = @{ N = 0; B = 0L }; $script:DiskStats[$c] = $st }
        $st.N++; $st.B += $f.Length
        $script:DiskTotal += $f.Length
        if ($f.Length -ge 1MB) { $script:DiskBig.Add($f) }
    } (T 'Schijfanalyse')
    $form.Cursor = [Windows.Forms.Cursors]::Default
    $sorted = @($script:DiskBig | Sort-Object Length -Descending)
    $script:DiskBig.Clear(); foreach ($f in $sorted) { $script:DiskBig.Add($f) }
    $lvDiskCat.BeginUpdate()
    $li = New-LVItem @((T 'Alles'), ('{0:N0}' -f $count), (Format-Size $script:DiskTotal), '100'); $li.Tag = 'Alles'; [void]$lvDiskCat.Items.Add($li)
    foreach ($kv in @($script:DiskStats.GetEnumerator() | Sort-Object { $_.Value.B } -Descending)) {
        $pct = 0; if ($script:DiskTotal -gt 0) { $pct = [Math]::Round(100 * $kv.Value.B / $script:DiskTotal, 1) }
        $li = New-LVItem @((T $kv.Key), ('{0:N0}' -f $kv.Value.N), (Format-Size $kv.Value.B), $pct); $li.Tag = $kv.Key
        [void]$lvDiskCat.Items.Add($li)
    }
    $lvDiskCat.EndUpdate()
    Show-DiskFiles 'Alles'
    Set-Status ((T "Analyse klaar: {0:N0} bestanden, {1}") -f $count, (Format-Size $script:DiskTotal))
})
$lvDiskCat.add_SelectedIndexChanged({ if ($lvDiskCat.SelectedItems.Count -gt 0) { Show-DiskFiles ([string]$lvDiskCat.SelectedItems[0].Tag) } })
$btnDiskShow.add_Click({ if ($lvDiskFiles.SelectedItems.Count -gt 0) { Open-InExplorer $lvDiskFiles.SelectedItems[0].Tag } })
$lvDiskFiles.add_DoubleClick({ $btnDiskShow.PerformClick() })
$btnDiskDel.add_Click({
    $sel = @(Get-SelectedTags $lvDiskFiles)
    if ($sel.Count -eq 0) { return }
    if (-not (Confirm-Action ((T '{0} bestand(en) naar de prullenbak verplaatsen?') -f $sel.Count))) { return }
    foreach ($p in $sel) { try { Remove-ToRecycleBin $p } catch { } }
    foreach ($li in @($lvDiskFiles.SelectedItems)) { if (-not (Test-Path -LiteralPath $li.Tag)) { $lvDiskFiles.Items.Remove($li) } }
})

# ---- Dubbele bestanden ----
$tDup = New-Tab (T 'Dubbele bestanden')
$barDup = New-Bar 'Top'
$barDup.WrapContents = $true; $barDup.Height = 74
$txtDupPath = New-Object Windows.Forms.TextBox; $txtDupPath.Width = 260; $txtDupPath.Text = $env:USERPROFILE; $txtDupPath.Margin = New-Object Windows.Forms.Padding(3, 6, 3, 0)
$btnDupBrowse = New-Button (T 'Bladeren...') 90
$numDupMin = New-Object Windows.Forms.NumericUpDown; $numDupMin.Maximum = 10000000; $numDupMin.Value = 100; $numDupMin.Width = 80; $numDupMin.Margin = New-Object Windows.Forms.Padding(3, 6, 3, 0)
function New-Check([string]$Text, [bool]$On) { $c = New-Object Windows.Forms.CheckBox; $c.Text = $Text; $c.Checked = $On; $c.AutoSize = $true; $c.Margin = New-Object Windows.Forms.Padding(6, 8, 3, 0); return $c }
$chkDupName = New-Check (T 'Naam') $false
$chkDupSize = New-Check (T 'Grootte') $true
$chkDupDate = New-Check (T 'Datum') $false
$chkDupHash = New-Check (T 'Inhoud') $true
$chkDupHidden = New-Check (T 'Verborgen/systeem overslaan') $true
$btnDupRun = New-Button (T 'Zoeken') 80
$btnDupStop = New-Button (T 'Stoppen') 80
Add-Ctl $barDup @((New-Label (T 'Map:')), $txtDupPath, $btnDupBrowse, (New-Label (T 'Min. KB:')), $numDupMin, (New-Label (T 'Vergelijk op:')), $chkDupName, $chkDupSize, $chkDupDate, $chkDupHash, $chkDupHidden, $btnDupRun, $btnDupStop)
$barDup2 = New-Bar 'Bottom'
$btnDupMark = New-Button (T 'Alles behalve de eerste selecteren') 230
$btnDupClear = New-Button (T 'Selectie wissen') 120
$btnDupDel = New-Button (T 'Geselecteerde naar prullenbak') 210
$btnDupShow = New-Button (T 'Tonen in Verkenner') 140
$lblDup = New-Label ''
Add-Ctl $barDup2 @($btnDupMark, $btnDupClear, $btnDupDel, $btnDupShow, $lblDup)
$lvDup = New-ListView @((T 'Bestand'), (T 'Map'), (T 'Grootte'), (T 'Gewijzigd')) @(260, 520, 100, 130) $true
$lvDup.ShowGroups = $true
Add-Ctl $tDup @($lvDup, $barDup, $barDup2)
$lvDup.BringToFront()

$btnDupBrowse.add_Click({ $dlg = New-Object Windows.Forms.FolderBrowserDialog; if ($dlg.ShowDialog() -eq 'OK') { $txtDupPath.Text = $dlg.SelectedPath } })
$btnDupStop.add_Click({ $script:CancelWalk = $true })
$btnDupRun.add_Click({
    $root = $txtDupPath.Text.Trim()
    if (-not (Test-Path -LiteralPath $root)) { Show-Warn (T 'Deze map bestaat niet.'); return }
    if (-not ($chkDupName.Checked -or $chkDupSize.Checked -or $chkDupDate.Checked -or $chkDupHash.Checked)) { Show-Info (T 'Kies minstens een vergelijkingscriterium.'); return }
    $script:DupMin = [long]$numDupMin.Value * 1KB
    $script:DupSkipHidden = $chkDupHidden.Checked
    $script:DupKeyName = $chkDupName.Checked
    $script:DupKeySize = ($chkDupSize.Checked -or $chkDupHash.Checked)
    $script:DupKeyDate = $chkDupDate.Checked
    $script:DupGroups = @{}
    $lvDup.Items.Clear(); $lvDup.Groups.Clear()
    $form.Cursor = [Windows.Forms.Cursors]::AppStarting
    [void](Invoke-FileWalk $root {
        param($f)
        if ($f.Length -lt $script:DupMin -or $f.Length -eq 0) { return }
        if ($script:DupSkipHidden -and ($f.Attributes -band ([IO.FileAttributes]::Hidden -bor [IO.FileAttributes]::System))) { return }
        $k = ''
        if ($script:DupKeySize) { $k += [string]$f.Length + '|' }
        if ($script:DupKeyName) { $k += $f.Name.ToLowerInvariant() + '|' }
        if ($script:DupKeyDate) { $k += [string]$f.LastWriteTimeUtc.Ticks }
        $g = $script:DupGroups[$k]
        if (-not $g) { $g = New-Object System.Collections.Generic.List[IO.FileInfo]; $script:DupGroups[$k] = $g }
        $g.Add($f)
    } (T 'Bestanden verzamelen'))
    $groups = @($script:DupGroups.Values | Where-Object { $_.Count -gt 1 })
    if ($chkDupHash.Checked -and -not $script:CancelWalk) {
        $final = New-Object System.Collections.ArrayList
        $gi = 0
        foreach ($g in $groups) {
            $gi++; Set-Progress $gi $groups.Count
            Set-Status ((T "Inhoud vergelijken: groep {0} van {1}") -f $gi, $groups.Count)
            if ($script:CancelWalk) { break }
            $byHash = @{}
            foreach ($f in $g) {
                try { $h = (Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256 -ErrorAction Stop).Hash } catch { continue }
                if (-not $byHash[$h]) { $byHash[$h] = New-Object System.Collections.Generic.List[IO.FileInfo] }
                $byHash[$h].Add($f)
            }
            foreach ($hg in $byHash.Values) { if ($hg.Count -gt 1) { [void]$final.Add($hg) } }
        }
        $groups = @($final)
    }
    Set-Progress 0 0
    $groups = @($groups | Sort-Object { $_[0].Length * $_.Count } -Descending)
    $lvDup.BeginUpdate()
    $n = 0; $waste = 0L
    foreach ($g in $groups) {
        $n++
        $waste += $g[0].Length * ($g.Count - 1)
        $grp = New-Object Windows.Forms.ListViewGroup(((T "Groep {0}: {1} x {2}") -f $n, $g.Count, (Format-Size $g[0].Length)))
        [void]$lvDup.Groups.Add($grp)
        foreach ($f in $g) {
            $li = New-LVItem @($f.Name, $f.DirectoryName, (Format-Size $f.Length), $f.LastWriteTime.ToString('dd-MM-yyyy HH:mm'))
            $li.Tag = $f.FullName; $li.Group = $grp
            [void]$lvDup.Items.Add($li)
        }
        if ($n -ge 3000) { break }
    }
    $lvDup.EndUpdate()
    $form.Cursor = [Windows.Forms.Cursors]::Default
    $lblDup.Text = (T '{0} groepen met dubbele bestanden, {1} te winnen') -f $groups.Count, (Format-Size $waste)
    Set-Status $lblDup.Text
})
$btnDupMark.add_Click({
    $lvDup.BeginUpdate()
    foreach ($g in $lvDup.Groups) { $first = $true; foreach ($li in $g.Items) { $li.Checked = -not $first; $first = $false } }
    $lvDup.EndUpdate()
})
$btnDupClear.add_Click({ $lvDup.BeginUpdate(); foreach ($li in $lvDup.Items) { $li.Checked = $false }; $lvDup.EndUpdate() })
$btnDupShow.add_Click({ if ($lvDup.SelectedItems.Count -gt 0) { Open-InExplorer $lvDup.SelectedItems[0].Tag } })
$btnDupDel.add_Click({
    $items = @($lvDup.CheckedItems)
    if ($items.Count -eq 0) { Show-Info (T 'Vink eerst de bestanden aan die weg mogen.'); return }
    foreach ($g in $lvDup.Groups) {
        $all = $true; foreach ($li in $g.Items) { if (-not $li.Checked) { $all = $false } }
        if ($all -and $g.Items.Count -gt 0) { if (-not (Confirm-Action ((T "In '{0}' zijn ALLE exemplaren geselecteerd. Toch doorgaan?") -f $g.Header))) { return } else { break } }
    }
    if (-not (Confirm-Action ((T '{0} bestand(en) naar de prullenbak verplaatsen?') -f $items.Count))) { return }
    foreach ($li in $items) { try { Remove-ToRecycleBin $li.Tag; $lvDup.Items.Remove($li) } catch { } }
    Write-Log ((T 'Dubbele bestanden: {0} naar prullenbak') -f $items.Count)
})

# ---- Systeemherstel ----
$tRest = New-Tab (T 'Systeemherstel')
$lvRest = New-ListView @((T 'Datum en tijd'), (T 'Omschrijving'), (T 'Soort'), (T 'Nr.')) @(160, 420, 180, 60)
$barRest = New-Bar 'Top'
$btnRsRef = New-Button (T 'Vernieuwen') 100
$btnRsNew = New-Button (T 'Herstelpunt maken') 140
$btnRsDel = New-Button (T 'Verwijderen') 100
$btnRsOpen = New-Button (T 'Systeemherstel openen') 160
$btnRsCfg = New-Button (T 'Systeembescherming...') 160
Add-Ctl $barRest @($btnRsRef, $btnRsNew, $btnRsDel, $btnRsOpen, $btnRsCfg)
Add-Ctl $tRest @($lvRest, $barRest)
$lvRest.BringToFront()
function Update-Restore {
    $lvRest.BeginUpdate(); $lvRest.Items.Clear()
    $script:RestoreList = Get-RestorePointList
    foreach ($r in @($script:RestoreList | Sort-Object Time -Descending)) {
        $li = New-LVItem @($r.Time.ToString('dd-MM-yyyy HH:mm'), $r.Desc, $r.Type, $r.Seq); $li.Tag = $r
        [void]$lvRest.Items.Add($li)
    }
    $lvRest.EndUpdate()
    if ($lvRest.Items.Count -eq 0) { Set-Status (T 'Geen herstelpunten gevonden (of Systeembescherming staat uit).') }
}
$btnRsRef.add_Click({ Update-Restore })
$btnRsNew.add_Click({
    $d = [Microsoft.VisualBasic.Interaction]::InputBox((T 'Omschrijving van het herstelpunt:'), $script:AppName, (T 'Handmatig herstelpunt (Sucking Simone)'))
    if ($d) { $form.Cursor = [Windows.Forms.Cursors]::WaitCursor; [void](New-RestorePointSafe $d); $form.Cursor = [Windows.Forms.Cursors]::Default; Update-Restore }
})
$btnRsDel.add_Click({
    $sel = @(Get-SelectedTags $lvRest)
    if ($sel.Count -eq 0) { return }
    $newest = ($script:RestoreList | Measure-Object -Property Seq -Maximum).Maximum
    if ($sel | Where-Object { $_.Seq -eq $newest }) { Show-Warn (T 'Het meest recente herstelpunt kan niet worden verwijderd (veiligheidsmaatregel).'); return }
    if (-not (Confirm-Action ((T '{0} herstelpunt(en) verwijderen?') -f $sel.Count))) { return }
    $shadows = @(Get-CimInstance Win32_ShadowCopy -ErrorAction SilentlyContinue)
    $fail = 0
    foreach ($r in $sel) {
        $best = $null; $bd = [double]::MaxValue
        foreach ($s in $shadows) { $d = [Math]::Abs(($s.InstallDate - $r.Time).TotalMinutes); if ($d -lt $bd) { $bd = $d; $best = $s } }
        if ($best -and $bd -le 15) { & vssadmin.exe delete shadows "/Shadow=$($best.ID)" /Quiet | Out-Null; Write-Log ((T 'Herstelpunt verwijderd: {0}') -f $r.Desc) }
        else { $fail++ }
    }
    if ($fail -gt 0) { Show-Warn ((T '{0} herstelpunt(en) konden niet aan een schaduwkopie worden gekoppeld en zijn niet verwijderd.') -f $fail) }
    Update-Restore
})
$btnRsOpen.add_Click({ Start-Process rstrui.exe })
$btnRsCfg.add_Click({ Start-Process SystemPropertiesProtection.exe })

# ---- Schijf wissen ----
$tWipe = New-Tab (T 'Schijf wissen')
$wipePanel = New-Object Windows.Forms.FlowLayoutPanel
$wipePanel.Dock = 'Fill'; $wipePanel.FlowDirection = 'TopDown'; $wipePanel.WrapContents = $false; $wipePanel.Padding = New-Object Windows.Forms.Padding(12)
$lblWipeInfo = New-Label ((T "Overschrijf vrije ruimte zodat eerder verwijderde bestanden niet meer te herstellen zijn, of wis een complete (niet-systeem) schijf.`n") +
    (T "Let op: bij SSD's is 'Vrije ruimte' minder zinvol; TRIM regelt dit meestal al. Hele schijf wissen is ONOMKEERBAAR."))
$lblWipeInfo.MaximumSize = New-Object Drawing.Size(860, 0)
$cmbWipe = New-Object Windows.Forms.ComboBox; $cmbWipe.DropDownStyle = 'DropDownList'; $cmbWipe.Width = 360
$rbFree = New-Object Windows.Forms.RadioButton; $rbFree.Text = (T 'Alleen vrije ruimte (cipher /w, 3 doorgangen: 0x00, 0xFF, willekeurig)'); $rbFree.AutoSize = $true; $rbFree.Checked = $true
$rbFull = New-Object Windows.Forms.RadioButton; $rbFull.Text = (T 'Hele schijf (volledig formatteren met nullen, kies aantal doorgangen)'); $rbFull.AutoSize = $true
$pnlPass = New-Object Windows.Forms.FlowLayoutPanel; $pnlPass.AutoSize = $true
$numPass = New-Object Windows.Forms.NumericUpDown; $numPass.Minimum = 1; $numPass.Maximum = 7; $numPass.Value = 1; $numPass.Width = 60
Add-Ctl $pnlPass @((New-Label (T 'Doorgangen (hele schijf):')), $numPass)
$btnWipe = New-Button (T 'Wissen starten') 160
$btnWipeRef = New-Button (T 'Stations vernieuwen') 160
$pnlWipeBtns = New-Object Windows.Forms.FlowLayoutPanel; $pnlWipeBtns.AutoSize = $true
Add-Ctl $pnlWipeBtns @($btnWipe, $btnWipeRef)
Add-Ctl $wipePanel @($lblWipeInfo, (New-Label (T 'Station:')), $cmbWipe, $rbFree, $rbFull, $pnlPass, $pnlWipeBtns)
Add-Ctl $tWipe @($wipePanel)
$script:WipeDrives = @()
function Update-WipeDrives {
    $cmbWipe.Items.Clear()
    $script:WipeDrives = @([IO.DriveInfo]::GetDrives() | Where-Object { $_.IsReady -and ($_.DriveType -eq 'Fixed' -or $_.DriveType -eq 'Removable') })
    foreach ($d in $script:WipeDrives) {
        $lbl = $d.VolumeLabel; if (-not $lbl) { $lbl = (T 'Lokaal station') }
        [void]$cmbWipe.Items.Add(((T '{0} {1} - {2} vrij van {3}') -f $d.Name, $lbl, (Format-Size $d.AvailableFreeSpace), (Format-Size $d.TotalSize)))
    }
    if ($cmbWipe.Items.Count -gt 0) { $cmbWipe.SelectedIndex = 0 }
}
$btnWipeRef.add_Click({ Update-WipeDrives })
$btnWipe.add_Click({
    if ($cmbWipe.SelectedIndex -lt 0) { return }
    $d = $script:WipeDrives[$cmbWipe.SelectedIndex]
    $letter = $d.Name.Substring(0, 1)
    if ($rbFree.Checked) {
        if (-not (Confirm-Action ((T 'Vrije ruimte op {0} overschrijven? Dit kan lang duren. Bestaande bestanden blijven intact.') -f $d.Name))) { return }
        Start-Process cmd.exe -ArgumentList "/k cipher /w:$($letter):\"
        Write-Log ((T 'Vrije ruimte wissen gestart op {0}') -f $d.Name)
    } else {
        $sys = $env:SystemDrive.Substring(0, 1)
        if ($letter -eq $sys) { Show-Warn (T 'Het Windows-station kan niet volledig worden gewist.'); return }
        $typed = [Microsoft.VisualBasic.Interaction]::InputBox(((T "ALLE GEGEVENS op station {0}: worden onherroepelijk vernietigd.`n`nTyp de stationsletter ({0}) ter bevestiging:") -f $letter), $script:AppName, '')
        if ($typed.Trim().ToUpper() -ne $letter.ToUpper()) { Show-Info (T 'Geannuleerd.'); return }
        $n = [int]$numPass.Value
        $tplPass = ((T 'Doorgang {0} van {1} - station {2}: wordt volledig overschreven...') -replace "'", "''")
        $msgDone = (T 'Klaar.') -replace "'", "''"; $msgEnter = (T 'Druk op Enter om te sluiten') -replace "'", "''"
        $cmd = "for(`$i=1;`$i -le $n;`$i++){ Write-Host ('$tplPass' -f `$i, $n, '$letter'); Format-Volume -DriveLetter $letter -FileSystem NTFS -Full -Force -NewFileSystemLabel 'Gewist' | Out-Null }; Write-Host '$msgDone'; Read-Host '$msgEnter'"
        Start-EncodedPowerShell $cmd $false
        Write-Log ((T 'Hele schijf wissen gestart op {0}: ({1} doorgangen)') -f $letter, $n)
    }
})

Add-Ctl $toolTabs @($tProg, $tUpd, $tDrv, $tStart, $tCtx, $tExt, $tDisk, $tDup, $tRest, $tWipe)

# Gegevens pas laden wanneer een sub-tab voor het eerst wordt geopend
$script:Loaded = @{}
$toolTabs.add_SelectedIndexChanged({
    $t = $toolTabs.SelectedTab
    if ($script:Loaded[$t.Text]) { return }
    $script:Loaded[$t.Text] = $true
    if ($t -eq $tProg)        { Update-Programs }
    elseif ($t -eq $tStart)   { Update-Startup }
    elseif ($t -eq $tCtx)     { Update-Context }
    elseif ($t -eq $tExt)     { Update-Extensions }
    elseif ($t -eq $tRest)    { Update-Restore }
    elseif ($t -eq $tWipe)    { Update-WipeDrives }
})
$tabs.add_SelectedIndexChanged({
    if ($tabs.SelectedTab -eq $tabTools -and -not $script:Loaded[$tProg.Text]) {
        $script:Loaded[$tProg.Text] = $true; Update-Programs
    }
})

# ---------------------------------------------------------------------
#  Tab: Opties
# ---------------------------------------------------------------------
$tabOpt = New-Tab (T 'Opties')
$optPanel = New-Object Windows.Forms.FlowLayoutPanel
$optPanel.Dock = 'Fill'; $optPanel.FlowDirection = 'TopDown'; $optPanel.WrapContents = $false; $optPanel.Padding = New-Object Windows.Forms.Padding(12); $optPanel.AutoScroll = $true
$chkAge = New-Check (T 'Tijdelijke Windows-bestanden alleen verwijderen als ze ouder zijn dan 24 uur (aanbevolen)') ([bool]$script:Opt.AgeFilter)
$chkSecure = New-Check (T 'Veilig verwijderen: bestanden eerst overschrijven met nullen (trager)') ([bool]$script:Opt.Secure)
$chkRP = New-Check (T 'Systeemherstelpunt maken voordat registerproblemen worden opgelost') ([bool]$script:Opt.RestorePointBeforeReg)
$chkAuto = New-Check (T 'Geopende browsers/apps automatisch sluiten bij opschonen (zonder te vragen)') ([bool]$script:Opt.AutoClose)
$lblExcl = New-Label (T 'Uitsluitingen (deze mappen/bestanden worden nooit opgeschoond):')
$lblExcl.Margin = New-Object Windows.Forms.Padding(3, 18, 3, 3)
$lbExcl = New-Object Windows.Forms.ListBox; $lbExcl.Width = 640; $lbExcl.Height = 160
foreach ($e in $script:Opt.Exclusions) { [void]$lbExcl.Items.Add($e) }
$pnlExcl = New-Object Windows.Forms.FlowLayoutPanel; $pnlExcl.AutoSize = $true
$btnExAdd = New-Button (T 'Map toevoegen...') 130
$btnExFile = New-Button (T 'Bestand toevoegen...') 140
$btnExRem = New-Button (T 'Verwijderen') 100
Add-Ctl $pnlExcl @($btnExAdd, $btnExFile, $btnExRem)
$pnlMisc = New-Object Windows.Forms.FlowLayoutPanel; $pnlMisc.AutoSize = $true; $pnlMisc.Margin = New-Object Windows.Forms.Padding(0, 18, 0, 0)
$btnLog = New-Button (T 'Logboek openen') 130
$btnBk = New-Button (T 'Back-upmap openen') 140
Add-Ctl $pnlMisc @($btnLog, $btnBk)
$lblAbout = New-Label ((T "Sucking Simone {0} - geen account, geen licentie, geen telemetrie, geen advertenties.`nInstellingen: {1}") -f $script:AppVersion, $script:SettingsFile)
$lblAbout.ForeColor = [Drawing.Color]::DimGray; $lblAbout.Margin = New-Object Windows.Forms.Padding(3, 18, 3, 3)
$pnlLang = New-Object Windows.Forms.FlowLayoutPanel; $pnlLang.AutoSize = $true; $pnlLang.Margin = New-Object Windows.Forms.Padding(0, 12, 0, 0)
$cmbLang = New-Object Windows.Forms.ComboBox; $cmbLang.DropDownStyle = 'DropDownList'; $cmbLang.Width = 230
$script:LangCodes = @('auto', 'nl', 'en')
[void]$cmbLang.Items.Add((T 'Automatisch (systeemtaal)')); [void]$cmbLang.Items.Add('Nederlands'); [void]$cmbLang.Items.Add('English')
$ix = [array]::IndexOf($script:LangCodes, [string]$script:Opt.Lang); if ($ix -lt 0) { $ix = 0 }; $cmbLang.SelectedIndex = $ix
$btnRestart = New-Button (T 'Nu herstarten') 130
$btnRestart.Visible = $false
Add-Ctl $pnlLang @((New-Label (T 'Taal / Language:')), $cmbLang, $btnRestart)
$cmbLang.add_SelectedIndexChanged({
    $script:Opt.Lang = $script:LangCodes[$cmbLang.SelectedIndex]
    Save-Settings
    $btnRestart.Visible = $true
    Set-Status (T 'De nieuwe taal wordt gebruikt na een herstart.')
})
$btnRestart.add_Click({
    Sync-Options
    $script:Opt.Selected = @(Get-CheckedCleanItems | ForEach-Object { $_.Key })
    Save-Settings
    $script:Restarting = $true
    $psExe = Join-Path $env:windir 'System32\WindowsPowerShell\v1.0\powershell.exe'
    Start-Process -FilePath $psExe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$($script:ScriptPath)`""
    $form.Close()
})
Add-Ctl $optPanel @($chkAge, $chkSecure, $chkRP, $chkAuto, $pnlLang, $lblExcl, $lbExcl, $pnlExcl, $pnlMisc, $lblAbout)
Add-Ctl $tabOpt @($optPanel)

function Sync-Options {
    $script:Opt.AgeFilter = $chkAge.Checked
    $script:Opt.Secure = $chkSecure.Checked
    $script:Opt.RestorePointBeforeReg = $chkRP.Checked
    $script:Opt.AutoClose = $chkAuto.Checked
    $script:Opt.Exclusions = @($lbExcl.Items | ForEach-Object { [string]$_ })
}
foreach ($c in @($chkAge, $chkSecure, $chkRP, $chkAuto)) { $c.add_CheckedChanged({ Sync-Options }) }
$btnExAdd.add_Click({ $dlg = New-Object Windows.Forms.FolderBrowserDialog; if ($dlg.ShowDialog() -eq 'OK') { [void]$lbExcl.Items.Add($dlg.SelectedPath); Sync-Options } })
$btnExFile.add_Click({ $dlg = New-Object Windows.Forms.OpenFileDialog; if ($dlg.ShowDialog() -eq 'OK') { [void]$lbExcl.Items.Add($dlg.FileName); Sync-Options } })
$btnExRem.add_Click({ if ($lbExcl.SelectedIndex -ge 0) { $lbExcl.Items.RemoveAt($lbExcl.SelectedIndex); Sync-Options } })
$btnLog.add_Click({ if (-not (Test-Path -LiteralPath $script:LogFile)) { Write-Log (T 'Logboek aangemaakt') }; Start-Process notepad.exe "`"$($script:LogFile)`"" })
$btnBk.add_Click({ Open-InExplorer $script:BackupDir })

# ---------------------------------------------------------------------
#  Overzicht: snelle controle
# ---------------------------------------------------------------------
$btnHealth.add_Click({
    $form.Cursor = [Windows.Forms.Cursors]::WaitCursor
    $lines = New-Object System.Collections.ArrayList
    Set-Status (T 'Rommel meten...')
    $junk = Invoke-CleanRun -Analyze $true -Quiet $true
    [void]$lines.Add(((T "Rommel (geselecteerde onderdelen):   {0}") -f (Format-Size $junk)))
    Set-Status (T "Opstartprogramma's tellen...")
    $st = @(Get-StartupEntries)
    $on = @($st | Where-Object { $_.Enabled -and $_.Kind -ne 'Task' }).Count
    [void]$lines.Add(((T "Opstartprogramma's ingeschakeld:   {0}  (plus {1} geplande taken van derden)") -f $on, @($st | Where-Object { $_.Kind -eq 'Task' -and $_.Enabled }).Count))
    foreach ($d in @([IO.DriveInfo]::GetDrives() | Where-Object { $_.IsReady -and $_.DriveType -eq 'Fixed' })) {
        $tot = [double]$d.TotalSize; if ($tot -le 0) { $tot = 1.0 }
        $pct = [int][Math]::Round(100.0 * [double]$d.AvailableFreeSpace / $tot)
        $warn = ''; if ($pct -lt 10) { $warn = (T '  <- weinig ruimte!') }
        [void]$lines.Add(((T "Station {0}  {1} vrij van {2} ({3}%){4}") -f $d.Name, (Format-Size $d.AvailableFreeSpace), (Format-Size $d.TotalSize), $pct, $warn))
    }
    try {
        $rp = Get-RestorePointList
        if ($rp.Count -gt 0) { [void]$lines.Add(((T "Laatste herstelpunt:   {0}") -f (($rp | Sort-Object Time -Descending | Select-Object -First 1).Time.ToString('dd-MM-yyyy HH:mm')))) }
        else { [void]$lines.Add((T 'Laatste herstelpunt:   geen gevonden')) }
    } catch { }
    Set-Status (T 'Software-updates zoeken (winget)...')
    $u = Get-WingetUpgrades
    if ($null -eq $u) { [void]$lines.Add((T 'Software-updates:   winget niet beschikbaar')) }
    else {
        [void]$lines.Add(((T "Software-updates beschikbaar:   {0}") -f $u.Count))
        $lvUpd.BeginUpdate(); $lvUpd.Items.Clear()
        foreach ($x in $u) { $li = New-LVItem @($x.Name, $x.Id, $x.Version, $x.Available, $x.Source); $li.Tag = $x; $li.Checked = $true; [void]$lvUpd.Items.Add($li) }
        $lvUpd.EndUpdate()
    }
    $lblHealth.Text = ($lines -join "`n")
    $btnHomeClean.Enabled = ($junk -gt 0)
    $form.Cursor = [Windows.Forms.Cursors]::Default
    Set-Status (T 'Snelle controle voltooid')
})
$btnHomeClean.add_Click({
    $tabs.SelectedTab = $tabClean
    [void](Invoke-CleanRun -Analyze $false)
})

# ---------------------------------------------------------------------
#  Samenstellen en starten
# ---------------------------------------------------------------------
Add-Ctl $tabs @($tabHome, $tabClean, $tabReg, $tabTools, $tabOpt)
Add-Ctl $form @($tabs, $statusStrip)
$tabs.BringToFront()

Initialize-CleanTree

$form.add_FormClosing({
    $script:CancelWalk = $true
    if ($script:Restarting) { return }
    Sync-Options
    $script:Opt.Selected = @(Get-CheckedCleanItems | ForEach-Object { $_.Key })
    Save-Settings
})

[void]$form.ShowDialog()
$form.Dispose()
