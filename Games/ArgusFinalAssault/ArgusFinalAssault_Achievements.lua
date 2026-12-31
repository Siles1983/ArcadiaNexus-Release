local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Erfolge (Phase 4.6, vier neue im Remaster)
    Games/ArgusFinalAssault/ArgusFinalAssault_Achievements.lua

    GDD §12 und Remaster/04_EXARCH.md §5: sechzehn Gruppen mit Blizzard-Icons (O-17). Die Bedingungen lesen nur die Bestenlisten-Einträge, die
    score.aggregate in Results.lua schreibt (je Schwierigkeit easy/normal/hard). Dadurch wirken sie rückwirkend und
    Dev-Läufe zählen nie (ohne runId keine Buchung, kein Eintrag).
    Ausnahme „Vollendete Vindikaar“: der Hangar meldet den letzten Kauf sofort (AM:Trigger mit afaFullUpgrade);
    sonst zählt der Ausbau beim nächsten gebuchten Level (fullUpgrade im Eintrag).
]]

local GAME_ID = "ARGUSASSAULT"
local DIFFS = { "easy", "normal", "hard" }
local RANK = { easy = 1, normal = 2, hard = 3 }

local function entries(db) return (db.leaderboard or {})[GAME_ID] or {} end
local function eligible(data) return data.gameId == GAME_ID or data._retroactive == true end

local function Num(v) return type(v) == "number" and v or 0 end

--- Summe eines Feldes über alle Schwierigkeiten.
local function sum(field)
    return function(data, db)
        if not eligible(data) then return 0 end
        local n, e = 0, entries(db)
        for _, d in ipairs(DIFFS) do n = n + Num((e[d] or {})[field]) end
        return n
    end
end

--- Bestwert eines Feldes über alle Schwierigkeiten.
local function best(field)
    return function(data, db)
        if not eligible(data) then return 0 end
        local n, e = 0, entries(db)
        for _, d in ipairs(DIFFS) do n = math.max(n, Num((e[d] or {})[field])) end
        return n
    end
end

--- Schwerste abgeschlossene Kampagne: Leicht 1, Normal 2, Schwer 3.
local function campaignRank(data, db)
    if not eligible(data) then return 0 end
    local n, e = 0, entries(db)
    for _, d in ipairs(DIFFS) do
        if Num((e[d] or {}).campaignsCompleted) > 0 then n = math.max(n, RANK[d]) end
    end
    return n
end

--- Verschiedene Merker einer Menge (Kapitel, Level, Variante) über alle Schwierigkeiten.
local function distinct(field)
    return function(data, db)
        if not eligible(data) then return 0 end
        local seen, n, e = {}, 0, entries(db)
        for _, d in ipairs(DIFFS) do
            local set = (e[d] or {})[field]
            if type(set) == "table" then
                for key in pairs(set) do
                    if not seen[key] then seen[key], n = true, n + 1 end
                end
            end
        end
        return n
    end
end

local function fullUpgrade(data, db)
    if data.gameId == GAME_ID and data.afaFullUpgrade == true then return 1 end
    return best("fullUpgrade")(data, db)
end

local function mothership(data, db)
    if not eligible(data) then return 0 end
    return Num((entries(db).hard or {}).mothershipNoHit)
end

local function tiers(id, targets, de, en, names)
    local suffix, xp = { "BRONZE", "SILBER", "GOLD" }, { 15, 30, 55 }
    names = names or {}
    local out = {}
    for i, target in ipairs(targets) do
        out[i] = { id = "AFA_" .. id .. "_" .. suffix[i], tierName = ({ "Bronze", "Silber", "Gold" })[i],
            target = target, xp = xp[i],
            desc_de = string.format(de, names[i] and names[i][1] or target),
            desc_en = string.format(en, names[i] and names[i][2] or target) }
    end
    return out
end

local function single(id, de, en)
    return { { id = "AFA_" .. id .. "_GOLD", tierName = "Gold", target = 1, xp = 25, desc_de = de, desc_en = en } }
end

local function group(id, title_de, title_en, desc_de, desc_en, icon, condition, tierList, hidden)
    return { id = "AFA_" .. id, gameId = GAME_ID, category = "ARCADE",
        title_de = title_de, title_en = title_en, desc_de = desc_de, desc_en = desc_en,
        icon = "Interface\\Icons\\" .. icon, condition = condition, tiers = tierList, hidden = hidden }
end

ArcadiaNexus.RegisterAchievements({
    group("CHAPTERS", "Befreier von Argus", "Liberator of Argus",
        "Schließe Kapitel der Kampagne ab (bester Feldzug).", "Complete chapters of the campaign (best campaign).",
        "Spell_Holy_SealOfRighteousness", best("bestChapters"),
        tiers("CHAPTERS", { 1, 3, 5 }, "Schließe %d Kapitel in einem Feldzug ab.",
            "Complete %d chapters in one campaign.")),
    group("CAMPAIGN", "Die Legion fällt", "The Legion Falls",
        "Besiege das Mutterschiff in Level 20.", "Defeat the mothership in level 20.",
        "Spell_Shadow_SummonFelGuard", campaignRank,
        tiers("CAMPAIGN", { 1, 2, 3 }, "Schließe Level 20 auf %s oder schwerer ab.",
            "Complete level 20 on %s or harder.",
            { { "Leicht", "Easy" }, { "Normal", "Normal" }, { "Schwer", "Hard" } })),
    group("STARS", "Sternenpfad", "Path of Stars",
        "Sammle Sterne in einem Feldzug.", "Collect stars in one campaign.",
        "Spell_Holy_HolyBolt", best("bestStars"),
        tiers("STARS", { 20, 40, 60 }, "Sammle %d Sterne in einem Feldzug.", "Collect %d stars in one campaign.")),
    group("KILLS", "Dämonenjäger", "Demon Hunter",
        "Schieße Gegner ab.", "Shoot down enemies.",
        "Spell_Fire_FelFire", sum("kills"),
        tiers("KILLS", { 500, 2500, 10000 }, "Schieße %d Gegner ab.", "Shoot down %d enemies.")),
    group("GRAZE", "Haaresbreite", "Hair's Breadth",
        "Streife viele Geschosse in einem Level.", "Graze many projectiles in one level.",
        "Ability_Rogue_Sprint", best("bestGraze"),
        tiers("GRAZE", { 100, 200, 300 }, "Streife %d Geschosse in einem Level.", "Graze %d projectiles in one level.")),
    group("NOHIT_BOSS", "Unberührt", "Untouched",
        "Besiege Kapitelbosse ohne Hüllentreffer.", "Defeat chapter bosses without a hull hit.",
        "Spell_Holy_PowerWordShield", distinct("noHitBosses"),
        tiers("NOHIT_BOSS", { 1, 3, 5 }, "Besiege %d verschiedene Kapitelbosse ohne Hüllentreffer.",
            "Defeat %d different chapter bosses without a hull hit.")),
    group("PRECISION", "Ruhige Hand", "Steady Hand",
        "Schließe Level ab, ohne die Matrix-Fähigkeit einzusetzen.", "Complete levels without using the matrix ability.",
        "Ability_Hunter_SniperShot", sum("noMatrixWins"),
        tiers("PRECISION", { 1, 5, 10 }, "Schließe %d Level ohne Matrix-Fähigkeit ab.",
            "Complete %d levels without the matrix ability.")),
    group("MISSIONS", "Auftrag erfüllt", "Mission Complete",
        "Erfülle Missionsziele in einem Feldzug.", "Fulfil mission objectives in one campaign.",
        "INV_Misc_Note_01", best("bestMissions"),
        tiers("MISSIONS", { 5, 12, 20 }, "Erfülle %d Missionsziele in einem Feldzug.",
            "Fulfil %d mission objectives in one campaign.")),
    group("FULL_UPGRADE", "Vollendete Vindikaar", "The Vindicaar Perfected",
        "Baue alle Schiffssysteme in einem Feldzug auf die Höchststufe aus.",
        "Upgrade all ship systems to their maximum in one campaign.",
        "Trade_Engineering", fullUpgrade,
        single("FULL_UPGRADE", "Alle Systeme auf Höchststufe (8 380 Argunit).", "All systems maxed (8,380 Argunite).")),
    group("MOTHERSHIP_HARD", "Ewige Verdammnis endet", "Eternal Damnation Ends",
        "Besiege das Mutterschiff auf Schwer ohne Hüllentreffer.", "Defeat the mothership on Hard without a hull hit.",
        "Spell_Shadow_Shadowfury", mothership,
        single("MOTHERSHIP_HARD", "Level 20 auf Schwer ohne Hüllentreffer.", "Level 20 on Hard without a hull hit."),
        true),
    group("ARGUNIT", "Argunit-Sammler", "Argunite Hoarder",
        "Verdiene Argunit (alle Feldzüge zusammen).", "Earn Argunite (all campaigns combined).",
        "INV_Misc_Gem_Variety_01", sum("argunitEarned"),
        tiers("ARGUNIT", { 2500, 8500, 15000 }, "Verdiene %d Argunit.", "Earn %d Argunite.")),
    group("PERFECT_CHAPTER", "Makellos", "Flawless",
        "Erfülle alle 12 Sternkriterien eines Kapitels.", "Fulfil all 12 star criteria of a chapter.",
        "Spell_Holy_BlessingOfProtection", best("perfectChapters"),
        tiers("PERFECT_CHAPTER", { 1, 3, 5 }, "Erfülle alle Sternkriterien in %d Kapiteln eines Feldzugs.",
            "Fulfil all star criteria in %d chapters of one campaign.")),
    -- Remaster, Schritt E2 (Exarch Haaveth)
    group("BRIEFED", "Gut zugehört", "Good Listener",
        "Schließe Level gleich beim ersten Anflug samt Auftrag ab.",
        "Complete levels on your very first run, mission included.",
        "INV_Misc_Book_09", distinct("firstTry"),
        tiers("BRIEFED", { 1, 5, 12 }, "Schließe %d verschiedene Level beim allerersten Anflug samt Auftrag ab.",
            "Complete %d different levels on the very first run, mission included.")),
    group("RESERVE", "Nachschub unerwünscht", "Reinforcements Unwelcome",
        "Schieße Gegner aus dem Nachschub ab.", "Shoot down enemies from the reinforcements.",
        "Ability_Warrior_BattleShout", sum("reserveKills"),
        tiers("RESERVE", { 250, 1000, 3000 }, "Schieße %d Gegner aus dem Nachschub ab.",
            "Shoot down %d enemies from the reinforcements.")),
    group("ARSENAL", "Für alles gerüstet", "Ready for Anything",
        "Gewinne Level mit verschiedenen Waffenvarianten an Bord.", "Win levels with different weapon variants on board.",
        "INV_Misc_Gear_01", distinct("variantWins"),
        tiers("ARSENAL", { 2, 4, 6 }, "Gewinne Level mit %d verschiedenen Waffenvarianten.",
            "Win levels with %d different weapon variants.")),
    group("TEA", "Tee wird kalt", "Your Tea Is Getting Cold",
        "Drücke die Besprechung sofort weg und verliere das Level.", "Skip the briefing at once and lose the level.",
        "INV_Drink_04", sum("hastyLosses"),
        single("TEA", "Drücke die Besprechung im ersten möglichen Moment weg und verliere dann das Level.",
            "Skip the briefing the moment you can, then lose the level."),
        true),
})
