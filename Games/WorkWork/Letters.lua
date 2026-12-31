local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/WorkWork/Letters.lua
-- Briefe von Grumm und Flitz im Arcadia-Postfach (docs/GDD/Arcadia Postfach/, §5 und §6).
-- Felder und Regeln: Kopf von Core/MailManager.lua. Brief-IDs bleiben für immer gleich.

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\WorkWork\\assets\\"
local GAME_ID = "WORKWORK"

ArcadiaNexus.RegisterMailSender({
    id = "GRUMM",
    name_de = "Grumm", name_en = "Grumm",
    games = { GAME_ID },
    avatars = { idle = ASSET .. "ww_trophy_peon", cheer = ASSET .. "ww_trophy_peon_cheer" },
    box = { 256, 256, 78, 38, 178, 138 },
    boxes = { cheer = { 256, 256, 65, 62, 155, 152 } },
    sign_de = "Grumm (hat selbst geschrieben)", sign_en = "Grumm (wrote this himself)",
    idleDays = 14, stepDays = 10,
    letters = {
        {
            id = "GRM_M_IDLE_1", kind = "idle", play = GAME_ID,
            subject_de = "Arbeit?",
            text_de = "Grumm hat Hammer poliert. Schon siebenmal. Wann wieder Arbeit?",
            subject_en = "Work?",
            text_en = "Grumm polished hammer. Seven times already. When work again?",
            stamps = {
                { id = "soon", label_de = "Bald!", label_en = "Soon!" },
                { id = "rest", label_de = "Grumm hat frei", label_en = "Take a day off" },
            },
        },
        {
            id = "GRM_M_IDLE_2", kind = "idle", play = GAME_ID,
            subject_de = "Amboss traurig",
            text_de = "Amboss sagt nichts mehr. Hat vorher auch nichts gesagt. Aber jetzt klingt es trauriger.",
            subject_en = "Anvil sad",
            text_en = "Anvil says nothing anymore. Said nothing before, too. But now it sounds sadder.",
            variants = {
                soon = {
                    text_de = "Du hast gestempelt: Bald! Grumm steht seitdem an der Tür. Grumm weiß nicht, wie lang bald ist. Tür weiß es auch nicht.",
                    text_en = "You stamped: Soon! Grumm has been standing at the door since. Grumm does not know how long soon is. Door does not know either.",
                },
                rest = {
                    text_de = "Grumm hatte frei. Grumm hat in freier Zeit Regal gebaut. Und Hocker. Und noch einen Amboss. Frei ist anstrengend.",
                    text_en = "Grumm had day off. Grumm built shelf on day off. And stool. And another anvil. Day off is hard work.",
                },
            },
        },
        {
            id = "GRM_M_IDLE_3", kind = "idle", play = GAME_ID,
            subject_de = "Grumm hat Idee",
            text_de = "Grumm hatte heute Idee. Erste Idee! War sehr gut. Dann kam Mittagessen. Jetzt ist Idee weg. Suppe auch.",
            subject_en = "Grumm has idea",
            text_en = "Grumm had idea today. First idea! Was very good. Then came lunch. Now idea is gone. Soup too.",
        },
        {
            id = "GRM_M_RETURN", kind = "return", after = 2, avatar = "cheer", play = GAME_ID,
            subject_de = "ARBEIT!",
            text_de = "Du bist wieder da! Grumm hat vor Freude auf Daumen gehauen. Beide. War es wert.",
            subject_en = "WORK!",
            text_en = "You are back! Grumm so happy, Grumm hit own thumb. Both thumbs. Was worth it.",
        },
        {
            id = "GRM_M_BUSY", kind = "event", game = GAME_ID, cooldownDays = 30, avatar = "cheer", play = GAME_ID,
            when = function(data) return data.stats.strikes >= 1000 end,
            subject_de = "Grumm hat gezählt",
            text_de = "Heute sehr viele Schläge. Grumm hat mitgezählt: eins, zwei, viele. Neuer Rekord! Letztes Mal war auch viele.",
            subject_en = "Grumm was counting",
            text_en = "Very many strikes today. Grumm counted: one, two, many. New record! Last time was also many.",
        },
        -- Irrläufer: Gallywix' geschäftliche Rückfrage ist bei Grumm gelandet. Flitz entschuldigt sich danach.
        {
            id = "GRM_M_STRAY", kind = "story", needs = "GWX_M_IDLE_3", delayDays = 3, cooldownDays = 60,
            subject_de = "Ist das deins?",
            text_de = "Brief lag bei Grumm. Von Mann mit Hut. Mann will Zinsen. Grumm nicht wissen, was Zinsen. Klingt lecker. Hat Brief probiert. War nicht lecker.",
            subject_en = "Is this yours?",
            text_en = "Letter came to Grumm. From man with hat. Man wants interest. Grumm not know what interest is. Sounds tasty. Grumm tried letter. Was not tasty.",
        },
    },
})

ArcadiaNexus.RegisterMailSender({
    id = "FLITZ",
    name_de = "Flitz", name_en = "Flitz",
    games = { GAME_ID },
    avatars = { idle = ASSET .. "ww_trophy_courier", cheer = ASSET .. "ww_trophy_courier_cheer" },
    box = { 256, 256, 88, 78, 192, 182 },
    boxes = { cheer = { 256, 256, 92, 78, 200, 186 } },
    sign_de = "Flitz, Kurier von Knirschzahn & Söhne", sign_en = "Flitz, courier of Gnashtooth & Sons",
    idleDays = 21, stepDays = 14,
    -- Verkündet die Updates im Fenster „Was gibt's Neues?“ (Siles, 2026-12-30)
    announcer = {
        avatars = { "cheer", "idle" }, box = { 256, 256, 64, 72, 208, 252 },
        lines_de = {
            "Eilpost! Frisch aus der Druckerei, die Tinte ist noch feucht.",
            "Ich bin den ganzen Weg gerannt. Lies schnell, ich muss gleich weiter!",
            "Neues aus Arcadia! Die Zustellung ist kostenlos. Trinkgeld wäre nett.",
            "Einmal Neuigkeiten, bitte sehr! Eine Unterschrift brauche ich nicht.",
        },
        lines_en = {
            "Express mail! Fresh off the press, the ink is still wet.",
            "I ran all the way here. Read quickly, I have to dash!",
            "News from Arcadia! Delivery is free. A tip would be nice.",
            "One batch of news, here you go! No signature required.",
        },
    },
    letters = {
        {
            id = "FLZ_M_WELCOME", kind = "welcome", avatar = "cheer",
            subject_de = "Eilt! Dein neues Postfach",
            text_de = "Ab heute bringe ich dir Post von den Leuten aus Arcadia. Lesen kostet nichts, Antworten auch nicht. Leider. Zu viel Post? "
                .. "In den Einstellungen unter „Einblendungen“ schaltest du alles ab. Einzelne Absender machst du dort oder unten im Brief stumm. Muss los!",
            subject_en = "Urgent! Your new mailbox",
            text_en = "From today on, I bring you mail from the folks of Arcadia. Reading is free, and so is replying. Sadly. Too much mail? "
                .. "Turn it all off in the settings under “Notifications”. Mute single senders there or at the bottom of a letter. Gotta run!",
        },
        {
            id = "FLZ_M_SORRY", kind = "story", needs = "GRM_M_STRAY", delayDays = 2, cooldownDays = 60,
            subject_de = "Kleine Verwechslung!",
            text_de = "Der Brief bei Grumm war für dich. Kann passieren! Beide Adressen fangen mit einem Buchstaben an. Die Bissspuren waren übrigens schon vorher dran.",
            subject_en = "Slight mix-up!",
            text_en = "That letter at Grumm's was meant for you. These things happen! Both addresses start with a letter. The bite marks were there before, by the way.",
            stamps = {
                { id = "fine", label_de = "Schon gut", label_en = "No worries" },
                { id = "notip", label_de = "Kein Trinkgeld!", label_en = "No tip!" },
            },
        },
        {
            id = "FLZ_M_RUSH", kind = "event", game = GAME_ID, cooldownDays = 45, avatar = "cheer", play = GAME_ID,
            when = function(data) return data.stats.rush >= 5 end,
            subject_de = "Fünf Eilaufträge!",
            text_de = "Fünf Eilaufträge in einer Schicht! Meine Schuhe qualmen. Nicht vor Tempo, ich stand zu nah an der Esse. Trotzdem: Hut ab!",
            subject_en = "Five rush orders!",
            text_en = "Five rush orders in one shift! My shoes are smoking. Not from speed, I stood too close to the forge. Still: hats off!",
        },
        {
            id = "FLZ_M_IDLE_1", kind = "idle", play = GAME_ID,
            subject_de = "Zustellbericht, ganz kurz",
            text_de = "Zugestellt: 41. Verwechselt: 12. Verloren: keine Ahnung, die sind ja weg. Kommst du mal wieder vorbei? Dann muss ich nicht so weit laufen.",
            subject_en = "Delivery report, in brief",
            text_en = "Delivered: 41. Mixed up: 12. Lost: no idea, they are gone, aren't they? Will you drop by again? Saves me the long walk.",
            variants = {
                fine = {
                    text_de = "„Schon gut“, hast du gestempelt. Das hängt jetzt gerahmt in der Poststelle. Es ist unsere erste positive Bewertung.",
                    text_en = "“No worries”, you stamped. It now hangs framed in the post office. It is our first positive review.",
                },
                notip = {
                    text_de = "Kein Trinkgeld, schon klar. Dann verrate ich dir eben nicht, was in dem anderen Brief stand. In dem mit dem Schatz.",
                    text_en = "No tip, I get it. Then I just won't tell you what the other letter said. The one about the treasure.",
                },
            },
        },
    },
})
