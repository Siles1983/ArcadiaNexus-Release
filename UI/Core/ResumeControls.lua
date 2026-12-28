-- ============================================================
-- ResumeControls.lua – Spiele mit einem Spielstand ohne Slot-Menü (docs/rebuild/PLAN_REMASTER_9.md, A2)
--
-- Der Hauptknopf der Steuerleiste startet sofort: ohne Stand „Spiel starten“, mit fortsetzbarem Stand „Weiterspielen“.
-- Nur dann steht rechts daneben „Neu anfangen“, mit Rückfrage. Während des Spiels ist der Hauptknopf „Beenden“.
--
-- local controls = UI.CreateResumeControls({
--     bar          = Ergebnis von UI.CreateGameControlsBar (narrow),
--     main         = Hauptknopf im mittleren Feld; seinen Klick behandelt das Spiel und ruft im Leerlauf controls:Start(),
--     width/height = Maße des zweiten Knopfs,
--     startLabel   = „Spiel starten“ in der Sprache des Spiels,
--     popupParent  = Rahmen der Rückfrage,
--     canContinue  = function() → bool,
--     resume       = function(),   -- Stand fortsetzen
--     startNew     = function(),   -- neues Spiel; überschreibt einen vorhandenen Stand
-- })
-- controls:Idle()     Leerlauf: Beschriftung nach dem Spielstand
-- controls:Running()  Spiel oder Lobby läuft
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.UI = ArcadiaNexus.UI or {}
local UI = ArcadiaNexus.UI

local function Text(key)
    local L = ArcadiaNexus.GetLocaleTable("UI") or {}
    return L[key] or key
end

function UI.CreateResumeControls(config)
    local bar, main, parent = config.bar, config.main, config.popupParent
    local api = { idle = false, asking = false }

    local restart = UI.CreateArcadiaButton(bar.frame, Text("btn_start_over"), config.width, config.height)
    restart:SetPoint("BOTTOM", bar.frame, "BOTTOM", bar.segX[3], bar.y.button)
    restart:Hide()
    api.restart = restart

    local function CloseQuestion()
        if api.asking then api.asking = false; UI.HideChoicePopup(parent) end
    end

    local function Refresh()
        local saved = config.canContinue() == true
        main:SetLabel(saved and Text("popup_resume") or config.startLabel)
        restart:SetShown(saved)
    end

    function api:Idle()
        CloseQuestion()
        self.idle = true
        Refresh()
    end

    function api:Running()
        CloseQuestion()
        self.idle = false
        main:SetLabel(Text("btn_exit"))
        restart:Hide()
    end

    function api:Start()
        CloseQuestion()
        if config.canContinue() then config.resume() else config.startNew() end
    end

    restart:SetScript("OnClick", function()
        if not api.idle or api.asking then return end
        api.asking = true
        UI.ShowChoicePopup({
            parent = parent, title = Text("confirm_start_over"), body = Text("confirm_start_over_body"),
            buttons = {
                { label = Text("btn_start_over"), onClick = function()
                    if not api.asking then return end
                    CloseQuestion()
                    if api.idle then config.startNew() end
                end },
                { label = Text("btn_no"), onClick = CloseQuestion },
            },
        })
    end)

    -- Verlassen schließt die Frage; beim Zurückkommen gilt der Stand von jetzt.
    bar.frame:HookScript("OnHide", CloseQuestion)
    bar.frame:HookScript("OnShow", function() if api.idle then Refresh() end end)
    return api
end
