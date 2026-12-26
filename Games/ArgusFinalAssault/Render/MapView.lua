local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Kapitelkarte (Phase 4.4)
    Games/ArgusFinalAssault/Render/MapView.lua

    GDD §7, §11; Umsetzungsvertrag §3.1 (MapView). Slot → Karte: fünf Kapitelseiten mit je vier Knoten (L1–L3 und
    Boss) über UI.CreateCampaignMap (layout "wide", pageSize 4, Seitentitel = Kapitelname). Die Karte liest nur:
    Sterne aus save.campaign.stars, Kriterien aus save.criteria, Bestwerte aus save.levels; Freischaltung über
    AFA_Progression.IsUnlocked, gebaut = Data.Levels-Eintrag vorhanden. Nicht gebaute Level sind als „in Arbeit“
    gesperrt (E:LevelPlayable). Ein Klick führt ins Briefing (Render/Briefing.lua), nicht direkt ins Level.
    Der Kartenknopf öffnet den Hangar (Phase 4.5); zurück zu den Feldzügen geht es über die Leiste („Zurück“).
]]

local A = _G.ArcadiaNexus
local R = A.AFA_Renderer
local GAME_ID = "ARGUSASSAULT"

local function Loc() return A.GetLocaleTable(GAME_ID) end
local function Engine() return A.AFA_Engine end
local function Green(s) return "|cff60e060" .. s .. "|r" end
local function Grey(s) return "|cff909090" .. s .. "|r" end

--- Kacheldaten eines Levels für den Karten-Helper (nur Anzeige).
function R:MapLevel(save, n)
    local L, Pg, D = Loc(), A.AFA_Progression, A.AFA_Data
    local boss = A.AFA_CampaignMap.IsBoss(n)
    local title = string.format(L.tip_title, n, L["lv_" .. n] or "")
    local level = D.Levels[Pg.LevelId(n)]
    if not level or level.index ~= n then
        -- Schutz für fehlende Leveldaten (E-10-6): alle 20 Level sind gebaut, der Zweig bleibt mit neutralem Text
        return { unlocked = false, lockedText = L.map_na, special = boss, tooltipTitle = title,
                 tooltipText = (boss and L.tip_boss .. "\n" or "") .. L.map_na_tip }
    end
    local crit, info = save.criteria[n] or {}, save.levels[n] or {}
    local lines = {}
    if boss then lines[#lines + 1] = L.tip_boss end
    lines[#lines + 1] = string.format(L.tip_mission, L["ms_" .. n] or "")
    lines[#lines + 1] = L.tip_stars
    local names = { clear = L.crit_clear,
                    score = string.format(L.crit_score, Pg.StarThreshold(D, level, save.difficulty)),
                    mission = L.crit_mission }
    for _, k in ipairs(Pg.CRITERIA) do
        lines[#lines + 1] = crit[k] and Green("  " .. names[k]) or Grey("  " .. names[k])
    end
    if info.levelBest then lines[#lines + 1] = string.format(L.tip_best, info.levelBest) end
    if info.lbBest then lines[#lines + 1] = string.format(L.tip_lbbest, info.lbBest) end
    if info.bestGraze then lines[#lines + 1] = string.format(L.tip_graze, info.bestGraze) end
    local unlocked = Engine():LevelPlayable(save, n)
    if not unlocked then lines[#lines + 1] = Grey(L.map_locked_tip) end
    return { unlocked = unlocked, stars = save.campaign.stars[n] or 0, special = boss, tooltipTitle = title,
             tooltipText = table.concat(lines, "\n") }
end

--- Kopfdaten der Karte für einen gültigen Spielstand.
function R:MapView(save)
    local L, S = Loc(), A.AFA_Settings
    return {
        levelCount = A.AFA_Data.Rules.levelCount,
        currentLevel = save.campaign.currentLevel,
        subtitle = string.format(L.map_subtitle, L["diff_" .. save.difficulty] or save.difficulty,
            A.CampaignProgress.TotalStars(save.campaign), S.LEVEL_COUNT * 3, save.argunit),
        actionLabel = L.map_hangar,
        getLevel = function(n) return R:MapLevel(save, n) end,
    }
end

function R:_EnsureMap()
    if self._map then return self._map end
    local CM = A.AFA_CampaignMap
    self._map = A.UI.CreateCampaignMap({
        parent = self._canvas, layout = "wide", pageSize = CM.PAGE_SIZE,
        getView = function()
            local save = A.AFA_Settings:LoadSlot(R._mapSlot)
            if not A.AFA_Settings:ValidateSave(save) then return { levelCount = 1 } end
            return R:MapView(save)
        end,
        getPage = function(page) return CM.GetPage(page, Loc()) end,
        onSelect = function(n) R:SelectLevel(n) end,
        onAction = function() R:ShowHangar(R._mapSlot) end,
    })
    return self._map
end

--- Karte des Slots zeigen (focus = Level, dessen Seite geöffnet wird; Standard currentLevel).
function R:ShowMap(slot, focus)
    local E, S = Engine(), A.AFA_Settings
    if E.sim then return false end
    E:RetryPending()
    local save = S:LoadSlot(slot)
    if not S:ValidateSave(save) then self:ShowSlots(); return false end
    self._mapSlot = slot
    self:_HideMenus()
    A.AFA_Input:SetActive(false)
    if self._hud then self._hud:Hide() end      -- Karte deckt das Canvas; Seitenspalten nicht durchscheinen lassen
    self.state = "MAP"
    self:_EnsureMap():Show(focus or save.campaign.currentLevel)
    self:_RefreshButtons()
    return true
end

function R:SelectLevel(n)
    if self.state ~= "MAP" or not self._mapSlot then return false end
    return self:BeginLevel(self._mapSlot, n)
end
