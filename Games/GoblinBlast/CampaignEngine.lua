local ArcadiaNexus = _G.ArcadiaNexus
--[[
    ArcadiaNexus – Goblin Blast
    Games/GoblinBlast/CampaignEngine.lua
    Ablauf der Kampagne in GB_Engine (docs/GDD/GoblinBlast/01_GDD.md §3 und §10):
      Besprechung (BRIEFING) → PLAYING → GAMEOVER (gebucht) → Karte oder nächstes Level.
    Jeder Versuch ist ein eigener Lauf mit eigener runId und wird genau einmal gebucht. Fortschritt und Sterne
    stehen im Speicherplatz und hängen nicht an der Buchung.
]]

local E = ArcadiaNexus.GB_Engine
local GAME_ID = "GOBLINBLAST"
local BRIEFING_TIME = 3
local DIALOG_POLL = 0.2    -- so oft wird nachgesehen, ob ein Dialog noch offen ist
local RESULT_DELAY = 0.7   -- letzte Explosion bleibt kurz stehen, bevor das Ergebnis erscheint

E._campaignGuard = ArcadiaNexus.TimerGuard.New()

local function Call(method, ...)
    local R = ArcadiaNexus.GB_Renderer
    if R and R[method] then R[method](R, ...) end
end

function E:IsCampaign() return self.board ~= nil and self.board.mode == "campaign" end

--- Neue Kampagne in einem Speicherplatz anlegen. Der Endlos-Lauf des Platzes bleibt.
function E:NewCampaign(slot, difficulty)
    local S = ArcadiaNexus.GB_Settings
    if not S:NewCampaign(slot, difficulty) then return false end
    S:SetActiveSlot(slot); self.activeSlot = slot
    return true
end

function E:_BeginCampaign(slot, board, paused)
    local S = ArcadiaNexus.GB_Settings
    self:RetryPending()
    self:_SaveProgress(); self:_StopLoop(); self:_Neutralize(); self._campaignGuard:Cancel(); self._sounds:Cancel()
    self._generation = self._generation + 1
    local previous = self._sessionId
    self._sessionId = ArcadiaNexus.Lifecycle:RestartGame(GAME_ID, self._sessionId)
    if not self._sessionId then self._sessionId = previous; return false end
    self.activeSlot = slot; S:SetActiveSlot(slot)
    self.board = board; self._resumePhase = "PLAYING"
    self.state = paused and "PAUSED" or "BRIEFING"
    self:_SaveProgress()
    local gen = self._generation
    Call("OnGameStarted", board)
    if self.board ~= board or self._generation ~= gen then return true end
    if paused then
        ArcadiaNexus.Lifecycle:PauseGame(GAME_ID, self._sessionId); Call("ShowPause")
    else
        Call("ShowBriefing", board)
        local function Finish()
            if E.board ~= board or E.state ~= "BRIEFING" then return end
            if E:DialogOpen() then E._campaignGuard:After(DIALOG_POLL, Finish) else E:EndBriefing() end
        end
        self._campaignGuard:After(BRIEFING_TIME, Finish)
    end
    if self.board ~= board or self._generation ~= gen then return true end
    ArcadiaNexus.Engine:Emit("GB_GAME_STARTED", board)
    return true
end

--- Level frisch beginnen. Nur freigeschaltete Level der Kampagne dieses Platzes.
function E:StartLevel(slot, level)
    local S, L, LV = ArcadiaNexus.GB_Settings, ArcadiaNexus.GB_Logic, ArcadiaNexus.GB_Levels
    local campaign, def = S:GetCampaign(slot), LV:GetCampaignLevel(level)
    if not campaign or not def or not S:IsLevelUnlocked(slot, level) then return false end
    local board = L:NewCampaignBoard({ def = def, level = level, difficulty = campaign.difficulty,
        runId = ArcadiaNexus.LocalResults:NewRun(GAME_ID) })
    return self:_BeginCampaign(slot, board, false)
end

--- Unterbrochenes Level pausiert fortsetzen. Ist der Stand nicht mehr gültig, wird nur er verworfen.
function E:ContinueCampaign(slot)
    local S = ArcadiaNexus.GB_Settings
    local campaign = S:GetCampaign(slot)
    local run = campaign and campaign.run
    if not run then return false end
    local def = ArcadiaNexus.GB_Levels:GetCampaignLevel(run.level)
    local board = ArcadiaNexus.GB_Logic:RestoreCampaign(run, def)
    if not board or board.difficulty ~= campaign.difficulty
        or not ArcadiaNexus.LocalResults:CanBook(GAME_ID, board.runId) then
        S:SaveCampaignRun(slot, nil)
        return false
    end
    return self:_BeginCampaign(slot, board, true)
end

function E:EndBriefing()
    if self.state ~= "BRIEFING" or not self.board then return false end
    self._campaignGuard:Cancel()
    self.state = "PLAYING"
    -- Schon gehaltene Richtungen gelten sofort. Die Leertaste legt keine Bombe, sie ist noch gedrückt.
    for token, dir in pairs(self._held or {}) do
        if not (self._blocked and self._blocked[token]) then ArcadiaNexus.GB_Logic:PressDir(self.board, dir) end
    end
    local board = self.board
    Call("OnBriefingEnd", board)
    if self.board == board and self.state == "PLAYING" then self:_StartLoop(); self._sounds:Play("start") end
    return true
end

function E:_CampaignPayload(result)
    local b = self.board
    local stars = ArcadiaNexus.GB_Logic:CampaignStars(b)
    local totalStars, totalPoints = ArcadiaNexus.GB_Settings:CampaignTotals(self.activeSlot, b.level, stars, result == "WIN" and b.score or 0)
    return { gameId = GAME_ID, mode = "campaign", difficulty = b.difficulty, ruleVersion = 2, runId = b.runId,
        score = b.score, result = result, closed = true,
        stats = { hall = b.def.hall, level = b.level, stars = stars, timeMs = math.floor(b.levelTime * 1000 + 0.5),
            hits = b.hits, crates = b.stats.walls, enemies = b.stats.enemies, maxChain = b.stats.maxChain,
            burned = b.burned and 1 or 0, totalStars = totalStars, totalPoints = totalPoints } }
end

function E:_FinishCampaign(result)
    local b, S = self.board, ArcadiaNexus.GB_Settings
    if not b or b.terminal then return end
    b.terminal, b.runResult = true, result
    self.state = "GAMEOVER"; self:_StopLoop(); self:_Neutralize()
    if self._sessionId then ArcadiaNexus.Lifecycle:EndGame(GAME_ID, self._sessionId); self._sessionId = nil end
    local gen = self._generation
    local data = self:_CampaignPayload(result)
    -- Erst Ergebnis sichern, dann Fortschritt schreiben, dann buchen.
    local saved = S:SavePending(data)
    b.record = S:FinishCampaignLevel(self.activeSlot, b.level, result == "WIN" and data.stats or nil, data.score)
    ArcadiaNexus.Engine:Emit("GAME_RESULT", data)
    if data.processed then S:ClearPending(data.runId)
    elseif not saved and GH_LogError then GH_LogError("GoblinBlast", "Kampagnenergebnis nicht gesichert") end
    b.resultData = data
    if self.board ~= b or self._generation ~= gen then return end
    self:_PlayResult(result == "WIN" and "win" or "lost")
    self._campaignGuard:Cancel()
    self._campaignGuard:After(RESULT_DELAY, function()
        if E.board == b and E._generation == gen and E.state == "GAMEOVER" then Call("ShowCampaignResult", b) end
    end)
end

function E:RetryLevel(board)
    if self.board ~= board or self.state ~= "GAMEOVER" then return false end
    return self:StartLevel(self.activeSlot, board.level)
end

function E:NextLevel(board)
    if self.board ~= board or self.state ~= "GAMEOVER" or board.runResult ~= "WIN" then return false end
    return self:StartLevel(self.activeSlot, board.level + 1)
end
