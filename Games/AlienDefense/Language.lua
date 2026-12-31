-- ============================================================
--  AlienDefense – Language.lua
--  Lokalisierung: deDE + enUS
--  catID: "ALIENDEFENSE"
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.RegisterLocale("ALIENDEFENSE", "deDE", {

    -- Anzeige
    hud_wave               = "Welle %d/%d",
    hud_endless            = "Welle %d (Endlos)",
    hud_left               = "Noch %d Aliens",
    hud_scrap              = "Schrott",
    hud_scrap_tip          = "Bezahlt Reparaturen und Ausbauten in der Werkstatt. Jede überstandene Welle bringt einen festen Betrag.",
    hud_weapon             = "Waffe",
    hud_weapon_tip         = "Blinkende Aliens tragen eine Kiste. Fang sie auf: Doppelschuss oder Laser für 15 Sekunden.",
    hud_ready              = "bereit",
    hud_no_power           = "kein Strom",

    -- Knöpfe
    btn_start              = "Spiel starten",
    btn_new_game           = "Neues Spiel",
    btn_exit               = "Beenden",
    btn_pause              = "Pause",
    btn_resume_game        = "Fortsetzen",
    btn_next_wave          = "Nächste Welle",
    btn_continue           = "Weiter",
    btn_endless            = "Endlos weiterspielen",
    popup_play_again       = "Nochmal",

    -- Schwierigkeiten
    diff_easy              = "Einfach",
    diff_normal            = "Normal",
    diff_hard              = "Schwer",

    -- Zustände
    state_paused           = "Pause",
    state_gameover         = "Die Basis ist zerstört!",
    state_victory          = "Alle 30 Wellen überstanden!",
    state_endless_end      = "Endloslauf beendet – Sieg bleibt erhalten",
    popup_wave             = "Welle: %d",
    popup_kills            = "Besiegte Aliens: %d",

    -- Speicherplätze
    menu_title             = "Alien Defense",
    slot_info              = "Welle %d · %s",
    slot_paused            = "läuft",
    slot_broken            = "Nicht wertbar",
    slot_broken_note       = "Dieser Spielstand ist beschädigt und lässt sich weder fortsetzen noch werten.",
    confirm_overwrite      = "Spielstand überschreiben?",
    confirm_overwrite_body = "Slot %d enthält einen Spielstand.",
    confirm_delete         = "Spielstand wirklich löschen?",
    confirm_delete_body    = "Slot %d wird geleert.",
    note_old_title         = "Alien Defense hat neue Regeln. Deine laufenden Spiele wurden gewertet:",
    note_old_win           = "Slot %d: Sieg, %d Wellen, %s Punkte",
    note_old_loss          = "Slot %d: beendet, %d Wellen, %s Punkte",

    -- Waffen
    weapon_SINGLE          = "Einzelschuss",
    weapon_DOUBLE          = "Doppelschuss",
    weapon_LASER           = "Laser",

    -- Gegner und Bosse
    foe_S                  = "Späher",
    foe_D                  = "Sturzflieger",
    foe_B                  = "Bomber",
    foe_P                  = "Panzer",
    foe_H                  = "Heiler",
    boss_HOOK              = "Der Abschlepper",
    boss_SHEEP             = "Das Mutterschaf",
    boss_CLAIM             = "Der Oberreklamator",

    -- Gebäude
    b_RADAR                = "Radar",
    b_RADAR_tip            = "Kündigt Sturzflüge früher an.",
    b_POWER                = "Kraftwerk",
    b_POWER_tip            = "Versorgt die Schildkuppel. Ohne Kraftwerk lässt sie sich nicht zünden.",
    b_RAMP                 = "Rampe",
    b_RAMP_tip             = "Füllt vor jeder Welle die Raketen auf.",
    b_TRADE                = "Handel",
    b_TRADE_tip            = "Bringt 20 % mehr Schrott je Welle.",

    -- Werkstatt
    shop_title             = "Welle %d überstanden – Werkstatt",
    shop_gain              = "+%d Schrott · +%s Punkte",
    shop_repaired          = "%s: +1 Trefferpunkt",
    shop_next              = "Als Nächstes\nWelle %d",
    shop_hint              = "Jedes Gebäude hat Platz für einen Anbau. Fällt es, ist der Anbau weg.",
    shop_hp                = "%d/%d TP",
    shop_ruin              = "Ruine",
    shop_owned             = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12|t",
    shop_REPAIR            = "Reparieren",
    shop_REPAIR_tip        = "Gibt dem Gebäude einen Trefferpunkt zurück.",
    shop_REBUILD           = "Aufbauen",
    shop_REBUILD_tip       = "Baut das Gebäude mit halben Trefferpunkten wieder auf.",
    shop_GUN               = "Geschütz",
    shop_GUN_tip           = "Schießt alle 1,2 Sekunden selbst auf den nächsten Gegner.",
    shop_ROOF              = "Schilddach",
    shop_ROOF_tip          = "Schluckt in jeder Welle die ersten zwei Schaden am Gebäude.",
    shop_RATE              = "Schnelllader",
    shop_RATE_tip          = "Die Kanone schießt je Stufe 8 % schneller.",
    shop_ROCKET            = "Raketen",
    shop_ROCKET_tip        = "Taste W: Rakete mit Flächenschaden. Drei je Welle, mit Stufe 2 fünf. Braucht die Rampe zum Nachfüllen.",
    shop_DOME              = "Schildkuppel",
    shop_DOME_tip          = "Taste S: schützt die Kanone 2,5 Sekunden und fängt Geschosse ab. Lädt 20 Sekunden, braucht das Kraftwerk.",

    -- Einstellungen
    sound_enabled          = "Sound aktiviert",
    sound_shoot            = "Schuss",
    sound_alienshoot       = "Alien-Schuss",
    sound_aliendeath       = "Alien besiegt",
    sound_playerhit        = "Kanone oder Gebäude getroffen",
    sound_weapondrop       = "Kiste und Werkstatt",
    sound_win              = "Sieg",
    sound_lose             = "Niederlage",
    lbl_screen_flash       = "Screen-Flash",
    box_sounds             = "Sound",
    box_visuals            = "Visuelles",
    box_guide              = "Anleitung",

    -- Spielanleitung
    guide_1                = "A / D oder Pfeiltasten: Kanone bewegen",
    guide_2                = "Leertaste (halten): Feuer",
    guide_3                = "W: Rakete, S: Schildkuppel (beide aus der Werkstatt)",
    guide_4                = "P: Pause / Fortsetzen",
    guide_5                = "Verteidige die vier Gebäude. Verloren ist das Spiel erst, wenn alle vier zerstört sind.",
    guide_6                = "Jedes Gebäude hilft dir: Radar warnt früher, das Kraftwerk versorgt die Kuppel, die Rampe füllt Raketen, der Handel bringt mehr Schrott.",
    guide_7                = "Fast alles lässt sich abschießen, auch Schüsse und Bomben.",
    guide_8                = "Wird die Kanone getroffen, fällt sie 2,5 Sekunden aus.",
    guide_9                = "Eine rote Linie kündigt einen Sturzflug an. Nach 45 Sekunden ohne Nachschub greifen alle Aliens an.",
    guide_10               = "Nach jeder Welle öffnet die Werkstatt, und ein beschädigtes Gebäude bekommt einen Trefferpunkt zurück.",
    guide_11               = "In Welle 10, 20 und 30 wartet ein Boss. Nach Welle 30 ist gewonnen, danach geht es wahlweise endlos weiter.",
    guide_12               = "Trefferpunkte je Gebäude: Einfach 5, Normal 4, Schwer 3. Pause und Beenden speichern den Durchgang.",

    -- Bestenliste
    lb_ad_cleared          = "Abgeschlossene Wellen",
    lb_ad_best             = "Höchste überstandene Welle",
})

ArcadiaNexus.RegisterLocale("ALIENDEFENSE", "enUS", {

    -- Anzeige
    hud_wave               = "Wave %d/%d",
    hud_endless            = "Wave %d (endless)",
    hud_left               = "%d aliens left",
    hud_scrap              = "Scrap",
    hud_scrap_tip          = "Pays for repairs and upgrades in the workshop. Every wave you survive brings a fixed amount.",
    hud_weapon             = "Weapon",
    hud_weapon_tip         = "Glowing aliens carry a crate. Catch it for a double shot or laser that lasts 15 seconds.",
    hud_ready              = "ready",
    hud_no_power           = "no power",

    -- Knöpfe
    btn_start              = "Start Game",
    btn_new_game           = "New Game",
    btn_exit               = "Exit",
    btn_pause              = "Pause",
    btn_resume_game        = "Resume",
    btn_next_wave          = "Next Wave",
    btn_continue           = "Continue",
    btn_endless            = "Continue in endless mode",
    popup_play_again       = "Play Again",

    -- Schwierigkeiten
    diff_easy              = "Easy",
    diff_normal            = "Normal",
    diff_hard              = "Hard",

    -- Zustände
    state_paused           = "Paused",
    state_gameover         = "The base is destroyed!",
    state_victory          = "All 30 waves survived!",
    state_endless_end      = "Endless run ended – victory retained",
    popup_wave             = "Wave: %d",
    popup_kills            = "Aliens defeated: %d",

    -- Speicherplätze
    menu_title             = "Alien Defense",
    slot_info              = "Wave %d · %s",
    slot_paused            = "in progress",
    slot_broken            = "Cannot be scored",
    slot_broken_note       = "This save is damaged. It can be neither continued nor scored.",
    confirm_overwrite      = "Overwrite save?",
    confirm_overwrite_body = "Slot %d already has a save.",
    confirm_delete         = "Delete this save?",
    confirm_delete_body    = "Slot %d will be cleared.",
    note_old_title         = "Alien Defense has new rules. Your running games have been scored:",
    note_old_win           = "Slot %d: victory, %d waves, %s points",
    note_old_loss          = "Slot %d: ended, %d waves, %s points",

    -- Waffen
    weapon_SINGLE          = "Single shot",
    weapon_DOUBLE          = "Double shot",
    weapon_LASER           = "Laser",

    -- Gegner und Bosse
    foe_S                  = "Scouts",
    foe_D                  = "Divers",
    foe_B                  = "Bombers",
    foe_P                  = "Tanks",
    foe_H                  = "Healers",
    boss_HOOK              = "The Tow Truck",
    boss_SHEEP             = "The Mother Sheep",
    boss_CLAIM             = "The Chief Complainer",

    -- Gebäude
    b_RADAR                = "Radar",
    b_RADAR_tip            = "Warns of dives earlier.",
    b_POWER                = "Power Plant",
    b_POWER_tip            = "Feeds the shield dome. Without the plant it cannot be raised.",
    b_RAMP                 = "Launch Pad",
    b_RAMP_tip             = "Refills your rockets before every wave.",
    b_TRADE                = "Scrap Yard",
    b_TRADE_tip            = "Brings 20% more scrap per wave.",

    -- Werkstatt
    shop_title             = "Wave %d survived – Workshop",
    shop_gain              = "+%d scrap · +%s points",
    shop_repaired          = "%s: +1 hit point",
    shop_next              = "Coming up\nWave %d",
    shop_hint              = "Each building has room for one add-on. If it falls, the add-on is lost.",
    shop_hp                = "%d/%d HP",
    shop_ruin              = "Ruin",
    shop_owned             = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12|t",
    shop_REPAIR            = "Repair",
    shop_REPAIR_tip        = "Restores one hit point to the building.",
    shop_REBUILD           = "Rebuild",
    shop_REBUILD_tip       = "Rebuilds the building with half its hit points.",
    shop_GUN               = "Turret",
    shop_GUN_tip           = "Fires at the nearest enemy every 1.2 seconds on its own.",
    shop_ROOF              = "Shield Roof",
    shop_ROOF_tip          = "Absorbs the first two damage to the building in every wave.",
    shop_RATE              = "Fast Loader",
    shop_RATE_tip          = "The cannon fires 8% faster per level.",
    shop_ROCKET            = "Rockets",
    shop_ROCKET_tip        = "W key: a rocket with area damage. Three per wave, five at level 2. Needs the launch pad to refill.",
    shop_DOME              = "Shield Dome",
    shop_DOME_tip          = "S key: protects the cannon for 2.5 seconds and catches shots. Recharges in 20 seconds, needs the power plant.",

    -- Einstellungen
    sound_enabled          = "Sound enabled",
    sound_shoot            = "Shot Fired",
    sound_alienshoot       = "Alien Shot",
    sound_aliendeath       = "Alien Killed",
    sound_playerhit        = "Cannon or Building Hit",
    sound_weapondrop       = "Crate and Workshop",
    sound_win              = "Victory",
    sound_lose             = "Defeat",
    lbl_screen_flash       = "Screen Flash",
    box_sounds             = "Sound",
    box_visuals            = "Visuals",
    box_guide              = "Guide",

    -- Spielanleitung
    guide_1                = "A / D or arrow keys: move the cannon",
    guide_2                = "Space (hold): fire",
    guide_3                = "W: rocket, S: shield dome (both from the workshop)",
    guide_4                = "P: pause / resume",
    guide_5                = "Defend the four buildings. The game is only lost when all four are destroyed.",
    guide_6                = "Every building helps: the radar warns earlier, the plant feeds the dome, the pad refills rockets, the yard brings more scrap.",
    guide_7                = "You can shoot down almost anything, even shots and bombs.",
    guide_8                = "If the cannon is hit, it is out for 2.5 seconds.",
    guide_9                = "A red line announces a dive. After 45 seconds without reinforcements, all aliens attack.",
    guide_10               = "The workshop opens after every wave, and one damaged building regains a hit point.",
    guide_11               = "A boss waits in waves 10, 20 and 30. Wave 30 is victory; after that you may continue endlessly.",
    guide_12               = "Hit points per building: Easy 5, Normal 4, Hard 3. Pausing and exiting save the run.",

    -- Bestenliste
    lb_ad_cleared          = "Waves cleared",
    lb_ad_best             = "Highest wave survived",
})
