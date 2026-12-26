--[[
    Ludo of Azeroth – Dice.lua
    Gemalter Holzwürfel: sechs Bilder, Rollen über Kippen und Seitenwechsel. Das Ergebnis kommt aus der Logik; die Seiten
    während des Rollens sind reine Anzeige in fester Folge und verraten nichts.
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.LOA_Dice = {}
local D = ArcadiaNexus.LOA_Dice

D.ROLL_DURATION = 2.0

local ASSETS = "Interface\\AddOns\\ArcadiaNexus\\Games\\LudoOfAzeroth\\assets\\"
local ORDER  = { 1, 4, 2, 6, 3, 5 }     -- nie zweimal dieselbe Seite nacheinander
local FLIPS  = 15                      -- Seitenwechsel je Wurf, gegen Ende seltener
local TILT, HOP = 0.55, 7              -- größter Winkel (Bogenmaß), Sprunghöhe

local function Pose(tex, angle, lift)
    tex:SetRotation(angle)
    tex:ClearAllPoints()
    tex:SetPoint("CENTER", tex:GetParent(), "CENTER", 0, lift)
end

function D:IsRolling()
    return self._rolling ~= nil
end

function D:ShowFace(tex, face)
    face = math.max(1, math.min(6, tonumber(face) or 1))
    self._face = face
    tex:SetTexture(ASSETS .. "loa_dice_" .. face, "CLAMP", "CLAMP", "TRILINEAR")
end

--- Ruhender Würfel: das Ergebnis des laufenden Zugs, sonst bleibt die letzte Seite liegen.
function D:ShowIdle(tex, game)
    if self:IsRolling() then return end
    local value = game and game.dice or 0
    self:ShowFace(tex, value > 0 and value or self._face or 6)
end

function D:CancelRoll()
    local tex = self._rolling
    if not tex then return end
    self._rolling = nil
    self._loop:Stop()
    Pose(tex, 0, 0)
end

--- Rollt `remaining` Sekunden (nach dem Laden der Rest des Wurfs) und zeigt am Ende `face`.
function D:AnimateRoll(tex, face, remaining, onDone)
    self:CancelRoll()
    local total = self.ROLL_DURATION
    local t = total - math.max(0, math.min(total, remaining or total))
    local shown
    self._loop = self._loop or ArcadiaNexus.GameLoop.Create(nil, tex:GetParent())
    self._rolling = tex
    self._loop:Start(function(dt)
        t = t + dt
        local u = t / total
        if u >= 1 then
            self:CancelRoll()
            self:ShowFace(tex, face)
            if onDone then onDone() end
            return
        end
        local calm = 1 - u
        local turn = FLIPS * (1 - calm * calm)          -- läuft schnell an und wird langsamer
        local step = math.floor(turn)
        if step ~= shown then
            shown = step
            self:ShowFace(tex, ORDER[step % #ORDER + 1])
        end
        local side = step % 2 == 0 and 1 or -1
        local arc = math.sin((turn - step) * math.pi)
        Pose(tex, side * TILT * calm * arc, HOP * calm * arc)
    end)
end
