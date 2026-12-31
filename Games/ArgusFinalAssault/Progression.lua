local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Kampagnenbuchung als reine Logik (Phase 4.3)
    Games/ArgusFinalAssault/Progression.lua

    GDD §5.4, §10.1, §10.2; Umsetzungsvertrag §10.3, §10.6. Keine WoW-API, kein Speicherzugriff: Results.lua lädt den
    Slot, ruft Pg.Apply innerhalb des Sicherungspunkts und schreibt ihn zurück. Headless getestet (afa_progression).

    Versuch r = { result = "WIN" | "LOSS", levelIndex, score, drops, kills, grazes, hits, time, bossKill,
                  lbEligible, criteria = { clear, score, mission } }
        Sternkriterien (O-09): nur bei WIN werden fehlende erfüllte Kriterien ergänzt, nie entfernt; Sterne = Anzahl,
        sinken nie (gleiche Regel wie CampaignProgress.RecordLevel). 30 Argunit je neuem Kriterium, genau einmal.
        Argunit (O-23): Erstsieg floor(Drops × 1) + Erstabschluss + neue Sternboni + erstmaliger Bossbonus;
        erneuter Sieg floor(Drops × 0,5) + neue Sternboni; Niederlage floor(Drops × 0,25), keine Boni.
        Freischaltungen aus clearedLevel: Slot 1 nach L2, Slot 2 und Naaru nach L8, Bastion nach L12.
        Levelwerte: levelBest je Sieg, lbBest nur bestenlistenfähig (§5.5), bestGraze je Versuch.

    Hangar (Phase 4.5, GDD §5.1–§5.3, §5.7): Kauf und Ausrüstung verändern nur den übergebenen Spielstand; der Renderer
    schreibt ihn danach mit AFA_Settings:SaveSlot (Slot-Speicher, keine Buchung) und nie während eines Levels.
        Pg.SystemState(data, save, id) → { level, max, nextCost, locked, unlockAfter, reason }
            reason: nil (kaufbar) | "max" | "locked" (Freischaltung nach Level unlockAfter) | "argunit" (zu wenig)
        Pg.Buy(data, save, id) → true, cost | false, reason   Stufen sind nicht rückbaubar (kein Verkauf).
            Erste Stufe eines Sekundärsystems: in den ersten freien, offenen Sekundärslot einsetzen (Komfort).
        Pg.SetVariant(data, save, id, variant)  ab Stufe variantFrom (3), kostenlos      → true | false, reason
        Pg.Equip(data, save, slotKey, id|nil)   Sekundärslot slot1/slot2 (offen), System ab Stufe 1; liegt es im
                                                anderen Slot, werden die beiden getauscht       → true | false, reason
        Pg.SetAbility(data, save, ability)      Lichtwelle immer, Naaru/Bastion nach Freischaltung → true | false

    Kennzahlen (Phase 4.6, nur lesen): CampaignPoints, TotalStars, MissionCount, ChaptersCleared, PerfectChapters,
    FullyUpgraded – Grundlage für score.aggregate (Bestenliste) und die Erfolge.
]]

local Pg = {}
ArcadiaNexus.AFA_Progression = Pg

local floor, max, min = math.floor, math.max, math.min
local CRITERIA = { "clear", "score", "mission" }
Pg.CRITERIA = CRITERIA

function Pg.LevelId(index) return string.format("L%02d", index) end
function Pg.Chapter(R, index) return floor((index - 1) / R.levelsPerChapter) + 1 end

--- Punkteschwelle des Sternkriteriums `score`: level.starScore oder starRatio × (Höchstpunktzahl ohne Streifer-Anteil),
--- gerundet (B4K-11, Siles 2026-12-04: Streifer helfen, sind aber keine Pflicht; die Höchstpunktzahl bleibt Obergrenze).
function Pg.StarThreshold(data, level, diff)
    if level.starScore then return level.starScore end
    local Sc = ArcadiaNexus.AFA_Scoring
    local base = Sc.LevelMaxScore(data, level, diff) - Sc.LevelGrazeMax(data, level, diff)
    return floor(base * (level.starRatio or data.Rules.starScoreRatio) + 0.5)
end

--- Erfüllte Kriterien eines Versuchs (bei Niederlage keine).
function Pg.Criteria(data, level, diff, result, score, missionOk)
    if result ~= "WIN" then return { clear = false, score = false, mission = false } end
    return { clear = true, score = score >= Pg.StarThreshold(data, level, diff), mission = missionOk and true or false }
end

function Pg.CountCriteria(c)
    local n = 0
    for _, k in ipairs(CRITERIA) do if c and c[k] then n = n + 1 end end
    return n
end

--- Level spielbar? Freigeschaltet ist das nächste nach dem höchsten geschafften (lineare Kampagne, GDD §7).
function Pg.IsUnlocked(save, index)
    return index >= 1 and index <= save.campaign.clearedLevel + 1
end

--- Freischaltungen nach dem Stand von clearedLevel (Upgrades: slotAfter, abilities.unlockAfter).
function Pg.Unlocks(data, cleared)
    local U = data.Upgrades
    return { slot1 = cleared >= U.slotAfter[1], slot2 = cleared >= U.slotAfter[2],
             naaru = cleared >= U.abilities.naaru.unlockAfter, bastion = cleared >= U.abilities.bastion.unlockAfter }
end

--- Versuch auf den Spielstand anwenden (verändert save). Rückgabe: gain für Ergebnisdialog und Tests.
function Pg.Apply(data, save, r)
    local R, Sc = data.Rules, ArcadiaNexus.AFA_Scoring
    local lv, win = r.levelIndex, r.result == "WIN"
    local crit = save.criteria[lv] or {}
    local firstClear = win and not crit.clear
    local gain = { outcome = win and (firstClear and "firstWin" or "win") or "loss", newCriteria = {},
                   unlocks = {}, firstClear = firstClear, bonus = 0, bossBonus = 0 }
    local bonus = 0
    if win then
        for _, k in ipairs(CRITERIA) do
            if r.criteria[k] and not crit[k] then
                crit[k] = true
                gain.newCriteria[#gain.newCriteria + 1] = k
            end
        end
        if #gain.newCriteria > 0 then save.criteria[lv] = crit end
        bonus = bonus + #gain.newCriteria * R.argunitStarBonus
        if firstClear then bonus = bonus + R.argunitFirstBase + R.argunitFirstPerLevel * lv end
        local ch = Pg.Chapter(R, lv)
        if r.bossKill then
            if firstClear and not save.bosses[ch] then
                gain.bossBonus = R.argunitBossBonus
                bonus = bonus + gain.bossBonus
            end
            save.bosses[ch] = true
        end
        -- Sterne und Fortschritt (Regel von CampaignProgress.RecordLevel, ohne Core in der reinen Logik)
        local c = save.campaign
        local before = c.stars[lv] or 0
        local stars = max(before, Pg.CountCriteria(crit))
        c.stars[lv] = stars
        gain.stars, gain.newStars = stars, stars - before
        c.clearedLevel = max(c.clearedLevel, lv)
        c.currentLevel = max(c.currentLevel, min(R.levelCount, lv + 1))
        local now = Pg.Unlocks(data, c.clearedLevel)
        for _, k in ipairs({ "slot1", "slot2", "naaru", "bastion" }) do
            if now[k] and not save.unlocks[k] then
                save.unlocks[k] = true
                gain.unlocks[#gain.unlocks + 1] = k
            end
        end
    else
        gain.stars, gain.newStars = save.campaign.stars[lv] or 0, 0
    end
    gain.bonus = bonus
    gain.argunit = Sc.Argunit(gain.outcome, r.drops, bonus)
    save.argunit = save.argunit + gain.argunit
    save.argunitEarned = save.argunitEarned + gain.argunit

    local info = save.levels[lv] or {}
    if win then
        info.clears = (info.clears or 0) + 1
        if r.score > (info.levelBest or 0) then info.levelBest = r.score; gain.newLevelBest = true end
        if r.lbEligible and r.score > (info.lbBest or 0) then info.lbBest = r.score end
        if r.criteria.mission then info.missionDone = true end
        if r.hits == 0 then info.noHit = true end
    end
    if r.grazes > (info.bestGraze or 0) then info.bestGraze = r.grazes end
    save.levels[lv] = info

    local st = save.stats
    st.kills, st.grazes = st.kills + r.kills, st.grazes + r.grazes
    st.playTime = st.playTime + floor(r.time)
    for _, k in ipairs(gain.newCriteria) do if k == "mission" then st.missionsDone = st.missionsDone + 1 end end
    return gain
end

-- ── Hangar (Phase 4.5) ─────────────────────────────────────────
local function Contains(list, v)
    for _, x in ipairs(list) do if x == v then return true end end
    return false
end

--- Zustand eines Schiffssystems für Karte und Kauf (nur lesen).
function Pg.SystemState(data, save, id)
    local sys = data.Upgrades[id]
    if not sys then return nil end
    local level = save.upgrades[id]
    local st = { level = level, max = sys.max, unlockAfter = sys.unlockAfter or 0 }
    st.locked = save.campaign.clearedLevel < st.unlockAfter
    if level >= sys.max then
        st.reason = "max"
    else
        st.nextCost = sys.cost[level + 1]
        if st.locked then st.reason = "locked"
        elseif save.argunit < st.nextCost then st.reason = "argunit" end
    end
    return st
end

--- Freien, offenen Sekundärslot finden (slot1 vor slot2) oder nil.
local function FreeSlot(save, id)
    local lo = save.loadout
    if lo.slot1 == id or lo.slot2 == id then return nil end
    if save.unlocks.slot1 and lo.slot1 == nil then return "slot1" end
    if save.unlocks.slot2 and lo.slot2 == nil then return "slot2" end
    return nil
end

--- Nächste Stufe kaufen (verändert save). Rückgabe true, Kosten | false, Grund.
function Pg.Buy(data, save, id)
    local st = Pg.SystemState(data, save, id)
    if not st then return false, "unknown" end
    if st.reason then return false, st.reason end
    save.argunit = save.argunit - st.nextCost
    save.upgrades[id] = st.level + 1
    if data.Upgrades[id].secondary and st.level == 0 then
        local slot = FreeSlot(save, id)
        if slot then save.loadout[slot] = id end
    end
    return true, st.nextCost
end

--- Waffenvariante wählen (kostenlos, ab Stufe variantFrom).
function Pg.SetVariant(data, save, id, variant)
    local U = data.Upgrades
    local sys = U[id]
    if not (sys and sys.variants and Contains(sys.variants, variant)) then return false, "unknown" end
    if save.upgrades[id] < U.variantFrom then return false, "level" end
    save.variants[id] = variant
    return true
end

--- Sekundärslot belegen oder leeren (id = nil). Liegt das System im anderen Slot, tauschen beide.
function Pg.Equip(data, save, slotKey, id)
    local U, lo = data.Upgrades, save.loadout
    if slotKey ~= "slot1" and slotKey ~= "slot2" then return false, "unknown" end
    if not save.unlocks[slotKey] then return false, "slot" end
    if id == nil then lo[slotKey] = nil; return true end
    if not Contains(U.secondaries, id) then return false, "unknown" end
    if save.upgrades[id] < 1 then return false, "level" end
    local other = slotKey == "slot1" and "slot2" or "slot1"
    if lo[other] == id then lo[other] = lo[slotKey] end
    lo[slotKey] = id
    return true
end

--- Matrix-Fähigkeit wählen (Lichtwelle immer, Naaru/Bastion nach Freischaltung).
function Pg.SetAbility(data, save, ability)
    if not data.Upgrades.abilities[ability] then return false, "unknown" end
    if ability ~= "lightwave" and not save.unlocks[ability] then return false, "locked" end
    save.loadout.ability = ability
    return true
end

-- ── Kennzahlen für Bestenliste und Erfolge (Phase 4.6) ────────────
-- Nur lesen. Results.lua ruft sie nach Pg.Apply im Sicherungspunkt auf und gibt das Ergebnis an score.aggregate.

--- Kampagnenpunkte (GDD §10.3): Summe der bestenlistenfähigen Bestwerte (lbBest) aller gewonnenen Level.
function Pg.CampaignPoints(save)
    local sum = 0
    for _, info in pairs(save.levels) do sum = sum + (info.lbBest or 0) end
    return sum
end

function Pg.TotalStars(save)
    local n = 0
    for _, s in pairs(save.campaign.stars) do n = n + s end
    return n
end

--- Erfüllte Missionskriterien (eines je Level).
function Pg.MissionCount(save)
    local n = 0
    for _, c in pairs(save.criteria) do if c.mission then n = n + 1 end end
    return n
end

--- Abgeschlossene Kapitel (Kapitelboss = letztes Level des Kapitels besiegt; Level werden der Reihe nach frei).
function Pg.ChaptersCleared(R, save)
    return floor(save.campaign.clearedLevel / R.levelsPerChapter)
end

--- Kapitel mit allen Sternkriterien (levelsPerChapter × 3).
function Pg.PerfectChapters(R, save)
    local n = 0
    for ch = 1, R.levelCount / R.levelsPerChapter do
        local all = true
        for i = 1, R.levelsPerChapter do
            if Pg.CountCriteria(save.criteria[(ch - 1) * R.levelsPerChapter + i]) < #CRITERIA then all = false end
        end
        if all then n = n + 1 end
    end
    return n
end

--- Namen der Waffenvarianten, die ein Loadout (Settings.BuildLoadout) an Bord hat (Erfolg AFA_ARSENAL).
function Pg.LoadoutVariants(loadout)
    local out = {}
    for _, id in ipairs(loadout and loadout.slots or {}) do
        out[#out + 1] = loadout.variants and loadout.variants[id]
    end
    return out
end

--- Alle Schiffssysteme auf Höchststufe (GDD §12 AFA_FULL_UPGRADE, 8 380 Argunit).
function Pg.FullyUpgraded(data, save)
    for _, id in ipairs(data.Upgrades.order) do
        if (save.upgrades[id] or 0) < data.Upgrades[id].max then return false end
    end
    return true
end

-- ── Dev-Slot (Phase 4.7, E-P4-4) ──────────────────────────────
-- Nur für Slots mit save.dev (Engine prüft DevMode und Markierung). Ein Dev-Slot bucht nie (devTouched).

--- Level 1…n als abgeschlossen werten (ohne Sterne), Freischaltungen nachziehen. Nur vorwärts.
function Pg.DevUnlock(data, save, n)
    local R, c = data.Rules, save.campaign
    if type(n) ~= "number" or n ~= floor(n) or n < 0 or n > R.levelCount then return false, "range" end
    c.clearedLevel = max(c.clearedLevel, n)
    c.currentLevel = max(c.currentLevel, min(R.levelCount, c.clearedLevel + 1))
    local now = Pg.Unlocks(data, c.clearedLevel)
    for _, k in ipairs({ "slot1", "slot2", "naaru", "bastion" }) do
        if now[k] then save.unlocks[k] = true end
    end
    return true
end

