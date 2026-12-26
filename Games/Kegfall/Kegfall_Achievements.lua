-- Kegfall: Erfolge (docs/GDD/Kegfall/01_GDD.md §11)
local ArcadiaNexus = _G.ArcadiaNexus

--- Summe eines Zählers über alle Schwierigkeiten
local function Sum(db, field)
    local total = 0
    for _, entry in pairs(db.leaderboard and db.leaderboard.KEGFALL or {}) do total = total + (entry[field] or 0) end
    return total
end

ArcadiaNexus.RegisterAchievements({
    {
        id="KF_LEVEL", gameId="KEGFALL", category="ARCADE",
        title_de="Lehrjahre", title_en="Apprenticeship",
        desc_de="Arbeite dich durch die Hallen der Kampagne.", desc_en="Work your way through the campaign halls.",
        icon="Interface\\Icons\\INV_Misc_Key_03",
        condition = function(data, db)
            if data.gameId ~= "KEGFALL" then return 0 end
            return data.mode == "campaign" and data.result == "WIN" and data.stats.level or 0      -- Level öffnen sich der Reihe nach
        end,
        tiers = {
            { id="KF_LEVEL_BRONZE", tierName="Bronze", target=8, xp=20, desc_de="Schaffe Halle 1.", desc_en="Clear Hall 1." },
            { id="KF_LEVEL_SILBER", tierName="Silber", target=16, xp=40, desc_de="Schaffe Halle 2.", desc_en="Clear Hall 2." },
            { id="KF_LEVEL_GOLD", tierName="Gold", target=24, xp=70, desc_de="Schaffe alle 24 Level!", desc_en="Clear all 24 levels!" },
        },
    },
    {
        id="KF_STARS", gameId="KEGFALL", category="ARCADE",
        title_de="Meisterbrief", title_en="Master's Certificate",
        desc_de="Sammle Sterne in einem Speicherplatz.", desc_en="Collect stars in one save slot.",
        icon="Interface\\Icons\\INV_Scroll_03",
        condition = function(data, db)
            if data.gameId ~= "KEGFALL" then return 0 end
            return data.mode == "campaign" and data.stats.totalStars or 0
        end,
        tiers = {
            { id="KF_STARS_BRONZE", tierName="Bronze", target=24, xp=20, desc_de="Sammle 24 Sterne.", desc_en="Collect 24 stars." },
            { id="KF_STARS_SILBER", tierName="Silber", target=48, xp=40, desc_de="Sammle 48 Sterne.", desc_en="Collect 48 stars." },
            { id="KF_STARS_GOLD", tierName="Gold", target=72, xp=70, desc_de="Sammle alle 72 Sterne!", desc_en="Collect all 72 stars!" },
        },
    },
    {
        id="KF_VALVES", gameId="KEGFALL", category="ARCADE",
        title_de="Alles dicht", title_en="Watertight",
        desc_de="Schließe Ventile in Kampagne und Endlos-Modus.", desc_en="Shut valves in campaign and endless mode.",
        icon="Interface\\Icons\\INV_Misc_Gear_01",
        condition = function(data, db)
            if data.gameId ~= "KEGFALL" then return 0 end
            return Sum(db, "valves")
        end,
        tiers = {
            { id="KF_VALVES_BRONZE", tierName="Bronze", target=25, xp=15, desc_de="Schließe 25 Ventile.", desc_en="Shut 25 valves." },
            { id="KF_VALVES_SILBER", tierName="Silber", target=100, xp=35, desc_de="Schließe 100 Ventile.", desc_en="Shut 100 valves." },
            { id="KF_VALVES_GOLD", tierName="Gold", target=300, xp=60, desc_de="Schließe 300 Ventile!", desc_en="Shut 300 valves!" },
        },
    },
    {
        id="KF_STEER", gameId="KEGFALL", category="ARCADE",
        title_de="Weichensteller", title_en="Switchman",
        desc_de="Zerschlage oder verlade umgelenkte Fässer.", desc_en="Smash or load steered kegs.",
        icon="Interface\\Icons\\INV_Crate_01",
        condition = function(data, db)
            if data.gameId ~= "KEGFALL" then return 0 end
            return Sum(db, "steered")
        end,
        tiers = {
            { id="KF_STEER_BRONZE", tierName="Bronze", target=25, xp=15, desc_de="25 Fässer.", desc_en="25 kegs." },
            { id="KF_STEER_SILBER", tierName="Silber", target=100, xp=35, desc_de="100 Fässer.", desc_en="100 kegs." },
            { id="KF_STEER_GOLD", tierName="Gold", target=300, xp=60, desc_de="300 Fässer!", desc_en="300 kegs!" },
        },
    },
    {
        id="KF_ENDLESS", gameId="KEGFALL", category="ARCADE",
        title_de="Überstunden", title_en="Overtime",
        desc_de="Schaffe viele Level in einem Endlos-Lauf.", desc_en="Clear many levels in one endless run.",
        icon="Interface\\Icons\\INV_Misc_PocketWatch_01",
        condition = function(data, db)
            if data.gameId ~= "KEGFALL" then return 0 end
            return data.mode == "endless" and data.stats.cleared or 0
        end,
        tiers = {
            { id="KF_ENDLESS_BRONZE", tierName="Bronze", target=5, xp=20, desc_de="5 Level in einem Lauf.", desc_en="5 levels in one run." },
            { id="KF_ENDLESS_SILBER", tierName="Silber", target=10, xp=40, desc_de="10 Level in einem Lauf.", desc_en="10 levels in one run." },
            { id="KF_ENDLESS_GOLD", tierName="Gold", target=20, xp=65, desc_de="20 Level in einem Lauf!", desc_en="20 levels in one run!" },
        },
    },
})
