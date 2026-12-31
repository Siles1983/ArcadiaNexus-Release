-- Spielerhilfe. Inhalte bewusst getrennt von der Such- und Panel-Logik.
local ArcadiaNexus = _G.ArcadiaNexus
local A = _G.ArcadiaNexus
A.Compendium = A.Compendium or {}

local pages = {
    {
        id = "overview",
        de = {
            title = "Arcadia im Überblick",
            summary = "Wo du Spiele, Mehrspieler, Bestenliste, Erfolge, Sammlungen und Profil findest.",
            tags = "start einstieg hub tabs navigation spiele",
            body = "Spiele: Wähle links eine Kategorie und ein Spiel. Auf der Startseite steht das Spiel des Tages als Karte mit seinem Logo; ein Klick auf die Karte oder „Spielen“ startet es. Mit den beiden Knöpfen rechts neben dem Suchfeld wechselst du zwischen Liste und Raster (auch unter Einstellungen > Darstellung > Spieleansicht); ein laufendes Spiel rückt dabei nur an die neue Stelle. In der Ansicht „Raster“ stehen die Spiele als Kacheln mittig im Fenster, mit Suche, Umschalter, Chromie's Gambit und dem Spiel des Tages oben; Gruppen klappst du per Klick auf ihren Kopf auf und zu. Mit dem kleinen Regler neben der Suche stellst du die Kachelgröße ein (drei bis sechs pro Reihe). Unter den Favoriten steht im Raster „Zuletzt gespielt“ mit deinen letzten Spielen, das neueste zuerst. Neue Spiele tragen die Plakette „Neu“, bis du sie zum ersten Mal startest, höchstens 30 Tage lang. Über „« Bibliothek“ oben links kommst du aus einem Spiel zurück zum Raster. Die Spielanleitung und Optionen findest du unter Einstellungen in der jeweiligen Spielkategorie.\n\nWas gibt's Neues: Nach einem Update zeigt ein Fenster beim Öffnen des Hubs die neuen Spiele und Höhepunkte. Mit dem Häkchen bleibt es für diese Version aus; alle Änderungen stehen auf der Kompendium-Seite „Changelog“.\n\nMehrspieler: Hoste oder tritt einer Sitzung im Mehrspieler-Tab bei. Dieser Bereich ist von den Einzelspielen getrennt.\n\nBestenliste: Sieh deine lokalen Bestwerte und Ergebnisse pro Spiel. Jeder Modus (z. B. Schwierigkeit) hat einen eigenen Abschnitt, den du per Klick auf- und zuklappst; rechts im Kopf steht dein Bestwert. „Alle aufklappen“ öffnet alles auf einmal. Die Bestenliste eines einzelnen Spiels lässt sich dort zurücksetzen.\n\nErfolge: Hier findest du freigeschaltete und noch offene Ziele.\n\nSammlungen: Hier stehen die Trophäen aus deinen Spielen in Vitrinen. Mehr dazu auf der Seite „Sammlungen“.\n\nProfil: Dein Fortschritt, deine Spielstatistik, Challenges und Titel stehen in vier Boxen. Über „Verlauf“ oben siehst du, was du zuletzt erhalten hast, unter „Postfach“ liegen Briefe von Figuren aus deinen Spielen.\n\nEinstellungen: Die Arcadia-Einstellungen haben links eine Leiste mit den Seiten Darstellung, Einblendungen, Steuerung, Spiele, Profile und Export & Import. Dieses Kompendium öffnest du dort über das „?“ oben rechts. Spieloptionen erreichst du über die Kategorie links.",
        },
        en = {
            title = "Arcadia at a glance",
            summary = "Find games, multiplayer, scores, achievements, collections, and your profile.",
            tags = "start introduction hub tabs navigation games",
            body = "Games: Choose a category and game on the left. The start page shows the Game of the Day as a card with its logo; click the card or “Play” to start it. The two buttons to the right of the search field switch between list and grid (also under Settings > Display > Games view); a running game only moves to its new place. In the “Grid” view the games appear as tiles in the middle of the window, with a search, the view switch, Chromie's Gambit and the Game of the Day at the top; click a group header to expand or collapse it. The small slider next to the search sets the tile size (three to six per row). Below the favorites, the grid shows “Recently played” with your latest games, newest first. New games carry a “New” badge until you start them for the first time, for 30 days at most. “« Library” at the top left takes you from a game back to the grid. Game instructions and options are in Settings under that game's category.\n\nWhat's new: after an update, a window shows the new games and highlights when you open the hub. Tick the box to keep it closed for this version; every change is on the compendium page “Changelog”.\n\nMultiplayer: Host or join a session in the Multiplayer tab. It is separate from local games.\n\nLeaderboard: View your local records and results for each game. Every mode (e.g. difficulty) has its own section that you expand or collapse with a click; its header shows your best score. “Expand all” opens everything at once. A single game's leaderboard can be reset there.\n\nAchievements: Find completed and open goals.\n\nCollections: The trophies from your games stand here in display cases. The page “Collections” tells you more.\n\nProfile: Your progress, game statistics, challenges, and titles are shown in four boxes. “History” at the top lists what you earned recently, and “Mailbox” holds letters from characters in your games.\n\nSettings: Arcadia settings have a list of pages on the left: Display, Notifications, Controls, Games, Profiles, and Export & Import. Open this compendium there with the “?” at the top right. Game options are reached through the category on the left.",
        },
    },
    {
        id = "profile",
        de = {
            title = "Profil und die vier Boxen",
            summary = "Fortschritt, Partien, Challenges und Titel verstehen.",
            tags = "profil level xp gold streak statistik siege challenges titel anpassen aussehen theme rahmen farben eisenschmiede smaragdtraum dunkelmond jahrmarkt eiskrone verschieben wasserzeichen präsentationsbox vitrine trophäe erfolge bestleistungen guardian",
            body = "Oben: Porträt, Name und aktiver Titel, dazu Level mit XP-Balken, Tavern Gold und die aktuelle Login-Serie. Mit „Übersicht“ und „Verlauf“ wechselst du zwischen den vier Boxen und dem Verlauf.\n\nSpieler-Profil: Zeigt den nächsten Titel mit den noch fehlenden XP und einem Fortschrittsbalken, dazu Gesamt-XP und deine beste Login-Serie.\n\nSpielstatistik: Fasst Partien, Siege, Niederlagen und Unentschieden zusammen. Weitere Zeilen zeigen deine meistgespielten Spiele und Kategorien.\n\nChallenges: Zeigt den Erfolgszähler (ein Klick öffnet die Erfolge), das Spiel des Tages mit +25 % XP, die täglichen und wöchentlichen Aufgaben samt Fortschritt und Belohnungen sowie deine Challenge-Bilanz insgesamt.\n\nPräsentationsbox: Am Anfang die Titelbox. Unter „Anpassen“ und „Inhalt“ stellst du stattdessen eine bis drei enthüllte Trophäen, bis zu vier Erfolge, bis zu vier Bestleistungen oder ein Tier aus Azeroth's Tiny Guardians aus.\n\nTitel: Zeigt verfügbare Titel und lässt dich einen aktiven Titel wählen. Du kannst festlegen, ob er in der Kopfzeile des Hubs steht. Auch ein Klick auf den Titel oben im Profil öffnet die Auswahl; mit „Immer der höchste Titel“ wechselt er von selbst, sobald du den nächsten freischaltest.\n\nAnpassen: Der Knopf oben im Profil. Mit „Verschieben“ tauschen zwei Boxen ihre Plätze, mit „Inhalt“ blendest du ihre Einträge ein oder aus, bei der Spielstatistik wählst du dort auch das Wasserzeichen. „Elemente“ regelt, was oben im Profil steht. Das Theme links daneben bestimmt Rahmen und Farben des ganzen Profils. Alles wird sofort gespeichert, jedes Arcadia-Profil hat sein eigenes Aussehen. „Standard“ setzt es nach einer Rückfrage zurück.",
        },
        en = {
            title = "Profile and its four boxes",
            summary = "Understand progress, matches, challenges, and titles.",
            tags = "profile level xp gold streak statistics wins challenges titles customize look theme frame colors ironforge emerald dream darkmoon faire icecrown move watermark showcase trophy achievements personal bests guardian",
            body = "Top: portrait, name, and active title, plus level with XP bar, Tavern Gold, and your current login streak. “Overview” and “History” switch between the four boxes and the history.\n\nPlayer Profile: Shows the next title with the XP still needed and a progress bar, plus total XP and your best login streak.\n\nGame Statistics: Summarizes matches, wins, losses, and draws. Other rows show your most played games and categories.\n\nChallenges: Shows the achievement counter (click it to open the achievements), the Game of the Day with +25% XP, daily and weekly tasks with progress and rewards, and your lifetime challenge record.\n\nShowcase: The title box at first. Under “Customize” and “Content” you can display one to three revealed trophies, up to four achievements, up to four personal bests, or a pet from Azeroth's Tiny Guardians instead.\n\nTitles: Shows available titles and lets you choose an active one. You decide whether it appears in the hub's top bar. Clicking the title at the top of your profile opens the choice, too; “Always the highest title” switches by itself as soon as you unlock the next one.\n\nCustomize: the button at the top of the profile. “Move” lets two boxes swap places, “Content” shows or hides their entries; for the game statistics you also choose the watermark there. “Elements” controls what the top of your profile shows. The theme next to it sets the frames and colors of the whole profile. Everything is saved at once, and every Arcadia profile has a look of its own. “Defaults” resets it after a confirmation.",
        },
    },
    {
        id = "multiplayer",
        de = {
            title = "Mehrspieler und Verbindung",
            summary = "Sitzung starten, beitreten und Versionsprobleme lösen.",
            tags = "multiplayer mp match lobby host join party raid whisper pin invite version protokoll verbindung",
            body = "Öffne den Mehrspieler-Tab und wähle links einen unterstützten Titel. Der Host legt eine Sitzung an; Gäste wählen die Sitzung und klicken auf Teilnehmen. Die Lobby und das Spielfeld bleiben in diesem Tab. Alle Teilnehmer müssen bereit sein, bevor der Host startet.\n\nOffene Sitzungen werden in Party oder Raid entdeckt. Ohne gemeinsame Gruppe kann ein Beitritt per Whisper möglich sein. Je nach Host-Einstellung ist die Sitzung offen, mit PIN geschützt oder nur für freigegebene Spieler zugänglich. Bei Freigabe klickt der Gast selbst auf Teilnehmen.\n\nWenn der Beitritt wegen einer Version scheitert: Arcadia prüft das Match-Protokoll und gegebenenfalls das Spielprotokoll. Verschiedene Addon-Versionsnummern allein sind nicht die Entscheidung. Bei nicht passenden Protokollen startet die Partie nicht. Vergleicht die angezeigten Versionen und aktualisiert die betroffenen Addons.\n\nWenn keine Antwort kommt, prüfe die Gruppen- oder Whisper-Verbindung und versuche den Beitritt erneut. Ein /reload während einer Partie kann die Verbindung unterbrechen. Wenn der Mehrspieler-Bereich nicht verfügbar ist, fehlt möglicherweise das optionale Match-Modul; Einzelspiele bleiben nutzbar.",
        },
        en = {
            title = "Multiplayer and connections",
            summary = "Host, join, and resolve version problems.",
            tags = "multiplayer mp match lobby host join party raid whisper pin invite version protocol connection",
            body = "Open the Multiplayer tab and choose a supported game on the left. The host creates a session; guests select it and click Join. The lobby and board remain in this tab. Everyone must be ready before the host starts.\n\nOpen sessions are discovered in a party or raid. Without a shared group, joining by whisper may be possible. Depending on the host's policy, the session is open, PIN protected, or restricted to approved players. Approved guests still click Join themselves.\n\nIf a version prevents joining: Arcadia checks the match protocol and, where applicable, the game protocol. Different addon version labels alone do not decide compatibility. A match cannot start when protocols differ. Compare the displayed versions and update the affected addons.\n\nIf there is no response, check the group or whisper connection and try again. A /reload during a match can interrupt the connection. If multiplayer is unavailable, the optional Match module may be missing; local games remain usable.",
        },
    },
    {
        id = "settings",
        de = {
            title = "Arcadia-Einstellungen",
            summary = "Seiten, Skalierung, Spielelisten und Spieloptionen.",
            tags = "einstellungen settings allgemein darstellung einblendungen steuerung spiele skalierung fenster toast reiter seiten standard spielelisten kategorie filter ausblenden tooltip",
            body = "Im Tab Einstellungen öffnen sich zuerst die Arcadia-Einstellungen. Die Seiten stehen links, in Gruppen geordnet; jede Option erklärt sich in einem Tooltip, wenn du mit der Maus über ihre Zeile fährst. „Standard“ oben rechts setzt nur die offene Seite zurück, nach einer Rückfrage.\n\nDarstellung: Skalierung, Fensterposition sperren, Spieleansicht (Liste oder Raster, auch direkt neben dem Suchfeld der Spiele umschaltbar), Scroll-Geschwindigkeit des Mausrads und den Hub beim Spielen ausblenden (eigene Seite im Kompendium).\n\nEinblendungen: Erfolgsmeldung und Spiel des Tages anzeigen oder verschieben, Klänge des Hubs ein- oder ausschalten, das Arcadia-Postfach oder einzelne Absender abschalten.\n\nSteuerung: Gamepad und Tastenbelegung (eigene Seite im Kompendium).\n\nSpiele: Verwaltet die sichtbaren Titel in der Sidebar. Über den Kategoriefilter siehst du nur die Spiele einer Kategorie. Deine Auswahl lässt sich als Spieleliste unter einem Namen speichern, später wieder laden oder löschen. Laden ändert nur die Auswahl; erst „Übernehmen & neu laden“ setzt sie um.\n\nProfile sowie Export & Import haben eigene Seiten im Kompendium. Den Verlauf findest du im Profil.\n\nDie Optionen und Anleitungen einzelner Spiele findest du über die Spielkategorie in der linken Settings-Sidebar. Die Einführung kannst du hier im Kompendium erneut starten.",
        },
        en = {
            title = "Arcadia settings",
            summary = "Pages, scaling, game lists, and game options.",
            tags = "settings general display notifications controls games scale window toast tabs pages defaults game lists category filter hide tooltip",
            body = "The Settings tab first opens Arcadia settings. The pages are listed on the left in groups; every option explains itself in a tooltip when you hover over its row. “Defaults” at the top right resets only the open page, after a confirmation.\n\nDisplay: scaling, window position lock, games view (list or grid, also switchable right next to the games search field), mouse wheel scroll speed and hiding the hub while you play (its own compendium page).\n\nNotifications: show or move the achievement toast and the Game of the Day, turn the sounds of the hub on or off, switch off the Arcadia Mailbox or single senders.\n\nControls: gamepad and button bindings (its own compendium page).\n\nGames: manages titles visible in the sidebar. The category filter shows only the games of one category. Your selection can be saved as a named game list and loaded or deleted later. Loading only changes the selection; “Apply & reload” puts it into effect.\n\nProfiles and Export & Import have their own compendium pages. The history is in your profile.\n\nOptions and instructions for individual games are reached through the game category in the left Settings sidebar. You can restart the introduction from this compendium.",
        },
    },
    {
        id = "achievements",
        de = {
            title = "Erfolge und Challenges",
            summary = "Langfristige Ziele und tägliche Aufgaben unterscheiden.",
            tags = "erfolge achievements challenges täglich wöchentlich belohnung xp gold",
            body = "Erfolge sind dauerhafte Ziele und werden im Erfolge-Tab gesammelt. Dort siehst du, welche Ziele bereits freigeschaltet sind.\n\nKlicke auf einen Erfolg, um seine Stufen als Wappen nebeneinander zu sehen: Bronze, Silber und Gold, nicht erreichte grau. Fahre über ein Wappen für Datum oder Fortschritt. Fährst du über ein Spiel oder eine Kategorie links, zeigt ein Balken, wie viele Erfolge du dort schon hast.\n\nChallenges sind tägliche oder wöchentliche Aufgaben. Ihr aktueller Fortschritt und die Belohnungen stehen im Profil. Die Aufgaben können nach Ablauf wechseln.\n\nDas Spiel des Tages wird gesondert hervorgehoben. Jede Partie, die XP gibt, bringt dort 25 % mehr, mindestens 1 XP.",
        },
        en = {
            title = "Achievements and challenges",
            summary = "Understand long-term goals and daily tasks.",
            tags = "achievements challenges daily weekly reward xp gold",
            body = "Achievements are lasting goals collected in the Achievements tab. You can see which goals are already unlocked.\n\nClick an achievement to see its tiers as crests side by side: bronze, silver and gold, unearned ones in grey. Hover a crest for its date or progress. Hovering a game or category on the left shows a bar with how many of its achievements you have.\n\nChallenges are daily or weekly tasks. Their current progress and rewards appear in your profile. Tasks can change when their period ends.\n\nThe Game of the Day is highlighted separately. Every match that grants XP gives 25% more there, at least 1 XP.",
        },
    },
    {
        id = "gameview",
        de = {
            title = "Hub beim Spielen ausblenden",
            summary = "Beim Spielen nur das Spiel sehen, per F-Taste umschalten.",
            tags = "spielansicht darstellung fokus ausblenden durchsichtig alpha hub f9 taste umschalten automatisch dauer überblenden controlsleiste leiste knöpfe gedimmt",
            body = "In den Einstellungen unter Darstellung, Abschnitt „Beim Spielen“, stellst du ein, ob der Hub beim Spielen ausgeblendet wird. Dann bleibt nur das Spielfenster sichtbar.\n\nAutomatisch: Der Hub blendet sich beim Spielstart selbst aus und am Spielende wieder ein.\n\nUmschalttaste: Mit einer F-Taste deiner Wahl (F1 bis F12, Standard F9) blendest du den Hub jederzeit aus und ein. Die Taste wirkt nur, solange ein Spiel offen ist, und hat dann Vorrang vor ihrer normalen WoW-Belegung. Danach gilt deine Belegung wieder.\n\nStärke: 0 % macht den Hub unsichtbar, höhere Werte lassen ihn durchscheinen. Solange er ausgeblendet ist, lassen sich seine Knöpfe nicht anklicken.\n\nDauer des Ausblendens: 0 bis 1,2 Sekunden (0 = sofort). Das Einblenden dauert höchstens 0,3 Sekunden.\n\nControlsleiste: Die Leiste mit den Spielknöpfen bleibt sichtbar, bekommt einen eigenen Rahmen und wird gedimmt (30 bis 100 %, nie blasser als der Hub). Fährst du mit der Maus darüber, öffnest du einen ihrer Dropdowns oder nutzt du den Gamepad-Fokus, ist sie voll sichtbar. Ihre Knöpfe bleiben immer klickbar.",
        },
        en = {
            title = "Hide the hub while playing",
            summary = "See only the game while you play, toggled with an F key.",
            tags = "game view display focus hide transparent alpha hub f9 key toggle automatic duration fade control bar buttons dimmed",
            body = "In the settings under Display, section “While playing”, you choose whether the hub is hidden while you play, leaving only the game window visible.\n\nAutomatic: the hub fades out when a game starts and returns when it ends.\n\nToggle key: an F key of your choice (F1 to F12, default F9) hides and shows the hub at any time. It only works while a game is open and then takes priority over its normal WoW binding. Afterwards your binding applies again.\n\nStrength: 0 % makes the hub invisible, higher values let it show through. While it is hidden, its buttons cannot be clicked.\n\nFade-out duration: 0 to 1.2 seconds (0 = instant). Fading back in takes at most 0.3 seconds.\n\nControl bar: the bar with the game buttons stays visible, gets its own frame and is dimmed (30 to 100 %, never fainter than the hub). Hover it, open one of its dropdowns or use the gamepad focus and it shows fully. Its buttons always stay clickable.",
        },
    },
    {
        id = "history",
        de = {
            title = "Verlauf",
            summary = "Zuletzt erhaltene Erfolge, Tavern Gold und Challenges.",
            tags = "verlauf history erfolge gold tavern challenges daily weekly löschen filter",
            body = "Im Profil öffnest du oben mit „Verlauf“ die Liste dessen, was du zuletzt erhalten hast: Erfolge, Tavern Gold und erledigte Daily- und Weekly-Challenges, die neuesten zuerst.\n\nMit dem Filter zeigst du nur eine Art an. Je Seite stehen 20 Einträge; mit den Pfeilen blätterst du. Gespeichert werden höchstens 300 Einträge, ältere fallen heraus.\n\nVerlauf löschen leert die Liste nach einer Rückfrage. Unter Automatisch löschen kannst du festlegen, dass Einträge nach 7, 30 oder 90 Tagen beim Login entfernt werden. Dein Fortschritt selbst ändert sich dadurch nicht.",
        },
        en = {
            title = "History",
            summary = "Recently earned achievements, Tavern Gold, and challenges.",
            tags = "history achievements gold tavern challenges daily weekly clear filter",
            body = "In your profile, “History” at the top lists what you earned recently: achievements, Tavern Gold, and completed daily and weekly challenges, newest first.\n\nThe filter shows only one kind. Each page holds 20 entries; the arrows turn the pages. Up to 300 entries are kept, older ones drop out.\n\nClear history empties the list after a confirmation. Automatic clearing can remove entries older than 7, 30, or 90 days at login. Your progress itself is not affected.",
        },
    },
    {
        id = "profiles",
        de = {
            title = "Profile",
            summary = "Mehrere Fortschritte anlegen, kopieren und wechseln.",
            tags = "profile profil charakter wechseln kopieren umbenennen löschen neu reload",
            body = "Ein Profil enthält deinen Fortschritt: Level, XP, Titel, Erfolge, Bestenlisten, Challenges, Tavern Gold, Spielstände, Favoriten, ausgeblendete Spiele und den Verlauf. Einstellungen und Fensterpositionen gelten für alle Profile.\n\nAuf der Seite Profile kannst du bis zu 10 Profile anlegen (Neu = leer), kopieren, umbenennen und löschen. Wechseln ordnet das gewählte Profil deinem Charakter zu und lädt die Oberfläche neu.\n\nGelöscht werden kann ein Profil nur, wenn es nicht aktiv ist, keinem Charakter zugeordnet ist und nicht das letzte ist.\n\nEin Charakter, den Arcadia noch nie gesehen hat, beginnt mit einem neuen, leeren Profil; ein Hinweis im Chat erklärt, wie du stattdessen ein vorhandenes Profil nutzt. Sind schon 10 Profile vorhanden, nutzt er das Standardprofil.",
        },
        en = {
            title = "Profiles",
            summary = "Create, copy, and switch between separate progress.",
            tags = "profiles profile character switch copy rename delete new reload",
            body = "A profile holds your progress: level, XP, title, achievements, leaderboards, challenges, Tavern Gold, saved games, favourites, hidden games, and history. Settings and window positions apply to all profiles.\n\nOn the Profiles page you can create up to 10 profiles (New = empty), copy, rename, and delete them. Switch assigns the chosen profile to your character and reloads the interface.\n\nA profile can only be deleted when it is not active, not assigned to a character, and not the last one.\n\nA character Arcadia has never seen starts with a new, empty profile; a chat note explains how to use an existing profile instead. If 10 profiles already exist, it uses the default profile.",
        },
    },
    {
        id = "data",
        de = {
            title = "Speichern, Export, Zurücksetzen",
            summary = "Wann WoW speichert; Fortschritt als Text sichern und einlesen.",
            tags = "daten speichern speicherstand spielstand reload logout ausloggen disconnect absturz export import sichern backup text profil zurücksetzen reset bestenliste",
            body = "Wann wird gespeichert? World of Warcraft schreibt Spielstände, Fortschritt und Einstellungen erst auf die Festplatte, wenn du dich ausloggst, das Spiel normal beendest oder /reload eingibst. Stürzt das Spiel ab oder wird es hart beendet, geht alles seit dem letzten Speichern verloren. Auch nach einem Verbindungsabbruch kann das passieren. Tipp: Gib nach einer langen Partie einmal /reload ein.\n\nExportieren: Auf der Seite Export & Import erzeugt „Export erstellen“ einen Text mit dem Fortschritt des aktiven Profils: Level, Erfolge, Bestenlisten, Login-Serie, Challenge-Summen, Verlauf und Tavern Gold. Kopiere ihn mit Strg+C und bewahre ihn z. B. in einer Textdatei auf. Spielstände, Einstellungen und Mehrspieler-Buchungen gehören nicht dazu.\n\nImportieren: Füge einen Exporttext mit Strg+V ein und gib optional einen Namen an. Arcadia prüft den Text vollständig und legt erst dann ein neues Profil an; bestehende Profile bleiben unverändert. Bei einem Fehler wird nichts geändert. Zum neuen Profil wechselst du auf der Seite Profile.\n\nZurücksetzen: Für einen Neubeginn legst du ein leeres Profil an und wechselst; das alte bleibt erhalten. Die Bestenliste eines einzelnen Spiels setzt du in der Bestenliste dieses Spiels zurück, den Verlauf im Profil unter „Verlauf“.",
        },
        en = {
            title = "Saving, export, reset",
            summary = "When WoW saves; keep your progress as text and load it again.",
            tags = "data saving saved reload logout disconnect crash export import save backup text profile reset leaderboard",
            body = "When is my progress saved? World of Warcraft writes saved games, progress, and settings to disk only when you log out, exit the game normally, or type /reload. If the game crashes or is forced to close, everything since the last save is lost. The same can happen after a disconnect. Tip: type /reload once after a long session.\n\nExport: on the Export & Import page, “Create export” produces a text with the progress of the active profile: level, achievements, leaderboards, login streak, challenge totals, history, and Tavern Gold. Copy it with Ctrl+C and keep it, for example in a text file. Saved games, settings, and multiplayer bookings are not included.\n\nImport: paste an export text with Ctrl+V and optionally enter a name. Arcadia checks the whole text and only then creates a new profile; existing profiles stay unchanged. On any error nothing is changed. Switch to the new profile on the Profiles page.\n\nReset: for a fresh start, create an empty profile and switch to it; the old one is kept. A single game's leaderboard is reset in that game's leaderboard, the history in your profile under “History”.",
        },
    },
    {
        id = "gamepad",
        de = {
            title = "Gamepad",
            summary = "Mit PlayStation- oder Xbox-Controller spielen und Tasten belegen.",
            tags = "gamepad controller playstation xbox tasten belegung fokus rahmen steuerkreuz stick tastatur",
            body = "Arcadia unterstützt Controller direkt, ohne Zusatz-Addon. Voraussetzung: Das Gamepad ist in den WoW-Einstellungen unter Steuerung eingeschaltet, und in Arcadia ist auf der Seite Steuerung „Gamepad in Spielen nutzen“ aktiv. Die Controller-Art (Automatisch, PlayStation oder Xbox) bestimmt Bild und Symbole.\n\nAktionsspiele wie Snake, BlockDrop oder Arcane Barrage haben eigene Tasten. Auf der Seite Steuerung wählst du das Spiel und belegst die Aktionen in der Liste oder per Klick auf eine Taste im Controller-Bild; „Standard für dieses Spiel“ setzt seine Belegung zurück. Belegte Tasten haben im laufenden Spiel Vorrang vor deiner WoW-Belegung. Im Kampf lässt sich nicht neu belegen.\n\nAlle anderen Spiele sowie Menüs und Dialoge bedienst du mit einem Fokusrahmen: Der erste Druck zeigt ihn, Steuerkreuz oder Stick bewegen ihn, Kreuz/A klickt, Viereck/X klickt rechts, Kreis/B geht zurück (z. B. Auswahl aufheben).\n\nDropdowns: Kreuz startet die Auswahl (blauer Rahmen), Richtungen schalten den Wert, Kreuz oder Kreis beenden sie. Eingabefelder öffnen mit Kreuz eine Bildschirmtastatur: Viereck löscht, OK sendet ab, Kreis bricht ab.\n\nIm Raster (Spieleansicht „Raster“), im Tab „Sammlungen“ und im Fenster „Was gibt's Neues?“ geht der Fokusrahmen auch ohne Spiel: Kacheln, Gruppenköpfe, Suche, Umschalter Liste/Raster, Chromie's Gambit und Spiel des Tages; das Raster scrollt mit. Kreuz startet ein Spiel, Viereck auf einer Kachel schaltet den Favoriten, Kreis leert die Suche. In einem Spiel erreichst du „« Bibliothek“ oben links. In der Listenansicht bleibt das Gamepad ohne Spiel aus.",
        },
        en = {
            title = "Gamepad",
            summary = "Play with a PlayStation or Xbox controller and assign buttons.",
            tags = "gamepad controller playstation xbox buttons bindings focus frame dpad stick keyboard",
            body = "Arcadia supports controllers directly, without an extra addon. Requirement: the gamepad is enabled in the WoW settings under Controls, and \"Use the gamepad in games\" is active on the Controls page in Arcadia. The controller type (automatic, PlayStation, or Xbox) sets the picture and symbols.\n\nAction games such as Snake, BlockDrop, or Arcane Barrage have their own buttons. On the Controls page you choose the game and assign actions in the list or by clicking a button on the controller picture; “Defaults for this game” resets its bindings. Assigned buttons take priority over your WoW bindings while the game runs. Buttons cannot be reassigned in combat.\n\nAll other games, menus, and dialogs are played with a focus frame: the first press shows it, the D-pad or stick moves it, Cross/A clicks, Square/X right-clicks, Circle/B goes back (for example, clears a selection).\n\nDropdowns: Cross starts the selection (blue frame), directions change the value, Cross or Circle ends it. Text fields open an on-screen keyboard with Cross: Square deletes, OK submits, Circle cancels.\n\nIn the grid (games view “Grid”), in the “Collections” tab, and in the “What's new?” window the focus frame also works without a game: tiles, group headers, search, the list/grid switch, Chromie's Gambit, and the Game of the Day; the grid scrolls along. Cross starts a game, Square on a tile toggles the favorite, Circle clears the search. Inside a game, “« Library” is at the top left. In the list view the gamepad stays off without a game.",
        },
    },
    {
        id = "collections",
        de = {
            title = "Sammlungen",
            summary = "Trophäen verdienen, enthüllen und in Vitrinen ausstellen.",
            tags = "sammlungen sammlung trophäen trophäe vitrine fragezeichen enthüllen seltenheit legendär episch selten gamepad",
            body = "Viele Spiele bringen eigene Trophäen mit, dazu kommen die von „Arcadia“ für alles, was spielübergreifend zählt. Jede steht in ihrer Vitrine, geordnet nach Spiel. Ein Klick auf den roten Balken klappt eine Gruppe zu oder auf.\n\nDunkles Fragezeichen: Die Trophäe fehlt noch. Fahre mit der Maus darüber, dann bekommst du einen Hinweis. Was genau zu tun war, verrät erst die enthüllte Trophäe.\n\nLeuchtendes Fragezeichen: Du hast sie verdient. Ein Klick enthüllt sie; ein zweiter Klick auf die Vitrine oder ein Klick ins Freie überspringt die Animation. „Alle enthüllen“ oben rechts öffnet alle bereiten auf einmal. Wie viele warten, zeigt die Zahl am Reiter. Was du schon vor den Sammlungen erreicht hast, zählt mit.\n\nEnthüllte Trophäe: Der Tooltip zeigt Namen, Seltenheit, Bedingung und das Datum. Manche schweben oder flackern, andere jubeln, wenn du sie anklickst. Der Beschlag der Vitrine zeigt die Seltenheit: blankes Holz ist gewöhnlich, Messing selten, Silber mit Edelstein episch, Krone und Vorhang legendär.\n\nOben kannst du nach Alle, Bereit, Enthüllt oder Fehlend filtern, nach Spielen und enthüllten Trophäen suchen und mit dem Regler die Größe der Vitrinen ändern. Trophäen gehören zum Profil.\n\nGamepad: Der Fokusrahmen geht auch hier, das Tab scrollt mit. Kreuz/A enthüllt, zeigt die Jubelpose oder klappt eine Gruppe, Kreis/B überspringt das Enthüllen oder leert die Suche. Nur die Größe stellst du mit der Maus ein.",
        },
        en = {
            title = "Collections",
            summary = "Earn trophies, reveal them, and put them on display.",
            tags = "collections collection trophies trophy display case question mark reveal rarity legendary epic rare gamepad",
            body = "Many games bring trophies of their own, joined by those of “Arcadia” for everything that counts across games. Each one stands in its display case, sorted by game. Click the red bar to collapse or expand a group.\n\nDark question mark: the trophy is still missing. Hover over it for a hint. What exactly had to be done is only told by the revealed trophy.\n\nGlowing question mark: you have earned it. A click reveals it; a second click on the display case or a click on an empty spot skips the animation. “Reveal all” at the top right opens all waiting ones at once. The number on the tab shows how many are waiting. What you achieved before Collections existed counts as well.\n\nRevealed trophy: the tooltip shows its name, rarity, condition, and date. Some float or flicker, others cheer when you click them. The fittings of the display case show the rarity: bare wood is common, brass is rare, silver with a gem is epic, crown and curtain are legendary.\n\nAt the top you can filter by All, Ready, Revealed, or Missing, search for games and revealed trophies, and change the size of the display cases with the slider. Trophies belong to the profile.\n\nGamepad: the focus frame works here too, and the tab scrolls along. Cross/A reveals, shows the cheering pose, or toggles a group, Circle/B skips the reveal or clears the search. Only the size is set with the mouse.",
        },
    },
    {
        id = "mail",
        visible = function() return A.UI.MailVisible() end,   -- mit dem Postfach selbst (UI/Panels/Stats_Mail.lua)
        de = {
            title = "Arcadia-Postfach",
            summary = "Briefe von den Figuren aus deinen Spielen: lesen, stempeln, anheften, löschen.",
            tags = "postfach post brief briefe nachricht absender stempel antwort anheften löschen papierkorb stumm stummschalten flitz gallywix grumm finley händler schaf profil",
            body = "Manche Figuren aus deinen Spielen schreiben dir ab und zu einen Brief. Du findest sie im Profil unter „Postfach“. Die Zahl am Reiter „Profil“ zeigt, wie viele du noch nicht gelesen hast. Mehr meldet sich nicht: kein Fenster, kein Klang, keine Zeile im Chat.\n\nDie Briefe sind nur zum Vergnügen. Sie bringen weder XP noch Tavern Gold, und wer sie nicht liest, verpasst keinen Vorteil. Es kommt höchstens ein Brief am Tag. Figuren, deren Spiele du nie gespielt hast, schreiben dir nicht. Nur Flitz, der Postbote, stellt sich jedem vor.\n\nAntworten: Unter manchen Briefen liegen zwei Stempel. Ein Klick drückt einen davon auf den Brief, der Abdruck bleibt. Deine Antwort kann den nächsten Brief dieser Figur verändern, sonst nichts.\n\nAufheben: Das Postfach fasst 30 Briefe, danach fallen alte heraus. Mit „Anheften“ oder dem Stern in der Liste behältst du bis zu 10 für immer. Briefe gehören zum Profil und sind im Export nicht enthalten.\n\nLöschen: Der Papierkorb in der Liste löscht einen Brief, wenn du die Nachfrage bestätigst. Ein Rechtsklick auf den Brief zeigt Anheften und Löschen als Menü.\n\nAbschalten: In den Einstellungen unter „Einblendungen“ schaltest du das ganze Postfach oder einzelne Absender ab. „Absender stummschalten“ im Brief macht dasselbe für diese eine Figur. Vorhandene Briefe bleiben.\n\nGamepad: Der Fokusrahmen führt durch Liste, Stempel und Knöpfe. Viereck/X auf einem Brief öffnet das Menü zum Anheften und Löschen.",
        },
        en = {
            title = "Arcadia Mailbox",
            summary = "Letters from the characters in your games: read, stamp, pin, and delete them.",
            tags = "mailbox mail letter letters message sender stamp reply pin delete trash mute flitz gallywix grumm finley dealer sheep profile",
            body = "Some characters from your games write you a letter now and then. You find them in your profile under “Mailbox”. The number on the “Profile” tab shows how many you have not read yet. Nothing else will bother you: no window, no sound, no line in the chat.\n\nThe letters are just for fun. They give neither XP nor Tavern Gold, and if you do not read them, you miss no advantage. At most one letter arrives per day. Characters whose games you have never played do not write to you. Only Flitz, the mail carrier, introduces himself to everyone.\n\nReplying: some letters come with two stamps. A click presses one of them onto the letter, and the imprint stays. Your reply may change the next letter from this character, nothing else.\n\nKeeping letters: the mailbox holds 30 letters, after that old ones drop out. “Pin” or the star in the list keeps up to 10 of them for good. Letters belong to the profile and are not part of the export.\n\nDeleting: the trash can in the list deletes a letter once you confirm. Right-click a letter to get pinning and deleting as a menu.\n\nSwitching it off: in the settings under “Notifications” you turn off the whole mailbox or single senders. “Mute sender” in a letter does the same for that one character. Letters you already have stay.\n\nGamepad: the focus frame takes you through the list, stamps, and buttons. Square/X on a letter opens the menu for pinning and deleting.",
        },
    },
    {
        -- PLAN_SPIELEBIBLIOTHEK Schritt 2: Sonderseite, Inhalt aus UI/Settings/ChangelogData.lua (CompendiumChangelog.lua).
        id = "changelog",
        kind = "changelog",
        de = {
            title = "Changelog",
            summary = "Alle Änderungen je Version, die neueste zuerst.",
            tags = "changelog änderungen neuerungen version versionen patch notes update neu",
            body = "Klicke auf eine Version, um ihre Änderungen auf- oder zuzuklappen. „Was gibt's Neues?“ zeigt das Fenster der aktuellen Version erneut, mit den Höhepunkten der Updates davor.",
        },
        en = {
            title = "Changelog",
            summary = "Every change by version, newest first.",
            tags = "changelog changes version versions patch notes update new",
            body = "Click a version to expand or collapse its changes. “What's new?” shows the window of the current version again, with the highlights of the updates before it.",
        },
    },
}

A.Compendium.MAX_PAGES = #pages   -- auch gerade unsichtbare: so viele Zeilen braucht die Liste höchstens

function A.Compendium.GetPages()
    local locale = GetLocale and GetLocale() or "deDE"
    local lang = locale == "deDE" and "de" or "en"
    local result = {}
    for _, page in ipairs(pages) do
        if not page.visible or page.visible() then
            local content = page[lang]
            result[#result + 1] = {
                id = page.id,
                kind = page.kind,
                title = content.title,
                summary = content.summary,
                tags = content.tags,
                body = content.body,
            }
        end
    end
    return result
end

function A.Compendium.Search(query)
    local matches = {}
    query = (query or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    for _, page in ipairs(A.Compendium.GetPages()) do
        local haystack = (page.title .. " " .. page.summary .. " " .. page.tags .. " " .. page.body):lower()
        local found = true
        for term in query:gmatch("%S+") do
            if not haystack:find(term, 1, true) then found = false; break end
        end
        if found then matches[#matches + 1] = page end
    end
    return matches
end
