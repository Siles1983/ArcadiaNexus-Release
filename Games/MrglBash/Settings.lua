-- ArcadiaNexus – Games/MrglBash/Settings.lua
-- Spieleinstellungen von Mrgl-Bash in gameSettings.MRGLBASH (nur über Persistence).

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.MBH_Settings = {}
local S = ArcadiaNexus.MBH_Settings

local P = ArcadiaNexus.Persistence
local DB_KEY = "MRGLBASH"
local DEFAULTS = {
    difficulty   = "EASY",
    overflow     = true,    -- R-21: Standard an
    soundEnabled = true,
    soundOnStart   = true,  -- Murloc-Ruf nach dem Countdown
    soundOnHit     = true,  -- Standard-Murloc und Finte
    soundOnTimer   = true,
    soundOnBomb    = true,
    soundOnSpecial = true,  -- Treffer auf Cookie oder Finley
    soundOnFail    = true,
    soundOnEvent   = true,  -- Auftauchen von Cookie/Finley, Overflow
    soundOnRound   = true,  -- Countdown-Ticken, Rundenende
}
S.DEFAULTS = DEFAULTS

local VALID_DIFF = { EASY = true, NORMAL = true, HARD = true }

function S:NormalizeDifficulty(value)
    value = type(value) == "string" and value:upper() or ""
    return VALID_DIFF[value] and value or DEFAULTS.difficulty
end

--- Während einer Runde sind Schwierigkeit und Overflow fest (Highscore-Variante der Runde).
function S:IsConfigLocked()
    local E = ArcadiaNexus.MBH_Engine
    return E and E._round ~= nil or false
end

function S:Get(key)
    local v = P:GetGameSettings(DB_KEY)[key]
    if v == nil then return DEFAULTS[key] end
    return v
end

function S:Set(key, value)
    if (key == "difficulty" or key == "overflow") and self:IsConfigLocked() then return false end
    if key == "difficulty" then value = self:NormalizeDifficulty(value) end
    if key == "overflow" then value = value and true or false end
    P:SetGameSetting(DB_KEY, key, value)
    local R = ArcadiaNexus.MBH_Renderer
    if R and R.RefreshControls then R:RefreshControls() end
    return true
end

function S:Reset()
    local db = P:GetGameSettings(DB_KEY)
    local locked = self:IsConfigLocked()
    for k in pairs(DEFAULTS) do
        if not (locked and (k == "difficulty" or k == "overflow")) then db[k] = nil end
    end
    local R = ArcadiaNexus.MBH_Renderer
    if R and R.RefreshControls then R:RefreshControls() end
end

--- Sound nur, wenn Master und Einzelschalter an sind.
--- sound = SoundKit-Nummer oder { file = FileDataID } (CFG.sounds).
function S:PlaySound(group, sound)
    if not sound or self:Get("soundEnabled") == false then return end
    if group and self:Get(group) == false then return end
    if type(sound) == "table" then PlaySoundFile(sound.file, "SFX") else PlaySound(sound, "SFX") end
end
