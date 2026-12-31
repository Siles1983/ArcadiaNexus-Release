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

local own = ArcadiaNexus.UI.Sounds.New({
    dir = "Games\\MrglBash\\assets\\sounds\\", settings = function() return S end,
    cues = {
        timer    = { file = "mbh_timer",  switch = "soundOnTimer" },
        bomb     = { file = "mbh_bomb",   switch = "soundOnBomb" },
        fail     = { file = "mbh_fail",   switch = "soundOnFail" },
        cookie   = { file = "mbh_cookie", switch = "soundOnEvent" },
        finley   = { file = "mbh_finley", switch = "soundOnEvent" },
        overflow = { file = "mbh_flood",  switch = "soundOnEvent" },
        tick     = { file = "mbh_tick",   switch = "soundOnRound" },
        finish   = { file = "mbh_finish", switch = "soundOnRound" },
    },
})

--- Klang nach Namen: Murloc-Klänge aus CFG.sounds, alle übrigen eigene.
--- @param gap number|nil  eigener Klang frühestens so viele Sekunden nach dem vorigen
function S:PlaySound(name, gap)
    local call = ArcadiaNexus.MBH_Config.sounds[name]
    if not call then
        if gap then own:Follow(name, gap) else own:Play(name) end
    elseif self:Get("soundEnabled") and self:Get(call.switch) then
        PlaySoundFile(call.file, "SFX")
        own:Touch()
    end
end

--- Wartende Klänge verwerfen (Verlassen, Neustart).
function S:CancelSounds() own:Cancel() end
