--[[
    ArcadiaNexus – Core/MailManager.lua
    Arcadia-Postfach: Registry der Absender und Briefe, Zustellregeln (docs/GDD/Arcadia Postfach/, §5 bis §10).

    Verantwortlichkeiten:
      - nimmt Absender mit ihren Briefen an und prüft die Angaben
      - stellt höchstens einen Brief pro Realm-Tag zu: Zeitbedingungen beim Öffnen des Hubs (einmal je Tag),
        Ereignisse hinter der abgeschlossenen Buchung. Keine Timer. Ein Fehler hier kostet nie ein Ergebnis.
      - schreibt ausschließlich über MailStore; gespeichert werden IDs, nie Texte
    Briefe geben kein Gold, keine XP und schalten nichts frei.

    MM.available: Freigegeben für 1.3.2 (Siles, 2026-12-30). Der eine Schalter: bei false entsteht kein Brief, nichts wird gespeichert
    und nichts ist zu sehen (UI.MailVisible).

    Absender (Games/<Spiel>/Letters.lua → ArcadiaNexus.RegisterMailSender{ … }):
      id        = "GALLYWIX"                      bleibt für immer gleich
      name_en (Pflicht), name_de
      games     = { "SPIEL", … }                  inaktiv ist er erst, wenn alle ruhen
      avatars   = { idle = Bildpfad, … }          `idle` ist Pflicht
      box       = { b, h, links, oben, rechts, unten }        Bildmaße und Ausschnitt für das Porträt (quadratisch); optional
      boxes     = { cheer = { … } }               abweichender Ausschnitt einzelner Bilder; optional
      sign_en, sign_de                            Unterschrift; optional
      idleDays  = 14, stepDays = 7                Ruhe bis zum ersten Brief | Mindestabstand seiner Briefe
      series    = true                            Inaktivitätsbriefe in fester Reihenfolge (sonst der am längsten ungenutzte)
      idleMax   = 2                               ohne series: höchstens so viele je Ruhezeit
      letters   = { brief, … }

    Brief:
      id        = "GWX_M_IDLE_1"                  bleibt für immer gleich, der Text bleibt im Addon
      kind      = "welcome" | "idle" | "jealous" | "return" | "event" | "story"
      subject_en, text_en (Pflicht), subject_de, text_de      {game} = Name des Spiels bei Eifersucht
      avatar    = Schlüssel aus avatars (sonst idle)
      stamps    = { { id, label_en, label_de }, … }           höchstens zwei Antwortstempel
      variants  = { [stempel-id] = { text_en, text_de } }     Text je nach Antwort auf den vorigen Brief dieses Absenders
      forms     = { [form] = { text_en, text_de } }           Text je nach Gestalt (siehe form); optional
      play      = Spiel-ID                                    optional: Knopf zum Spielstart
      once      = true | cooldownDays = 30                    event und story: genau eines davon
      jealous:  rival = Spiel-ID (fehlt: allgemeiner Text), after = 1   nach so vielen Inaktivitätsbriefen, einmal je Ruhezeit
      return:   after = 3                                     nach mindestens so vielen Inaktivitätsbriefen
      event:    game = Spiel-ID, when = function(ergebnis) → true
                waitDays = 7                                  so lange wartet er auf eine freie Zustellung (sonst verfällt er)
                form = function(ergebnis) → "drache"          Gestalt des Absenders, z. B. welches Tier schreibt. Sie bleibt beim Brief,
                                                              Bild ist avatars[form]; eigene Briefe mit needs übernehmen sie
      story:    needs = Brief-ID, delayDays = 3               frühestens so lange nach diesem Brief
                idle = true                                   nur, wenn auch die Ruhezeit erreicht ist

    API:
      MM:RegisterSender(absender)   → Anzahl angenommener Briefe
      MM:GetSenders()               → Absender in Reihenfolge der Anmeldung
      MM:GetLetter(id)              → brief | nil (mit Feld sender)
      MM:OnHubOpened()              → zugestellter Brief | nil
      MM:List()                     → Einträge mit bekanntem Brief, neueste zuerst
      MM:CountUnread()              → Zahl für den Reiter
      MM:GetTexts(eintrag)          → betreff, text, unterschrift | nil
      MM:GetAvatar(eintrag|absender) → bildpfad, ausschnitt | nil
      MM:GetAnnouncer()             → Figur für „Was gibt's Neues?“ oder nil
      MM:GetSenderName(absender) / MM:GetStampLabel(stempel)
      MM:MarkRead(eintrag) / MM:MarkAllRead() / MM:SetPinned(eintrag, bool) → true, wenn etwas geändert wurde
      MM:Delete(eintrag)            → true; endgültig, auch angeheftet. Nachfragen muss die Oberfläche
      MM:Answer(eintrag, stempel-id) → true
      MM:IsEnabled() / MM:SetEnabled(bool) / MM:IsMuted(absender-id) / MM:SetMuted(absender-id, bool)
    Ereignis: MAIL_CHANGED
]]

local ArcadiaNexus = _G.ArcadiaNexus
local MM = { available = true }
ArcadiaNexus.MailManager = MM

local DAY = 86400
local RIVAL_DAYS = 7        -- so frisch muss das andere Spiel für Eifersucht sein
local RETURN_DAYS = 14      -- so lange wartet ein Rückkehrbrief auf eine freie Zustellung
local MAX_STAMPS = 2
local KINDS = { welcome = 1, ["return"] = 2, event = 3, idle = 4, jealous = 4, story = 5 } -- Rang der Zustellung

local senders, senderById, letterById = {}, {}, {}

function MM.Now() return GetServerTime and GetServerTime() or 0 end

local function Store() return ArcadiaNexus.MailStore end
local function Changed() ArcadiaNexus.Engine:Emit("MAIL_CHANGED") end

-- ============================================================
-- Anmeldung
-- ============================================================

local function Text(v) return type(v) == "string" and v ~= "" end
local function Count(v) return type(v) == "number" and v >= 1 and v % 1 == 0 and v < math.huge end
local function Optional(v, check) return v == nil or check(v) end
local function Id(v) return type(v) == "string" and #v <= 64 and v:match("^[A-Z0-9_]+$") ~= nil end

local function CheckBox(box)
    if type(box) ~= "table" or #box ~= 6 then return false end
    for i = 1, 6 do if type(box[i]) ~= "number" then return false end end
    return box[3] >= 0 and box[4] >= 0 and box[3] < box[5] and box[4] < box[6] and box[5] <= box[1] and box[6] <= box[2]
end

local function CheckStamps(stamps)
    if type(stamps) ~= "table" or #stamps < 1 or #stamps > MAX_STAMPS then return false end
    local seen = {}
    for _, stamp in ipairs(stamps) do
        if type(stamp) ~= "table" or not Text(stamp.id) or not Text(stamp.label_en) or seen[stamp.id] then return false end
        seen[stamp.id] = true
    end
    return true
end

local function CheckLetter(sender, letter)
    if type(letter) ~= "table" then return "keine Tabelle" end
    if not Id(letter.id) then return "id ungültig" end
    if letterById[letter.id] then return "id schon vergeben" end
    if not KINDS[letter.kind] then return "kind ungültig" end
    if not Text(letter.subject_en) or not Text(letter.text_en) then return "englischer Text fehlt" end
    if letter.avatar ~= nil and not Text(sender.avatars[letter.avatar]) then return "avatar unbekannt" end
    if letter.stamps ~= nil and not CheckStamps(letter.stamps) then return "stamps ungültig" end
    if letter.variants ~= nil then
        if type(letter.variants) ~= "table" then return "variants ungültig" end
        for id, v in pairs(letter.variants) do
            if not Text(id) or type(v) ~= "table" or not Text(v.text_en) then return "variants ungültig" end
        end
    end
    if letter.forms ~= nil then
        if type(letter.forms) ~= "table" then return "forms ungültig" end
        for id, v in pairs(letter.forms) do
            if not Text(id) or type(v) ~= "table" or not Text(v.text_en) then return "forms ungültig" end
        end
    end
    if not Optional(letter.waitDays, Count) then return "waitDays ungültig" end
    if letter.form ~= nil and type(letter.form) ~= "function" then return "form ungültig" end
    if not Optional(letter.play, Text) then return "play ungültig" end
    if not Optional(letter.after, Count) then return "after ungültig" end
    if letter.kind == "event" or letter.kind == "story" then
        if (letter.once == true) == Count(letter.cooldownDays) then return "once oder cooldownDays fehlt" end
    end
    if letter.kind == "event" and not (Text(letter.game) and type(letter.when) == "function") then return "game oder when fehlt" end
    if letter.kind == "jealous" and not Optional(letter.rival, Text) then return "rival ungültig" end
    if letter.kind == "story" and not (Optional(letter.needs, Id) and Optional(letter.delayDays, Count)) then
        return "needs oder delayDays ungültig"
    end
    return nil
end

local function CheckSender(sender)
    if type(sender) ~= "table" or not Id(sender.id) then return "id ungültig" end
    if senderById[sender.id] then return "id schon vergeben" end
    if not Text(sender.name_en) then return "name_en fehlt" end
    if type(sender.games) ~= "table" or #sender.games == 0 then return "games fehlt" end
    for _, id in ipairs(sender.games) do if not Text(id) then return "games ungültig" end end
    if type(sender.avatars) ~= "table" or not Text(sender.avatars.idle) then return "avatars.idle fehlt" end
    if not Optional(sender.box, CheckBox) then return "box ungültig" end
    for key, box in pairs(sender.boxes or {}) do
        if not sender.avatars[key] or not CheckBox(box) then return "boxes ungültig" end
    end
    local a = sender.announcer
    if a ~= nil then
        if type(a) ~= "table" or type(a.avatars) ~= "table" or not CheckBox(a.box) or type(a.lines_en) ~= "table" or #a.lines_en == 0
            or a.lines_de and #a.lines_de ~= #a.lines_en or #a.avatars == 0 then
            return "announcer ungültig"
        end
        for _, key in ipairs(a.avatars) do if not Text(sender.avatars[key]) then return "announcer ungültig" end end
    end
    if not Count(sender.idleDays) or not Count(sender.stepDays) then return "idleDays oder stepDays ungültig" end
    if not Optional(sender.idleMax, Count) then return "idleMax ungültig" end
    if type(sender.letters) ~= "table" then return "letters fehlt" end
    return nil
end

--- Ungültige Briefe werden gemeldet und übergangen, die übrigen gelten.
function MM:RegisterSender(sender)
    local why = CheckSender(sender)
    if why then
        GH_LogError("MailManager", "Absender " .. tostring(type(sender) == "table" and sender.id) .. ": " .. why)
        return 0
    end
    local valid = {}
    for _, letter in ipairs(sender.letters) do
        why = CheckLetter(sender, letter)
        if why then
            GH_LogError("MailManager", sender.id .. " " .. tostring(type(letter) == "table" and letter.id) .. ": " .. why)
        else
            letter.sender = sender
            letterById[letter.id] = letter
            valid[#valid + 1] = letter
        end
    end
    sender.letters, sender.order = valid, #senders + 1
    senders[#senders + 1], senderById[sender.id] = sender, sender
    return #valid
end

function MM:GetSenders() return senders end
function MM:GetLetter(id) return letterById[id] end

-- ============================================================
-- Einstellungen (accountweit)
-- ============================================================

function MM:IsEnabled() return Store().GetSettings().off ~= true end
function MM:IsMuted(senderId) return Store().GetSettings().muted[senderId] == true end

--- Nach dem Einschalten zählen alle Fristen neu (since), nichts wird nachgeliefert.
function MM:SetEnabled(on)
    if self:IsEnabled() == (on == true) then return end
    Store().SetEnabled(on == true, self.Now())
    Changed()
end

function MM:SetMuted(senderId, muted)
    if not senderById[senderId] or self:IsMuted(senderId) == (muted == true) then return end
    Store().SetMuted(senderId, muted == true, self.Now())
    Changed()
end

-- ============================================================
-- Zustellung
-- ============================================================

--- Zeitpunkt des letzten Starts eines seiner Spiele, nil = nie gespielt.
local function LastPlayed(sender)
    local last
    for _, id in ipairs(sender.games) do
        local t = ArcadiaNexus.LastPlayedStore.Get(id)
        if t and (not last or t > last) then last = t end
    end
    return last
end

local function AllHidden(sender)
    for _, id in ipairs(sender.games) do
        if not ArcadiaNexus.HiddenGamesStore.IsHidden(id) then return false end
    end
    return true
end

local function HasUnread(senderId)
    for _, entry in ipairs(Store().GetInbox()) do
        local letter = letterById[entry.id]
        if not entry.read and letter and letter.sender.id == senderId then return true end
    end
    return false
end

--- Stand des Absenders; ein Spielstart seit dem letzten Blick beendet die Ruhezeit und setzt die Folge zurück.
local function Sync(sender, played)
    local st = Store().GetSender(sender.id)
    if not played or st.base == played then return st end
    if st.base and played > st.base then
        if st.idle > 0 then st.back, st.backAt = st.idle, played end
        st.idle, st.used, st.jealous = 0, {}, false
    end
    st.base = played
    Store().SetSender(sender.id, st)
    return st
end

--- Zählt ab dem spätesten Zeitpunkt: letzter Spielstart, Einschalten des Postfachs, Einschalten des Absenders.
local function Since(sender)
    local s = Store().GetSettings()
    return math.max(s.since, s.mutedSince[sender.id] or 0)
end

--- Zuletzt gespieltes fremdes Spiel der letzten Tage.
local function FindRival(sender, now)
    local own = {}
    for _, id in ipairs(sender.games) do own[id] = true end
    for _, id in ipairs(ArcadiaNexus.RecentGamesStore.GetList()) do
        local t = ArcadiaNexus.LastPlayedStore.Get(id)
        if not own[id] and t and now - t < RIVAL_DAYS * DAY and ArcadiaNexus.GameRegistry.GetById(id) then return id end
    end
    return nil
end

local function Letters(sender, kind)
    local out = {}
    for _, letter in ipairs(sender.letters) do if letter.kind == kind then out[#out + 1] = letter end end
    return out
end

local function PickJealous(sender, st, now)
    if st.jealous then return nil end
    local rival = FindRival(sender, now)
    if not rival then return nil end
    local general
    for _, letter in ipairs(Letters(sender, "jealous")) do
        if st.idle >= (letter.after or 1) then
            if letter.rival == rival then return letter, rival end
            if not letter.rival then general = general or letter end
        end
    end
    return general, rival
end

local function PickIdle(sender, st)
    local list, sent = Letters(sender, "idle"), Store().Get().sent
    if sender.series then return list[st.idle + 1] end
    if st.idle >= (sender.idleMax or 2) then return nil end
    local best
    for _, letter in ipairs(list) do
        if not st.used[letter.id] and (not best or (sent[letter.id] or 0) < (sent[best.id] or 0)) then best = letter end
    end
    return best
end

--- once / cooldownDays
local function IsFresh(letter, now)
    local last = Store().Get().sent[letter.id]
    return not last or letter.cooldownDays ~= nil and now - last >= letter.cooldownDays * DAY
end

local function PickStory(sender, isIdle, now)
    for _, letter in ipairs(Letters(sender, "story")) do
        local ready = IsFresh(letter, now) and (not letter.idle or isIdle)
        if ready and letter.needs then
            local needed, own = letterById[letter.needs], Store().Get().sent[letter.id]
            local at = Store().Get().sent[letter.needs]
            -- Die Antwort gehört zu genau einem Brief: nur, wenn er nach der letzten Antwort kam. Beide Absender müssen schreiben dürfen.
            ready = needed ~= nil and at ~= nil and (not own or at > own) and not MM:IsMuted(needed.sender.id)
                and now - math.max(at, Since(sender), Since(needed.sender)) >= (letter.delayDays or 3) * DAY
        end
        if ready then return letter end
    end
    return nil
end

--- Ereignisbrief, der auf eine freie Zustellung wartet; abgelaufen, gesperrt oder unbekannt wird er vergessen.
local function PickWaiting(sender, st, now)
    if not st.wait then return nil end
    local letter = letterById[st.wait.id]
    if letter and letter.sender == sender and letter.waitDays and IsFresh(letter, now)
        and now - st.wait.t < letter.waitDays * DAY and st.wait.t >= Since(sender) then return letter end
    st.wait = nil
    Store().SetSender(sender.id, st)
    return nil
end

--- Nächster Brief dieses Absenders beim Öffnen des Hubs: brief, rivale
local function Pick(sender, now)
    local played = LastPlayed(sender)
    local st = Sync(sender, played)
    if MM:IsMuted(sender.id) or HasUnread(sender.id) then return nil end
    local welcome = Letters(sender, "welcome")[1]
    if welcome and not Store().Get().sent[welcome.id] then return welcome end
    if not played then return nil end

    if st.back > 0 then
        if now - st.backAt < RETURN_DAYS * DAY and st.backAt >= Since(sender) then
            for _, letter in ipairs(Letters(sender, "return")) do
                if st.back >= (letter.after or 3) then return letter end
            end
        end
        st.back = 0
        Store().SetSender(sender.id, st)
    end

    local waiting = PickWaiting(sender, st, now)
    if waiting then return waiting end

    if now - st.last < sender.stepDays * DAY then return nil end
    local isIdle = now - math.max(played, Since(sender)) >= sender.idleDays * DAY and not AllHidden(sender)
    if isIdle then
        local letter, rival = PickJealous(sender, st, now)
        if letter then return letter, rival end
        letter = PickIdle(sender, st)
        if letter then return letter end
    end
    return PickStory(sender, isIdle, now)
end

local function Today() return ArcadiaNexus.DayClock.DayOf(MM.Now()) end

--- Ist heute noch Platz? Lag die Uhr einmal in der Zukunft, sperrt das nur den heutigen Tag.
local function DayIsFree(field, today)
    local last = Store().Get()[field]
    if last and last > today then
        Store().SetDay(field, today)
        return false
    end
    return last ~= today
end

local function Deliver(letter, now, rival, form)
    local id = letter.sender.id
    local st = Store().GetSender(id)
    if st.wait and st.wait.id == letter.id then
        form = form or st.wait.form
        st.wait = nil
    end
    form = form or letter.needs and st.forms[letter.needs] or nil
    st.forms[letter.id] = form
    local entry = { id = letter.id, t = now, read = false, game = rival, f = form,
        v = st.answer and letter.variants and letter.variants[st.answer] and st.answer or nil }
    st.last, st.answer = now, nil
    if letter.kind == "idle" then st.idle, st.used[letter.id] = st.idle + 1, true end
    if letter.kind == "jealous" then st.jealous = true end
    if letter.kind == "return" then st.back = 0 end
    Store().SetSender(id, st)
    Store().Add(entry)
    Store().SetDay("day", Today())
    Changed()
    return entry
end

local function CanDeliver()
    return MM._ready and MM.available and MM:IsEnabled() and not ArcadiaNexus.ResultTransaction:IsOpen()
end

--- Zeitbedingungen: einmal je Realm-Tag.
function MM:OnHubOpened()
    if not CanDeliver() then return nil end
    local now, today = self.Now(), Today()
    if not today or not DayIsFree("checked", today) then return nil end
    Store().SetDay("checked", today)
    local free = DayIsFree("day", today)
    local best, bestRival
    for _, sender in ipairs(senders) do
        local ok, letter, rival = pcall(Pick, sender, now)
        if not ok then
            ArcadiaNexus.ReportError("Postfach " .. sender.id, letter)
        elseif letter then
            local a, b = KINDS[letter.kind], best and KINDS[best.kind]
            local better = not best or a < b
                or a == b and Store().GetSender(sender.id).last < Store().GetSender(best.sender.id).last
            if better then best, bestRival = letter, rival end
        end
    end
    return best and free and Deliver(best, now, bestRival) or nil
end

local function FormOf(letter, data)
    if not letter.form then return nil end
    local ok, form = pcall(letter.form, data)
    if not ok then ArcadiaNexus.ReportError("Postfach " .. letter.id, form) end
    return ok and Text(form) and form or nil
end

--- Ereignisse: hinter der Buchung. Passt der Brief heute nicht, verfällt er, außer er darf warten (waitDays).
function MM:OnResult(data)
    if type(data) ~= "table" or data.processed ~= true or not CanDeliver() then return nil end
    local now, today = self.Now(), Today()
    if not today then return nil end
    local free = DayIsFree("day", today)
    for _, sender in ipairs(senders) do
        if not self:IsMuted(sender.id) then
            for _, letter in ipairs(Letters(sender, "event")) do
                if letter.game == data.gameId and (free or letter.waitDays) and IsFresh(letter, now) then
                    local fits = free and not HasUnread(sender.id)
                    if fits or letter.waitDays then
                        local ok, hit = pcall(letter.when, data)
                        if not ok then ArcadiaNexus.ReportError("Postfach " .. letter.id, hit)
                        elseif hit == true and fits then return Deliver(letter, now, nil, FormOf(letter, data))
                        elseif hit == true then
                            local st = Store().GetSender(sender.id)
                            st.wait = { id = letter.id, t = now, form = FormOf(letter, data) }
                            Store().SetSender(sender.id, st)
                        end
                    end
                end
            end
        end
    end
    return nil
end

-- ============================================================
-- Lesen
-- ============================================================

function MM:List()
    local out, inbox = {}, Store().GetInbox()
    for i = #inbox, 1, -1 do
        if letterById[inbox[i].id] then out[#out + 1] = inbox[i] end
    end
    return out
end

function MM:CountUnread()
    if not self.available or not self:IsEnabled() then return 0 end
    local n = 0
    for _, entry in ipairs(self:List()) do if not entry.read then n = n + 1 end end
    return n
end

local function Localized(t, field)
    return ArcadiaNexus.ActiveLocale == "deDE" and t[field .. "_de"] or t[field .. "_en"]
end

function MM:GetTexts(entry)
    local letter = letterById[entry.id]
    if not letter then return nil end
    local variant = entry.v and letter.variants and letter.variants[entry.v]
        or entry.f and letter.forms and letter.forms[entry.f]
    local info = entry.game and ArcadiaNexus.GameRegistry.GetById(entry.game)
    local game = info and info.label or "Arcadia"
    local function Fill(text) return (text:gsub("{game}", function() return game end)) end
    return Fill(Localized(letter, "subject")), Fill(Localized(variant or letter, "text")), Localized(letter.sender, "sign")
end

function MM:GetSenderName(sender) return Localized(sender, "name") end
function MM:GetStampLabel(stamp) return Localized(stamp, "label") end

--- Wer verkündet Neuigkeiten des Addons? Der erste Absender mit announcer = { avatars = { Schlüssel aus avatars, … },
--- box, lines_de, lines_en }. Rückgabe: { textures, box, lines } oder nil. Gilt auch, wenn das Postfach aus ist.
function MM:GetAnnouncer()
    for _, sender in ipairs(senders) do
        local a = sender.announcer
        if a then
            local textures = {}
            for i, key in ipairs(a.avatars) do textures[i] = sender.avatars[key] end
            return { textures = textures, box = a.box, lines = Localized(a, "lines") }
        end
    end
    return nil
end

--- Porträt eines Briefs oder, für die Einstellungen, eines Absenders.
function MM:GetAvatar(of)
    local letter = letterById[of.id]
    local sender = letter and letter.sender or of
    local key = letter and (of.f and sender.avatars[of.f] and of.f or letter.avatar) or "idle"
    return sender.avatars[key], sender.boxes and sender.boxes[key] or sender.box
end

function MM:MarkRead(entry)
    if not Store().MarkRead(entry) then return false end
    Changed()
    return true
end

function MM:MarkAllRead()
    local any = false
    for _, entry in ipairs(self:List()) do any = Store().MarkRead(entry) or any end
    if any then Changed() end
    return any
end

function MM:SetPinned(entry, pinned)
    if not Store().SetPinned(entry, pinned == true) then return false end
    Changed()
    return true
end

function MM:Delete(entry)
    if not Store().Remove(entry) then return false end
    Changed()
    return true
end

--- Eine Antwort je Brief. Sie färbt nur den nächsten Brief, darum zählt sie nur auf den letzten dieses Absenders.
function MM:Answer(entry, stampId)
    local letter = letterById[entry.id]
    local known = false
    for _, stamp in ipairs(letter and letter.stamps or {}) do known = known or stamp.id == stampId end
    if not known or not Store().SetAnswer(entry, stampId) then return false end
    local st = Store().GetSender(letter.sender.id)
    if st.last == entry.t then
        st.answer = stampId
        Store().SetSender(letter.sender.id, st)
    end
    Changed()
    return true
end

--- Startet nach dem GameResultProcessor: Dessen Empfänger für GAME_RESULT läuft dann vor diesem.
function MM:Init()
    if self._ready then return end
    self._ready = true
    ArcadiaNexus.Engine:On("GAME_RESULT", function(data) MM:OnResult(data) end)
end
