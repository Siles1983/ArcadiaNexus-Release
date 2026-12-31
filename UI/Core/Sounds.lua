--[[
    ArcadiaNexus – UI/Core/Sounds.lua

    Zentrale Klangstelle (docs/rebuild/PLAN_SOUND_UPDATE.md, Schritt 1): Nur hier werden PlaySoundFile und PlayMusic gerufen.
    Ein Spiel beschreibt seine Klänge einmal und nennt danach nur noch Namen. Es gibt nur eigene Dateien (OGG), keine
    Klänge des WoW-Clients. Alles läuft über den Kanal „SFX“, damit der Regler für Effekte in WoW gilt.
    Wächter: _tools/test_sounds.py.

    Öffentliche API:
      local sounds = ArcadiaNexus.UI.Sounds.New({
          dir      = "Games\\MeinSpiel\\assets\\sounds\\",       -- im Addon-Ordner, mit \ am Ende
          settings = function() return ArcadiaNexus.XY_Settings end,
          master   = "soundEnabled",                              -- Hauptschalter (Vorgabe); false = das Spiel hat keinen
          cues     = {
              hit  = { file = "xy_hit", switch = "soundOnHit", gap = 0.1 },     -- gap: s, bis derselbe Klang wieder spielt
              step = { file = { "xy_step1", "xy_step2" }, switch = "soundOnStep" },     -- Liste: im Wechsel
              win  = { shared = "win", switch = "soundOnWin" },   -- gemeinsamer Klang aus Shared\Sounds
          },
      })
      sounds:Play("hit")             -- Rückgabe: Handle oder nil, wenn stumm
      sounds:Play("step", 2)         -- aus einer Liste genau diese Datei statt der nächsten
      sounds:Preview("hit")          -- für „Anhören“ in Einstellungen: ohne Schalter und Mindestabstand
      sounds:Stop("hit", 200)        -- letzten Klang dieses Namens beenden; Ausblenden in ms, freiwillig
      sounds:Follow("win", 0.35)     -- frühestens so viele Sekunden nach dem vorigen Klang dieses Spiels, sonst sofort
      sounds:Touch()                 -- ein Klang außerhalb dieser Beschreibung begann gerade; Follow wartet auch auf ihn
      sounds:Cancel()                -- wartende Klänge aus Follow verwerfen (Verlassen, Neustart, Levelwechsel)
      sounds:IsOn("hit")             -- true, wenn kein Schalter den Klang stumm stellt
      Sounds.StartMusic(dir, file)   -- Musik in Schleife (Kanal Musik), löst die Musik der Welt ab
      Sounds.StopMusic()             -- beendet nur Musik, die hier begann; danach spielt wieder die Welt
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.UI = ArcadiaNexus.UI or {}
local Sounds = {}
ArcadiaNexus.UI.Sounds = Sounds

local ROOT = "Interface\\AddOns\\ArcadiaNexus\\"
local SHARED_DIR = "Shared\\Sounds\\"
local CHANNEL = "SFX"

-- Gemeinsame Klänge: Name → Datei in Shared\Sounds (ohne .ogg), erzeugt von _tools/gen_shared_sounds.py.
Sounds.SHARED = {
    click = "an_click", place = "an_place", card = "an_card", flip = "an_flip", chip = "an_chip", dice = "an_dice", capture = "an_capture", invalid = "an_invalid",
    notice = "an_notice", reward = "an_reward", level = "an_level",
    win = "an_win", lose = "an_lose", draw = "an_draw",
}

local Set = {}
Set.__index = Set

local function Path(dir, file)
    assert(type(file) == "string" and file:match("^[%w_]+$"), "Sounds: Dateiname ohne Pfad und Endung erwartet")
    return ROOT .. dir .. file .. ".ogg"
end

local function Files(name, cue, dir)
    assert((cue.file == nil) ~= (cue.shared == nil), "Sounds: genau eins von file und shared, Klang " .. name)
    if cue.shared then
        return { Path(SHARED_DIR, assert(Sounds.SHARED[cue.shared], "Sounds: unbekannter gemeinsamer Klang " .. cue.shared)) }
    end
    local out = {}
    for i, file in ipairs(type(cue.file) == "table" and cue.file or { cue.file }) do out[i] = Path(dir, file) end
    assert(#out > 0, "Sounds: keine Datei, Klang " .. name)
    return out
end

--- Klänge eines Spiels anmelden. Fehler in der Beschreibung brechen schon beim Laden ab.
function Sounds.New(def)
    assert(type(def.settings) == "function", "Sounds: settings muss eine Funktion sein")
    local master = def.master
    if master == nil then master = "soundEnabled" end
    local set = setmetatable({ settings = def.settings, master = master, cues = {} }, Set)
    for name, cue in pairs(def.cues) do
        set.cues[name] = { files = Files(name, cue, def.dir), switch = cue.switch, gap = cue.gap, turn = 0 }
    end
    return set
end

local function PlayCue(cue, nth)
    cue.turn = nth or cue.turn % #cue.files + 1
    local _, handle = PlaySoundFile(cue.files[cue.turn], CHANNEL)
    cue.handle = handle
    return handle
end

--- Klang dieses Namens oder nil, wenn ihn ein Schalter stumm stellt.
local function Audible(set, name)
    local cue = assert(set.cues[name], "Sounds: unbekannter Klang " .. tostring(name))
    local S = set.settings()
    if not S or set.master and not S:Get(set.master) or cue.switch and not S:Get(cue.switch) then return nil end
    return cue
end

function Set:IsOn(name) return Audible(self, name) ~= nil end

function Set:Play(name, nth)
    local cue = Audible(self, name)
    if not cue then return nil end
    local now = GetTime()
    if cue.gap then
        if cue.last and now - cue.last < cue.gap then return nil end
        cue.last = now
    end
    self:Touch()
    return PlayCue(cue, nth)
end

--- Klänge des Clients, die auf Entscheidung von Siles bleiben, spielt ihr Spiel selbst und meldet sie hier.
function Set:Touch()
    local now = GetTime()
    self.last = math.max(self.last or now, now)
end

--- Klänge, die im selben Augenblick anfallen, nacheinander spielen. Stumme Klänge halten niemanden auf.
function Set:Follow(name, gap, nth)
    if not Audible(self, name) then return end
    local now = GetTime()
    local wait = self.last and self.last + gap - now or 0
    if wait <= 0 then self:Play(name, nth); return end
    self.last = now + wait
    self.guard = self.guard or ArcadiaNexus.TimerGuard.New()
    self.guard:After(wait, function() self:Play(name, nth) end)
end

function Set:Cancel()
    if self.guard then self.guard:Cancel() end
    self.last = nil
end

function Set:Preview(name)
    self:Stop(name)
    return PlayCue(self.cues[name])
end

function Set:Stop(name, fade)
    local cue = assert(self.cues[name], "Sounds: unbekannter Klang " .. tostring(name))
    if cue.handle then StopSound(cue.handle, fade) end
    cue.handle = nil
end

local musicOn = false
function Sounds.StartMusic(dir, file)
    PlayMusic(Path(dir, file))
    musicOn = true
end

function Sounds.StopMusic()
    if musicOn then StopMusic() end
    musicOn = false
end

-- Klänge des Hubs. Schalter: Einstellungen > Einblendungen, fehlende Werte gelten als „an“.
-- gap: Mehrere Meldungen auf einmal klingen nur einmal.
local hubSettings = { Get = function(_, key) return ArcadiaNexus.ClientSettingsStore.GetFlag(key, true) end }
Sounds.Hub = Sounds.New({
    master = false, settings = function() return hubSettings end,
    cues = {
        achievement = { shared = "reward", switch = "soundToast", gap = 1.5 },
        trophy      = { shared = "notice", switch = "soundToast", gap = 1.5 },
        gold        = { shared = "chip",   switch = "soundToast", gap = 1.5 },
        levelUp     = { shared = "level",  switch = "soundLevelUp" },
    },
})
