local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/Solitaire/Letters.lua
-- Briefe des alten Tuskarr aus Solitaire im Arcadia-Postfach (docs/GDD/Arcadia Postfach/, §5 und §6).
-- Kurze Sätze, nichts bringt ihn aus der Ruhe.
-- Felder und Regeln: Kopf von Core/MailManager.lua. Brief-IDs bleiben für immer gleich.

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\Solitaire\\assets\\"
local GAME_ID = "SOLITAIRE"

ArcadiaNexus.RegisterMailSender({
    id = "TUSKARR",
    name_de = "Der alte Tuskarr", name_en = "The Old Tuskarr",
    games = { GAME_ID },
    avatars = { idle = ASSET .. "sol_tuskarr_watch", smile = ASSET .. "sol_tuskarr_smile", clap = ASSET .. "sol_tuskarr_clap" },
    box = { 256, 368, 28, 38, 228, 238 },
    boxes = { clap = { 256, 368, 28, 54, 228, 254 } },
    sign_de = "Der Alte aus der Hütte", sign_en = "The old one from the hut",
    idleDays = 25, stepDays = 14,
    letters = {
        {
            id = "TSK_M_GREEN", kind = "story", needs = "GWX_M_RIVAL_SOLITAIRE", delayDays = 3, cooldownDays = 60, avatar = "smile",
            subject_de = "Post von einem Grünen",
            text_de = "Ein kleiner Grüner mit Hut hat mir geschrieben. Drei Seiten, nur Großbuchstaben. Es ging um dich. Habe damit den Ofen angemacht. "
                .. "Brannte gut.",
            subject_en = "Mail from a green fellow",
            text_en = "A small green fellow with a hat wrote to me. Three pages, all in capitals. It was about you. Lit the stove with it. Burned well.",
        },
        {
            id = "TSK_M_IDLE_1", kind = "idle", play = GAME_ID,
            subject_de = "Neuigkeiten",
            text_de = "Schnee. Gestern auch. Morgen wohl wieder. Sonst nichts Neues.",
            subject_en = "News",
            text_en = "Snow. Yesterday, too. Tomorrow again, I suppose. No other news.",
            stamps = {
                { id = "snow", label_de = "Hier auch Schnee", label_en = "Snow here, too" },
                { id = "sun", label_de = "Hier scheint die Sonne", label_en = "Sunny over here" },
            },
        },
        {
            id = "TSK_M_IDLE_2", kind = "idle", play = GAME_ID,
            subject_de = "Eine Karte fehlte",
            text_de = "Die Herz Sieben war weg. Habe zwei Tage gesucht. Sie steckte hinter meinem Stoßzahn. War ein ruhiges Wochenende.",
            subject_en = "A card was missing",
            text_en = "The seven of hearts was gone. Searched for two days. It was stuck behind my tusk. Was a quiet weekend.",
            variants = {
                snow = {
                    text_de = "Bei dir liegt auch Schnee, hast du gestempelt. Gut. Dann muss ich nichts erklären.",
                    text_en = "You have snow as well, you stamped. Good. Then I need not explain anything.",
                },
                sun = {
                    text_de = "Sonne. Habe davon gehört. Klingt anstrengend.",
                    text_en = "Sun. Heard of it. Sounds exhausting.",
                },
            },
        },
        {
            id = "TSK_M_WIN", kind = "event", game = GAME_ID, cooldownDays = 45, avatar = "clap", play = GAME_ID,
            when = function(data) return data.result == "WIN" end,
            subject_de = "Gesehen",
            text_de = "Alle Karten liegen richtig. Ich habe genickt. Du hast es wegen der Kapuze nicht gesehen. War aber ein großes Nicken.",
            subject_en = "Seen",
            text_en = "All cards in their place. I nodded. You did not see it because of the hood. But it was a big nod.",
        },
    },
})
