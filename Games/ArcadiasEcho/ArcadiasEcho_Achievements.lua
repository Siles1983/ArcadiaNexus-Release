--[[
    ArcadiaNexus
    Games/ArcadiasEcho/ArcadiasEcho_Achievements.lua
    Achievements fuer ArcadiasEcho (Kategorie: GESCHICK)
    Registriert via ArcadiaNexus.RegisterAchievements({...}).
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.RegisterAchievements({

    {
        id       = "AE_SEQUENCE",
        -- Ältere Stände: Fortschritt auf die erreichte Stufe zurücksetzen (früher Persistence).
        normalizeProgress = function(progress, unlocked)
            if progress.ruleVersion == 2 then return end
            progress.legacyCurrent = progress.current or 0
            local tier, earned = 0, 0
            for i, id in ipairs({ "AE_SEQUENCE_BRONZE", "AE_SEQUENCE_SILBER", "AE_SEQUENCE_GOLD" }) do
                if unlocked[id] ~= nil then tier, earned = i, ({ 8, 15, 25 })[i] end
            end
            progress.tier, progress.current, progress.ruleVersion = tier, earned, 2
        end,
        gameId   = "ARCADIASECHO",
        category = "GESCHICK",
        title_de = "Gedächtniskünstler",
        title_en = "Memory Virtuoso",
        desc_de  = "Merke lange Sequenzen in Arcadia's Echo.",
        desc_en  = "Remember long sequences in Arcadia's Echo.",
        icon     = "Interface\\Icons\\Spell_Shadow_ManaBurn",
        condition = function(data, db)
            if data.gameId ~= "ARCADIASECHO" or data.ruleVersion ~= 2 then return 0 end
            local seq = data.stats and data.stats.maxSequence or 0
            return seq
        end,
        tiers = {
            { id="AE_SEQUENCE_BRONZE", tierName="Bronze", target=8,  xp=15, desc_de="Merke 8 Symbole.",  desc_en="Remember 8 symbols."  },
            { id="AE_SEQUENCE_SILBER", tierName="Silber", target=15, xp=35, desc_de="Merke 15 Symbole.", desc_en="Remember 15 symbols." },
            { id="AE_SEQUENCE_GOLD",   tierName="Gold",   target=25, xp=65, desc_de="Merke 25 Symbole!", desc_en="Remember 25 symbols!" },
        },
    },

    {
        id = "AE_ZERO", gameId = "ARCADIASECHO", category = "GESCHICK",
        hidden = true,
        title_de = "Wie bitte?", title_en = "Pardon Me?",
        desc_de = "Triff gleich die erste Rune falsch.",
        desc_en = "Get the very first rune wrong.",
        icon = "Interface\\Icons\\INV_Misc_Horn_01",
        condition = function(data)
            if data.gameId ~= "ARCADIASECHO" or data.reason ~= "error"
                or (data.stats and data.stats.maxSequence) ~= 0 then return 0 end
            return 1
        end,
        tiers = {
            { id = "AE_ZERO_GOLD", tierName = "Gold", target = 1, xp = 25,
              desc_de = "Triff gleich die erste Rune falsch.", desc_en = "Get the very first rune wrong." },
        },
    },
})
