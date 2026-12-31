--[[
    ArcadiaNexus – Games/AzerothsTinyGuardians/Engine.lua
    Spielfluss (docs/GDD/ATG/01_GDD.md). Im Hintergrund läuft nichts: Die Bedürfnisse ergeben sich aus der Uhr (Needs.lua).

    state  IDLE | PLAYING
    phase  IDLE | HOME (Tier zu Hause oder auf Ausflug) | GAME (Pflege-Spiel) | STALL | ADOPTING
           TRIPS (Ausflug wählen) | ROOM (Zuhause einrichten) | ALBUM
    gameState  Kopie des Tiers zu Hause; jede Änderung geht sofort über _Save in den Speicher.
    care       laufendes Pflege-Spiel { kind, game, ready, done }; Abbrechen ändert nichts.
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.ATG_Engine = {}
local E = ArcadiaNexus.ATG_Engine

local GAME_ID = "AZEROTHTINYGUARDIANS"
local READY_TIME, DONE_TIME = 1.2, 1.8         -- Vorlauf und Ergebnis eines Pflege-Spiels
local REFRESH = 1                              -- Anzeige der Werte, Sekunden

E.state, E.phase = "IDLE", "IDLE"
E.unreadable = 0

local _gameLoop = ArcadiaNexus.GameLoop.Create("ArcadiaNexus_ATG_LoopFrame")

-- Eigene Klänge aus _tools/gen_atg_sounds.py
local sounds = ArcadiaNexus.UI.Sounds.New({
    dir      = "Games\\AzerothsTinyGuardians\\assets\\sound\\",
    settings = function() return ArcadiaNexus.ATG_Settings end,
    cues = {
        eat     = { file = "atg_eat",    switch = "soundOnInteract" },
        scrub   = { file = "atg_scrub",  switch = "soundOnInteract" },   -- Abstand regelt WashGame (RUB_EVERY)
        ball    = { file = "atg_ball",   switch = "soundOnInteract" },
        joy     = { file = "atg_joy",    switch = "soundOnInteract" },
        sleep   = { file = "atg_sleep",  switch = "soundOnInteract" },
        evolve  = { file = "atg_evolve", switch = "soundOnEvolve" },
        comment = { file = "atg_chirp",  switch = "soundOnComment" },
    },
})
-- Was in den Pflege-Spielen klingt; Fehler bleiben stumm.
local GAME_SOUNDS = { food = "eat", treat = "eat", rub = "scrub", clean = "joy", hit = "ball", perfect = "joy", good = "ball" }

local function Logic() return ArcadiaNexus.ATG_Logic end
local function Renderer() return ArcadiaNexus.ATG_Renderer end
local function Settings() return ArcadiaNexus.ATG_Settings end

--- Serverzeit; das Dev-Addon verschiebt sie für seine Testkopie.
function E:Now()
    return (GetServerTime and GetServerTime()) or time()
end

function E:Day()
    return ArcadiaNexus.DayClock.DayOf(self:Now())
end

function E:PlaySoundEvent(event) sounds:Play(event) end

-- ── Buchung (Results.lua) ─────────────────────────────────────
--- Adoption als STATS, Ruhestand als WIN, Pflege als STATS mit care = 1. Jede Buchung hat eine eigene Lauf-ID und
--- steht im Spielstand, bis sie verbucht ist.
function E:RetryPending()
    local S, open = Settings(), {}
    for runId, data in pairs(S:GetPending()) do open[runId] = data end
    for runId, data in pairs(open) do
        data.processed = nil
        ArcadiaNexus.Engine:Emit("GAME_RESULT", data)
        if data.processed then S:ClearPending(runId) end
    end
    return next(S:GetPending()) == nil
end

--- petType: Art des Tiers im Ruhestand, für seine Briefe (Letters.lua).
function E:_Book(result, care, petType)
    local S = Settings()
    local clear = self:RetryPending()
    if care and not clear then return end      -- eine offene Adoption oder ein Ruhestand geht vor
    local data = {
        gameId = GAME_ID, difficulty = "default", runId = ArcadiaNexus.LocalResults:NewRun(GAME_ID), ruleVersion = 1,
        result = result, score = 0,
        stats = { adoptions = S:EnsureStats().adoptions or 0, care = care and 1 or nil },
        petType = petType,
    }
    S:SavePending(data)
    ArcadiaNexus.Engine:Emit("GAME_RESULT", data)
    if data.processed then S:ClearPending(data.runId)
    else GH_LogError("ATG", "Ergebnis nicht gebucht, wird erneut versucht") end
end

--- Pflege für die Tages-Challenge: nur buchen, solange sie ausgelost und offen ist. Sonst verdrängt die Pflege alte Belege.
function E:_BookCare(pet)
    local CM = ArcadiaNexus.ChallengeManager
    if pet.devTouched or not CM or not CM:HasOpenStat(GAME_ID, "care") then return end
    self:_Book("STATS", true)
end

--- Erfolge aus dem Bestand prüfen, ohne ein Ergebnis vorzutäuschen (PLAN_AUDIT_2026-11-22, G-15).
function E:_CheckAchievements()
    local AM = ArcadiaNexus.AchievementManager
    if not AM or not AM.HandleProgress then return end
    local ok, err = pcall(AM.HandleProgress, AM, { gameId = GAME_ID })
    if not ok then GH_LogError("ATG", "Erfolgsprüfung: " .. tostring(err)) end
end

function E:_Save()
    if self.gameState then Settings():SavePet(self.gameState) end
end

-- ── Sitzung ───────────────────────────────────────────────────
function E:StartGame()
    if self.state == "PLAYING" then return end
    local sid = ArcadiaNexus.Lifecycle:ClaimRestart(GAME_ID, self._sessionId)
    if not sid then return false end
    self._sessionId, self.state = sid, "PLAYING"
    self.unreadable = Settings():Prepare(self:Now())
    self:RetryPending()
    self:_CheckAchievements()
    _gameLoop:Start(function(dt) E:_Tick(dt) end, { stateCheck = function() return E.state == "PLAYING" end })
    local homeId = Settings():GetHomeId()
    if homeId then self:GoHome(homeId)
    elseif Settings():HasAnyPets() then self:OpenStall()
    else self:EnterAdopting() end
    return true
end

--- Beenden und Verlassen: Ein laufendes Pflege-Spiel verfällt ohne Folgen, alles andere ist schon gespeichert.
function E:SaveAndPause()
    if self.state ~= "PLAYING" then return end
    self:RetryPending()
    _gameLoop:Stop()
    self.care, self.gameState = nil, nil
    self.state, self.phase = "IDLE", "IDLE"
    if self._sessionId then
        ArcadiaNexus.Lifecycle:EndGame(GAME_ID, self._sessionId)
        self._sessionId = nil
    end
end

function E:StopGame()
    self:SaveAndPause()
    local R = Renderer()
    if R then R:EnterIdleState() end
end
E.QuitToIdle = E.StopGame

-- ── Orte ──────────────────────────────────────────────────────
--- Ist das Tier zu Hause gerade unterwegs, darf kein anderes seinen Platz nehmen, sonst ginge der Fund verloren.
--- Rückgabe: true = die Oberfläche fragt nach; nach dem Zurückrufen läuft next.
function E:_TripBlocks(petId, next)
    local S = Settings()
    local home = S:GetHomeId() ~= petId and S:GetPet(S:GetHomeId())
    if not home or not home.trip then return false end
    if ArcadiaNexus.ATG_Trips.IsBack(home, self:Now()) then
        Renderer():AskTripWaiting(home, function() E:GoHome(home.id) end)
    else
        Renderer():AskRecall(home, function()
            home.trip = nil
            S:SavePet(home)
            next()
        end)
    end
    return true
end

--- Dieses Tier nach Hause holen und pflegen.
function E:GoHome(petId)
    if self.state ~= "PLAYING" or self:_TripBlocks(petId, function() E:GoHome(petId) end) then return end
    self.care = nil
    local pet = Settings():BringHome(petId, self:Now())
    if not pet then return self:OpenStall() end
    self:_ShowHome(pet)
end

function E:_ShowHome(pet)
    self.gameState, self.phase = pet, "HOME"
    self._refresh, self._comment = 0, 4
    Renderer():ShowHome(pet)
end

function E:OpenStall()
    if self.state ~= "PLAYING" then return self:StartGame() end
    if self.phase == "GAME" then return end
    self.gameState, self.phase = nil, "STALL"
    Renderer():ShowStall()
end

--- Zurück aus Stall oder Adoption: nach Hause, sonst dorthin, wo es etwas zu tun gibt.
function E:Back()
    if self.state ~= "PLAYING" then return end
    local homeId = Settings():GetHomeId()
    if homeId then self:GoHome(homeId)
    elseif Settings():HasAnyPets() then self:OpenStall()
    else self:EnterAdopting() end
end

function E:EnterAdopting()
    if self.state ~= "PLAYING" or self.phase == "GAME" then return end
    if Settings():IsPetLimitReached() then Renderer():ShowPetLimitPopup(); return end
    if self:_TripBlocks(nil, function() E:EnterAdopting() end) then return end
    self.gameState, self.phase = nil, "ADOPTING"
    Renderer():ShowAdoption()
end

function E:AdoptPet(petType, name)
    local S = Settings()
    if self.state ~= "PLAYING" or self.phase ~= "ADOPTING" then return end
    if S:IsPetLimitReached() then Renderer():ShowPetLimitPopup(); return end
    local pet = Logic():NewPetState(petType, name, self:Now())
    if not pet then return end
    S:SavePet(pet)
    ArcadiaNexus.ATG_Trips.Record(S:Album(), pet)
    S:RecordAdoption()
    self:_Book("STATS")
    self:_CheckAchievements()
    self:GoHome(pet.id)
end

function E:ReleasePet(petId)
    if self.state ~= "PLAYING" or not petId or self.phase == "GAME" then return end
    Settings():RemovePet(petId)
    if Settings():HasAnyPets() then self:OpenStall() else self:EnterAdopting() end
end

-- ── Pflege ────────────────────────────────────────────────────
--- Pflege beginnen. Rückgabe: true, oder false und der Grund.
function E:Care(kind)
    local pet, now = self.gameState, self:Now()
    if self.state ~= "PLAYING" or self.phase ~= "HOME" or not pet then return false, "invalid" end
    local ok, reason = Logic():CanCare(pet, kind, now)
    if not ok then
        Renderer():OnCareRefused(kind, reason)
        return false, reason
    end
    local module = Logic().CARE[kind].game
    if module then
        local _, figure = ArcadiaNexus.ATG_PetData:GetPainted(pet.petType, pet.stage)
        self.care = { kind = kind, game = ArcadiaNexus[module].New(nil, figure and figure.spread), ready = READY_TIME }
        self.phase = "GAME"
        Renderer():ShowCareGame(self.care, pet)
        return true
    end
    self:_FinishCare(kind)
    return true
end

function E:CancelCare()
    if self.phase ~= "GAME" then return end
    -- Nach dem Ende ist das Ergebnis schon verbucht, „Abbrechen“ überspringt dann nur die Sterne.
    self.care = nil
    self:_ShowHome(self.gameState)
end

function E:_FinishCare(kind, stars)
    local pet = self.gameState
    local out = Logic():ApplyCare(pet, kind, stars, self:Now(), self:Day())
    self:_Save()
    self:_BookCare(pet)
    local Trips, album = ArcadiaNexus.ATG_Trips, Settings():Album()
    if out.evolved then Trips.Record(album, pet) end
    if out.careDay then out.item = Trips.GrantBond(album, pet) end
    if out.evolved == "ADULT" and not pet.devTouched then Settings():RecordAdultReached(pet) end
    if out.careDay or out.evolved == "ADULT" then self:_CheckAchievements() end
    self:PlaySoundEvent((out.evolved or out.learned) and "evolve" or kind == "sleep" and "sleep" or "joy")
    if self.phase == "GAME" then self.care.out = out
    else Renderer():OnCared(kind, pet, out) end
end

function E:Wake()
    local pet, now = self.gameState, self:Now()
    if self.phase ~= "HOME" or not pet or pet.trip or not ArcadiaNexus.ATG_Needs.SleepState(pet, now) then return end
    ArcadiaNexus.ATG_Needs.Wake(pet, now)
    self:_Save()
    Renderer():RefreshHUD(pet)
end

-- ── Ausflüge ──────────────────────────────────────────────────
--- Rückgabe: true, oder false und der Grund (Trips.CanStart).
function E:StartTrip(len)
    local pet, now, Trips = self.gameState, self:Now(), ArcadiaNexus.ATG_Trips
    if self.state ~= "PLAYING" or self.phase ~= "TRIPS" or not pet then return false, "invalid" end
    local ok, reason = Trips.CanStart(pet, len, now)
    if not ok then return false, reason end
    Trips.Start(pet, len, Settings():Album(), now)
    self:_Save()
    self:PlaySoundEvent("joy")
    self:_ShowHome(pet)
    return true
end

--- Vor der Zeit zurück: Das Tier ist sofort da, der Fund bleibt aus.
function E:RecallTrip()
    local pet = self.gameState
    if self.phase ~= "HOME" or not pet or not pet.trip then return end
    if ArcadiaNexus.ATG_Trips.IsBack(pet, self:Now()) then return self:CollectTrip() end
    pet.trip = nil
    self:_Save()
    self:_ShowHome(pet)
end

function E:CollectTrip()
    local pet = self.gameState
    if self.phase ~= "HOME" or not pet or not ArcadiaNexus.ATG_Trips.IsBack(pet, self:Now()) then return end
    local out = Settings():CollectTrip(pet)
    self:PlaySoundEvent("evolve")
    self:_ShowHome(pet)
    Renderer():OnTripBack(pet, out)
end

-- ── Ansichten über dem Zuhause ────────────────────────────────
function E:OpenTrips()
    if self.phase ~= "HOME" or not self.gameState or self.gameState.trip then return end
    self.phase = "TRIPS"
    Renderer():ShowTrips(self.gameState)
end

function E:OpenRoom()
    if self.phase ~= "HOME" or not self.gameState then return end
    self.phase = "ROOM"
    Renderer():ShowRoom()
end

--- Das Album geht auch aus dem Stall auf, wenn niemand zu Hause wohnt.
function E:OpenAlbum()
    if self.phase ~= "HOME" and self.phase ~= "STALL" then return end
    self.phase = "ALBUM"
    Renderer():ShowAlbum(self.gameState and self.gameState.petType)
end

function E:CloseView()
    if self.phase ~= "TRIPS" and self.phase ~= "ROOM" and self.phase ~= "ALBUM" then return end
    if self.gameState then self:_ShowHome(self.gameState) else self:OpenStall() end
end

-- ── Ruhestand ─────────────────────────────────────────────────
--- petId: Tier aus dem Stall; ohne Angabe das Tier zu Hause.
function E:_RetirePet(petId)
    if self.phase == "STALL" then return Settings():GetPet(petId) end
    return self.phase == "HOME" and self.gameState or nil
end

function E:CanRetire(petId)
    return Logic():CanRetire(self:_RetirePet(petId))
end

function E:Retire(petId)
    if not self:CanRetire(petId) then return end
    local pet, S = self:_RetirePet(petId), Settings()
    Logic():Retire(pet, self:Now())
    S:SavePet(pet)
    if S:GetHomeId() == pet.id then S:BringHome(nil, self:Now()) end
    -- Ein per Dev-Sprung hochgestuftes Tier bucht kein Ergebnis (PLAN_DEVMODE Schritt 7).
    if not pet.devTouched then self:_Book("WIN", nil, pet.petType) end
    self:_CheckAchievements()
    self:OpenStall()
end

-- ── Takt ──────────────────────────────────────────────────────
function E:DialogOpen()
    local UI = ArcadiaNexus.UI
    return UI ~= nil and UI.IsInputOverlayOpen ~= nil and UI.IsInputOverlayOpen()
end

function E:_Tick(dt)
    local R = Renderer()
    if self.phase == "GAME" then
        if self:DialogOpen() then R:NeutralizeInput(); return end
        local care = self.care
        if care.ready then
            care.ready = care.ready - dt
            if care.ready <= 0 then care.ready = nil end
        elseif care.done then
            care.done = care.done - dt
            if care.done <= 0 then
                local kind, out, pet = care.kind, care.out, self.gameState
                self.care = nil
                self:_ShowHome(pet)
                R:OnCared(kind, pet, out)
                return
            end
        else
            R:FeedInput(care)
            ArcadiaNexus[Logic().CARE[care.kind].game].Tick(care.game, dt)
            for _, event in ipairs(care.game.events) do
                if GAME_SOUNDS[event.type] then self:PlaySoundEvent(GAME_SOUNDS[event.type]) end
            end
            if care.game.over then
                care.done = DONE_TIME
                self:_FinishCare(care.kind, care.game.stars)
            end
        end
        R:UpdateCareGame(care, dt)
        return
    end
    if self.phase ~= "HOME" or not self.gameState then return end
    R:Animate(dt)
    self._refresh = self._refresh - dt
    if self._refresh <= 0 then
        self._refresh = REFRESH
        R:RefreshHUD(self.gameState)
    end
    if self.gameState.trip then return end
    self._comment = self._comment - dt
    if self._comment <= 0 then
        self._comment = 25 + math.random() * 25
        local mood = Logic():GetMood(self.gameState, self:Now())
        local learned = ArcadiaNexus.ATG_Trips.Tricks(self.gameState)
        if not mood and learned > 0 and math.random() < 0.5 then
            R:PlayTrick(ArcadiaNexus.ATG_Trips.TRICKS[math.random(learned)])
        else
            R:ShowComment(self.gameState, mood or "happy")
        end
    end
end

--- Dev-Stufensprung am echten Tier, setzt devTouched (Knopf im Dev-Addon).
function E:DevAdvanceStage()
    if not (ArcadiaNexus.IsDevMode and ArcadiaNexus.IsDevMode()) then return end
    if self.phase ~= "HOME" or not self.gameState then return end
    Logic():DevAdvanceStage(self.gameState)
    self:_Save()
    Renderer():ShowHome(self.gameState)
end
