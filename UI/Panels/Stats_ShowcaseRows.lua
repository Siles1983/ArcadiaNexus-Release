--[[
    ArcadiaNexus – Profil-Reiter: Besondere Erfolge und Bestleistungen
    UI/Panels/Stats_ShowcaseRows.lua

    „Make It Yours“, Schritt 4 (docs/GDD/Arcadia Profile/01_GDD.md §5): zwei Belegungen der Präsentationsbox mit einer Zeile
    je Inhalt. Beide lesen nur; gezeichnet werden sie in Stats_Showcase.lua.
        - Erfolge: nur erreichte, gespeichert wird die Gruppe. Die Zeile zeigt immer ihre höchste erreichte Stufe.
        - Bestleistungen: nur, was die Bestenliste als Top 3 zeigt. Gespeichert wird „SPIEL|variante“, der Wert ist immer der aktuelle.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local UI = ArcadiaNexus.UI
local MAX = 4

local function L(key) return ArcadiaNexus.LocaleText("UI", key) end
local function GameLabel(gameId) return ArcadiaNexus.GameRegistry.GetLabel(gameId) end

local function ByGroup(a, b)
    if a.group ~= b.group then return a.group < b.group end
    return a.nr < b.nr
end

-- ============================================================
-- ERFOLGE
-- ============================================================

--- Höchste erreichte Stufe einer Gruppe und ihr Zeitpunkt; nil, solange keine erreicht ist.
local function BestTier(group, unlocked)
    for i = #(group.tiers or {}), 1, -1 do
        local tier = group.tiers[i]
        if unlocked[tier.id] then return tier, unlocked[tier.id] end
    end
end

--- Name im Filter: das Spiel, „Allgemein“, „Level & Titel“ oder „Heldentaten“ wie in der Seitenleiste der Erfolge.
local function AchievementGroupLabel(group)
    if group.retired then return L("ach_feats") end
    if group.gameId == "ALLGEMEIN" then return L("cat_ALLGEMEIN") end
    if group.gameId == "LEVEL_TITEL" then return L("ach_level_titles") end
    return GameLabel(group.gameId)
end

ArcadiaNexus.RegisterProfileShowcase({
    id = "achievements", order = 40, max = MAX, rows = true, locale = "UI",
    labelKey = "stats_case_achievements", emptyKey = "stats_case_achievements_empty", noneKey = "stats_case_achievements_none",
    list = function()
        local out, unlocked, H = {}, ArcadiaNexus.AchievementStore.GetUnlocked(), ArcadiaNexus.AchUI_H
        for nr, group in ipairs(ArcadiaNexus.AchievementData or {}) do
            if BestTier(group, unlocked) then
                out[#out + 1] = { id = group.id, label = H.loc(group.title_de, group.title_en), group = AchievementGroupLabel(group), nr = nr }
            end
        end
        table.sort(out, ByGroup)
        return out
    end,
    get = function(id)
        local H = ArcadiaNexus.AchUI_H
        for _, group in ipairs(ArcadiaNexus.AchievementData or {}) do
            if group.id == id then
                local tier, when = BestTier(group, ArcadiaNexus.AchievementStore.GetUnlocked())
                if not tier then return nil end
                local page = group.retired and "HELDENTATEN" or group.gameId
                return {
                    title = H.loc(group.title_de, group.title_en),
                    lines = { H.TierIconMarkup(tier.tierName, 12) .. " " .. H.TierLabel(tier.tierName) .. "  ·  "
                        .. (group.gameLabel or AchievementGroupLabel(group)) },
                    value = ArcadiaNexus.Format.Date(when, { year4 = true }),
                    icon = group.icon,
                    tip = H.loc(tier.desc_de, tier.desc_en),
                    openKey = "stats_case_open_ach_tt",
                    open = function() UI.Tabs.SetActive("ACHIEVEMENTS", page, group.id) end,
                }
            end
        end
    end,
})

-- ============================================================
-- BESTLEISTUNGEN
-- ============================================================

local function RecordText(gameId, key)
    return ArcadiaNexus.LocaleText(gameId, key) or L(key) or key
end

--- Name der Variante; nil bei Spielen mit nur einer („Gesamt“ sagt dort nichts).
local function VariantLabel(gameId, block)
    if block.id == "default" then return nil end
    return RecordText(gameId, block.labelKey)
end

ArcadiaNexus.RegisterProfileShowcase({
    id = "records", order = 50, max = MAX, rows = true, groupInLabel = true, locale = "UI",
    labelKey = "stats_case_records", emptyKey = "stats_case_records_empty", noneKey = "stats_case_records_none",
    list = function()
        local out, LR, RC = {}, ArcadiaNexus.LeaderboardRegistry, ArcadiaNexus.RetiredContent
        for gameId in pairs(ArcadiaNexus.ScoreManager:GetAllGames() or {}) do
            if ArcadiaNexus.GameRegistry.Exists(gameId) and not RC:IsGame(gameId) then
                for nr, block in ipairs(LR.GetVariantBlocks(gameId).blocks) do
                    if LR.GetRecord(gameId, block) then
                        local game, variant = GameLabel(gameId), VariantLabel(gameId, block)
                        out[#out + 1] = { id = gameId .. "|" .. block.id, label = variant and game .. "  ·  " .. variant or game, group = game, nr = nr }
                    end
                end
            end
        end
        table.sort(out, ByGroup)
        return out
    end,
    get = function(id)
        local gameId, variantId = id:match("^([^|]+)|(.+)$")
        if not gameId or not ArcadiaNexus.GameRegistry.Exists(gameId) or ArcadiaNexus.RetiredContent:IsGame(gameId) then return nil end
        local LR = ArcadiaNexus.LeaderboardRegistry
        for _, block in ipairs(LR.GetVariantBlocks(gameId).blocks) do
            if block.id == variantId then
                local value, section = LR.GetRecord(gameId, block)
                if not value then return nil end
                local variant, kind = VariantLabel(gameId, block), RecordText(gameId, section.titleKey)
                return {
                    title = GameLabel(gameId),
                    lines = { variant and variant .. "  ·  " .. kind or kind },
                    value = "|cffffd700" .. value .. "|r",
                    logo = ArcadiaNexus.GameRegistry.GetLogo(gameId),
                    openKey = "stats_case_open_record_tt",
                    open = function() UI.Tabs.SetActive("SCOREBOARD", gameId) end,
                }
            end
        end
    end,
})
