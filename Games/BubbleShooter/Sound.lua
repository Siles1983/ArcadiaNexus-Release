--[[
    ArcadiaNexus – Bubble Shooter
    Games/BubbleShooter/Sound.lua

    Klänge von Arcane Barrage über die zentrale Klangstelle. Eigene Dateien aus _tools/gen_bs_sounds.py, Sieg und
    Niederlage aus dem gemeinsamen Satz. Schuss und Abprallen kommen ständig: leise und mit Mindestabstand.
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.BS_Sound = {}
local Sound = ArcadiaNexus.BS_Sound

local sounds = ArcadiaNexus.UI.Sounds.New({
    dir      = "Games\\BubbleShooter\\assets\\sounds\\",
    settings = function() return ArcadiaNexus.BS_Settings end,
    cues = {
        start      = { file = "bs_start",      switch = "soundOnStart" },
        shoot      = { file = "bs_shot",       switch = "soundOnShoot",  gap = 0.1 },
        bounce     = { file = "bs_bounce",     switch = "soundOnBounce", gap = 0.08 },
        pop        = { file = { "bs_pop1", "bs_pop2", "bs_pop3" }, switch = "soundOnPop" },      -- wenige, mehr, viele Kugeln
        drop       = { file = "bs_drop",       switch = "soundOnDrop" },
        power      = { file = "bs_power",      switch = "soundOnPower" },
        overcharge = { file = "bs_overcharge", switch = "soundOnOvercharge" },
        win        = { shared = "win",         switch = "soundOnWin" },
        lose       = { shared = "lose",        switch = "soundOnLose" },
    },
})
local STEP_GAP, RESULT_GAP = 0.18, 0.35      -- s zwischen zwei Klängen eines Schusses, vor Sieg und Niederlage

function Sound.Play(event) sounds:Play(event) end

--- Folgen eines Schusses nacheinander: Platzen, Absturz, Macht, Overcharge.
function Sound.Step(event, nth) sounds:Follow(event, STEP_GAP, nth) end

function Sound.Pop(count) Sound.Step("pop", count >= 8 and 3 or count >= 5 and 2 or 1) end

function Sound.Result(event) sounds:Follow(event, RESULT_GAP) end

function Sound.Cancel() sounds:Cancel() end

--- Verlassen und Karte: Wartendes verwerfen und Laufendes beenden (PLAN_AUDIT_2026-11-22, G-21).
function Sound.Stop()
    sounds:Cancel()
    for event in pairs(sounds.cues) do sounds:Stop(event) end
end
