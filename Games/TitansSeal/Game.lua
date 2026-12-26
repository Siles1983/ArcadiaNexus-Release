local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/TitansSeal/Game.lua
-- Dünner Session-Wrapper um die Logik (Vorbild des früheren Codebreaker). Hält das Board als self.board.

local G = {}
ArcadiaNexus.TS_Game = G

function G:New()
    return setmetatable({ board = nil }, { __index = G })
end

function G:Init(difficulty)
    self.board = ArcadiaNexus.TS_Logic:NewBoard(difficulty)
    return self.board ~= nil
end

function G:SubmitGuess()
    return ArcadiaNexus.TS_Logic:SubmitGuess(self.board)
end

function G:GetBoardState()
    local state = ArcadiaNexus.TS_Logic:GetBoardState(self.board)
    state.runId, state.resultPending, state.devTouched = self.runId, self.resultPending, self.devTouched
    return state
end

function G:Snapshot()
    local state = self:GetBoardState()
    state.saveVersion, state.timestamp = ArcadiaNexus.TS_Logic.SAVE_VERSION, GetServerTime()
    return state
end

function G:Load(save)
    local Lg = ArcadiaNexus.TS_Logic
    if not Lg:ValidateSave(save) then return false end
    self.board = Lg:GetBoardState(save)
    self.runId, self.resultPending, self.devTouched = save.runId, save.resultPending, save.devTouched
    return true
end
