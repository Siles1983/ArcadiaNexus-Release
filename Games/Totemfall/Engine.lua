local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/Totemfall/Engine.lua
-- Ablauf: IDLE → OpenMap(slot) → MAP (ohne Sitzung) → SelectLevel → RUN → RESULT → nächstes Level, nochmal oder Karte.
-- Verlassen jederzeit über SaveAndPause. Gespeichert wird immer der Stand zwischen zwei Wellen (Logic.Snapshot): Wer mitten in einer
-- Welle geht, macht vor dieser Welle weiter. Regeln stehen in Logic.lua, die Buchung in Results.lua.

local A = ArcadiaNexus
local GAME_ID = "TOTEMFALL"
local E = { state = "IDLE", speed = 1 }        -- dazu slot, save, game, runId, tested, checkpoint, result
A.TF_Engine = E

E.SPEEDS = { 1, 2 }
E.MAX_STEPS_PER_FRAME = 14
-- Zahl = SoundKit, Liste = Dateien im Wechsel (FileDataIDs aus der WoW-Dateiliste)
E.SOUNDS = {
    place = { 4553587, 4553589, 4553591, 4553593 },        -- 10.0_magic_earth_medium_stone_impact 01–04
    upgrade = 1221, won = 888, lost = 847,
    wave = { 1030922 },                                    -- fx_ih_warhorn01
    water = { 568551, 568248, 569239 },                    -- waterelementallow_impact 1–3
    zap = { 4544016, 4544018, 4544020, 4544022, 4544024, 4544026, 4544028, 4544030 },     -- 10.0_magic_lightning_cast_electriczapsizzle 01–08
    burst = { 568461, 568429, 569449 },                    -- fireballimpact a–c
    quake = { 568654, 568479, 568472 },                    -- boulderimpact 1–3
    eruption = { 569666, 569147, 568527 },                 -- shaman_lavaburstimpact 1–3
    boom = { 568024, 568305, 568120 },                     -- meteorimpactbase 1–3: große Eruption
    cast = { 568049 },                                     -- shaman_thunder: eigener Kettenblitz
    leak = { 568902, 569531, 569068 },                     -- felfireimpact 01–03
    heal = { 569570 },                                     -- heal_low_base
    roar = { 558178 },                                     -- pitlordaggro: beim Erscheinen und bei jedem Ruf
}
E.SOUND_GAP = { water = 1.5, zap = 0.3, burst = 0.25, quake = 0.8, eruption = 0.15, boom = 0.6, leak = 0.4, heal = 1.5 }     -- s (echte Zeit) bis zum nächsten
local HITS = { water = true, zap = true, burst = true, quake = true }                  -- eigener Schalter: Treffer der Totems

local loop = A.GameLoop.Create("ArcadiaNexus_TF_Loop")

local function Lg() return A.TF_Logic end
local function R() return A.TF_Renderer end
local function S() return A.TF_Settings end
local function Levels() return A.TF_Levels end
local function CPOpts() return { levelCount = Levels().COUNT, maxStars = 3 } end

local turn = {}                                -- zuletzt gespielte Datei je Ton

--- Jeder Ton höchstens einmal je SOUND_GAP, sonst wird eine volle Welle zu Lärm.
function E:_Sound(key)
    local sound, last = E.SOUNDS[key], self.soundAt[key]
    if not sound or last and self.clock - last < (E.SOUND_GAP[key] or 0.1) then return end
    if not S():Get("soundEnabled") or not S():Get(HITS[key] and "soundOnHits" or "soundOnGame") then return end
    self.soundAt[key] = self.clock
    if type(sound) == "table" then
        turn[key] = (turn[key] or 0) % #sound + 1
        PlaySoundFile(sound[turn[key]], "SFX")
    else PlaySound(sound, "SFX", false) end
end

local function SoundKey(e)
    if e.kind == "bolt" then return e.big and "cast" or "zap"
    elseif e.kind == "pulse" then return e.totem == "water" and "water" or "quake"
    elseif e.kind == "eruption" then return Lg().IsBigEruption(e) and "boom" or "eruption"
    elseif e.kind == "arrive" then return "roar" end
    return e.kind
end

local function Copy(t)
    if type(t) ~= "table" then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = Copy(v) end
    return out
end

-- ── Spielstand ───────────────────────────────────────────────
--- saveId unterscheidet einen neu angelegten Slot vom alten an derselben Stelle: Offene Ergebnisse schreiben nur in „ihren“.
local function NewSave()
    return { saveVersion = S().SAVE_VERSION, saveId = tostring(GetServerTime()) .. ":" .. tostring(math.random(1, 2147483646)),
        campaign = A.CampaignProgress.Normalize({}, CPOpts()), best = {} }
end

function E:CanContinueSave(save) return S():ValidateSave(save) end

--- Slot schreiben: Fortschritt und die laufende Partie. Ein noch unberührtes Level wird nicht aufgehoben.
function E:_Persist()
    local save, point = self.save, self.state == "RUN" and self.checkpoint or self.state == "MAP" and self.save.run or nil
    if point and point.wave == 0 and #point.totems == 0 then point = nil end
    return S():SaveSlot(self.slot, { saveVersion = save.saveVersion, saveId = save.saveId, campaign = save.campaign, best = save.best,
        run = point, runId = point and point.runId, timestamp = GetServerTime() })
end

--- Stand der Bauzeit festhalten; während einer Welle bleibt der letzte gültig.
function E:_Checkpoint()
    local point = Lg().Snapshot(self.game)
    if not point then return end
    point.runId, point.tested = self.runId, self.tested or nil
    self.checkpoint = point
    self:_Persist()
end

-- ── Karte ────────────────────────────────────────────────────
--- Kampagnenkarte eines Slots öffnen. action "new" legt ihn neu an, focus = Level, dessen Seite gezeigt wird.
function E:OpenMap(slot, action, focus)
    if self.state ~= "IDLE" or not S().ValidSlot(slot) then return false end
    self:FlushPending()
    local save
    if action == "new" then save = NewSave()
    else
        local stored = S():LoadSlot(slot)
        if not S():ValidateSave(stored) then return false end
        save = Copy(stored)
        A.CampaignProgress.Normalize(save.campaign, CPOpts())
        if save.run and not Lg().Restore(save.run) then save.run = nil end
    end
    self.state, self.slot, self.save = "MAP", slot, save
    if not self:_Persist() then
        self.state, self.slot, self.save = "IDLE", nil, nil
        return false
    end
    if R() then R():ShowMap(focus or save.run and save.run.level or save.campaign.currentLevel) end
    return true
end

function E:CloseMap()
    if self.state ~= "MAP" then return false end
    self.state, self.slot, self.save = "IDLE", nil, nil
    return true
end

--- openAll setzt nur das Dev-Addon; so begonnene gesperrte Level zählen nicht.
function E:IsUnlocked(level)
    return self.openAll == true or self.save ~= nil and A.CampaignProgress.IsLevelUnlocked(self.save.campaign, level, CPOpts())
end

--- Level auf der Karte gewählt. Liegt eine unterbrochene Partie im Slot, kommt ohne choice false und "resume" (dieses Level) oder
--- "discard" (ein anderes) zurück; der Renderer fragt dann nach. choice: "resume" oder "new".
function E:SelectLevel(level, choice)
    if self.state ~= "MAP" or not Levels().LEVELS[level] or not self:IsUnlocked(level) then return false end
    local run = self.save.run
    if run and not choice then return false, run.level == level and "resume" or "discard" end
    if choice == "resume" and run and run.level == level then
        local g = Lg().Restore(run)
        if g then return self:_Begin(g, run) end
    end
    return self:_Begin(Lg().New(level))
end

-- ── Partie ───────────────────────────────────────────────────
function E:_Begin(g, run)
    local sid = A.Lifecycle:ClaimRestart(GAME_ID, self._sessionId)
    if not sid then return false end
    loop:Stop()
    local LR = A.LocalResults
    self._sessionId, self.game, self.state, self.acc, self.result = sid, g, "RUN", 0, nil
    self.clock, self.soundAt = 0, {}
    self.runId = run and LR:CanBook(GAME_ID, run.runId) and run.runId or LR:NewRun(GAME_ID)      -- jeder Versuch ist ein eigener Lauf
    self.tested = run and run.tested == true
        or self.openAll == true and not A.CampaignProgress.IsLevelUnlocked(self.save.campaign, g.level, CPOpts())
    self.save.run, self.checkpoint = nil, nil
    self:_Checkpoint()
    if R() then R():OnRunStarted(g) end
    loop:Start(function(dt) E:_Tick(dt) end, { stateCheck = function() return E.state == "RUN" end, maxDt = 0.1 })
    return true
end

--- Dasselbe Level von vorn (in der Partie nach Rückfrage im Renderer, oder nach dem Ergebnis).
function E:Restart()
    if self.state ~= "RUN" and self.state ~= "RESULT" then return false end
    return self:_Begin(Lg().New(self.game.level))
end

function E:HasNext()
    return self.state == "RESULT" and self.game.phase == "won" and Levels().LEVELS[self.game.level + 1] ~= nil and self:IsUnlocked(self.game.level + 1)
end

function E:Next()
    if not self:HasNext() then return false end
    return self:_Begin(Lg().New(self.game.level + 1))
end

--- Die Hub-Schnittstelle startet nur über einen Slot: die Karte, ohne Angabe die des ersten.
function E:StartGame(config)
    config = type(config) == "table" and config or {}
    local slot = config.slot or 1
    if config.mode == "new" and S():LoadSlot(slot) and not config.overwrite then return false end
    if not self:OpenMap(slot, (config.mode == "new" or not S():LoadSlot(slot)) and "new" or "continue") then return false end
    local level = config.level or self.save.run and self.save.run.level or self.save.campaign.currentLevel
    if self:SelectLevel(level, config.mode == "new" and "new" or "resume") then return true end
    self:CloseMap()
    return false
end

function E:CycleSpeed()
    local at = 0
    for i, s in ipairs(E.SPEEDS) do if s == self.speed then at = i end end
    self.speed = E.SPEEDS[at % #E.SPEEDS + 1]
    return self.speed
end

--- Testhilfe benutzt: Diese Partie bucht nichts, auch nicht nach einer Unterbrechung.
function E:MarkTested()
    self.tested = true
    if self.checkpoint then
        self.checkpoint.tested = true
        self:_Persist()
    end
end

function E:CallWave()
    if self.state ~= "RUN" or self.game.phase ~= "build" then return false end
    self:_Checkpoint()
    return Lg().CallWave(self.game)
end

function E:_Tick(dt)
    local g, L = self.game, Lg()
    if not g or A.UI.IsInputOverlayOpen() then return end          -- Rückfragen halten das Spiel an
    if #g.events > 0 then self:_Checkpoint() end                   -- seit dem letzten Bild gebaut
    self.clock = self.clock + dt
    dt = dt * self.speed
    self.acc = self.acc + dt
    local steps = 0
    while self.acc >= L.DT and steps < E.MAX_STEPS_PER_FRAME and not L.IsOver(g) do
        L.Step(g)
        self.acc, steps = self.acc - L.DT, steps + 1
    end
    if steps == E.MAX_STEPS_PER_FRAME then self.acc = math.min(self.acc, L.DT) end
    local cleared = false
    for _, e in ipairs(g.events) do
        cleared = cleared or e.kind == "cleared"
        self:_Sound(SoundKey(e))
        if R() then R():OnEvent(e) end
    end
    g.events = {}
    if cleared then self:_Checkpoint() end
    if R() then R():Tick(g, L.IsOver(g) and 1 or self.acc / L.DT, dt) end
    if L.IsOver(g) then self:_Finish() end
end

-- ── Ende und Buchung ─────────────────────────────────────────
--- Ergebnisdaten. Den Fortschritt rechnet die Anzeige auf einer Kopie voraus, geschrieben wird er in ApplyBooking.
function E:_BuildResult(g)
    local CP, save, won = A.CampaignProgress, self.save, g.phase == "won"
    local after, best, improved, stars = Copy(save.campaign), Copy(save.best), true, 0
    if won then
        stars = Lg().Stars(g.portal)
        improved = select(2, CP.RecordLevel(after, g.level, stars, CPOpts()))
        best[g.level] = math.min(best[g.level] or 100, g.portal)
    end
    local clean = 0
    for _, portal in pairs(best) do if portal == 0 then clean = clean + 1 end end
    return {
        gameId = GAME_ID, runId = self.runId, ruleVersion = 1, difficulty = "campaign", result = won and "WIN" or "LOSS", score = 0,
        tf = { slot = self.slot, saveId = save.saveId, level = g.level, wave = g.wave, portal = g.portal, leaked = g.leaked,
            seconds = math.max(1, math.floor(g.t)), stars = stars, rewarded = improved },       -- Niederlagen sind immer gewertet
        stats = { kills = g.kills, eruptions = g.eruptions, chains = g.chains, boom = g.boom, cleared = won and 1 or 0,
            threeStars = stars == 3 and 1 or 0,
            totalStars = CP.TotalStars(after), clearedLevel = after.clearedLevel, cleanLevels = clean },
    }, after, best
end

--- Reihenfolge: Ergebnis sichern, Partie aus dem Slot nehmen, buchen. self.result sagt dem Renderer, was daraus wurde.
function E:_Finish()
    loop:Stop()
    local g, out = self.game, {}
    self.state, self.checkpoint, self.result = "RESULT", nil, out
    if self.tested then out.dev = true
    elseif g.phase == "lost" and not Lg().CountsAsPlayed(g.level, g.wave) then out.short = true end
    if out.dev or out.short then self:_Persist()
    else
        local data, after, best = self:_BuildResult(g)
        out.more = g.phase == "won" and data.tf.rewarded
        out.unlocked = after.currentLevel > self.save.campaign.currentLevel and after.currentLevel or nil
        if not S():SavePending(data) then GH_LogError("Totemfall", "Ergebnis konnte nicht gesichert werden") end
        self:_Persist()
        self:_Emit(data)
        out.pending, out.xp, out.gold = not data.processed, data.awardedXP, data.awardedGold
        local stored = data.processed and S():LoadSlot(self.slot)
        if stored and S():ValidateSave(stored) then self.save = Copy(stored)
        else self.save.campaign, self.save.best = after, best end
        if out.pending then self:_Persist() end                     -- Fortschritt steht schon im Slot, die Belohnung folgt
    end
    if R() then R():OnFinished(g, out) end
end

--- Buchen; gebuchte Ergebnisse verschwinden aus der Liste der offenen. Wiederholungen ohne mehr Sterne bekommen keine Belohnung,
--- zählen aber in den Summen der Bestenliste: deren Erfolge prüft der Core dann nicht von selbst.
function E:_Emit(data)
    data.processed = nil
    A.Engine:Emit("GAME_RESULT", data)
    if not data.processed then return end
    S():ClearPending(data.runId)
    if not data.tf.rewarded then
        for _, id in ipairs({ "TF_ERUPTIONS", "TF_CHAINS", "TF_BOOM", "TF_CLEAN" }) do
            A.AchievementManager:Trigger(id, { gameId = GAME_ID })
        end
    end
end

function E:FlushPending()
    local list = {}
    for _, data in pairs(S():GetPending()) do if type(data) == "table" then list[#list + 1] = data end end
    for _, data in ipairs(list) do self:_Emit(data) end
end

--- Schreibt den Fortschritt innerhalb der Buchung (Results.lua), nur in den Slot, aus dem das Ergebnis stammt.
function E.ApplyBooking(work)
    local tf = work.tf
    if work.result ~= "WIN" then return end
    local stored = S():LoadSlot(tf.slot)
    if not S():ValidateSave(stored) or stored.saveId ~= tf.saveId then return end
    A.CampaignProgress.RecordLevel(stored.campaign, tf.level, tf.stars, CPOpts())
    stored.best[tf.level] = math.min(stored.best[tf.level] or 100, tf.portal)
    S():SaveSlot(tf.slot, stored)
end

-- ── Verlassen ────────────────────────────────────────────────
--- Stand sichern und die Sitzung beenden. false, wenn das Speichern scheitert.
function E:SaveAndPause()
    if self.state == "IDLE" then return true end
    if self.state == "RUN" then
        self:_Checkpoint()
        if not self:_Persist() then return false end
    end
    loop:Stop()
    if self._sessionId then
        A.Lifecycle:EndGame(GAME_ID, self._sessionId)
        self._sessionId = nil
    end
    self.state, self.slot, self.save, self.game, self.runId, self.checkpoint, self.result, self.tested = "IDLE", nil, nil, nil, nil, nil, nil, nil
    if R() then R():EnterIdle() end
    return true
end

--- Beim Beenden geht nichts verloren.
function E:StopGame() return self:SaveAndPause() end

function E:BackToMap()
    if self.state ~= "RUN" and self.state ~= "RESULT" then return false end
    local slot = self.slot
    local focus = self:HasNext() and self.game.level + 1 or self.game.level
    if not self:SaveAndPause() then return false end
    return self:OpenMap(slot, "continue", focus)
end
