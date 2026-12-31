local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/ArcadiasEcho/Letters.lua
-- Briefe des zweiköpfigen Ogers im Arcadia-Postfach (docs/GDD/Arcadia Postfach/, §5 und §6).
-- Links ist mürrisch, Rechts ist nett. Beide schreiben am selben Brief.
-- Felder und Regeln: Kopf von Core/MailManager.lua. Brief-IDs bleiben für immer gleich.

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArcadiasEcho\\assets\\"
local GAME_ID = "ARCADIASECHO"

ArcadiaNexus.RegisterMailSender({
    id = "OGRE",
    name_de = "Links und Rechts", name_en = "Left and Right",
    games = { GAME_ID },
    avatars = { idle = ASSET .. "ae_ogre_wait", laugh = ASSET .. "ae_ogre_laugh", awe = ASSET .. "ae_ogre_awe" },
    box = { 256, 256, 43, 40, 213, 210 },
    boxes = { awe = { 256, 256, 43, 12, 213, 182 } },
    sign_de = "Links und Rechts (ein Oger)", sign_en = "Left and Right (one ogre)",
    idleDays = 20, stepDays = 12,
    letters = {
        {
            id = "OGR_M_IDLE_1", kind = "idle", play = GAME_ID,
            subject_de = "Wir schreiben dir",
            text_de = "Links: Wir vermissen dich nicht.\nRechts: Doch.\nLinks: Du vielleicht.\nRechts: Wir haben EIN Herz, du Knallkopf.",
            subject_en = "We write to you",
            text_en = "Left: We do not miss you.\nRight: Yes, we do.\nLeft: Maybe you do.\nRight: We share ONE heart, you blockhead.",
            stamps = {
                { id = "left", label_de = "Links hat recht", label_en = "Left is right" },
                { id = "right", label_de = "Rechts hat recht", label_en = "Right is right" },
            },
        },
        {
            id = "OGR_M_IDLE_2", kind = "idle", play = GAME_ID,
            subject_de = "Eine Wette",
            text_de = "Links: Wir haben gewettet, ob du wiederkommst.\nRechts: Ich habe Ja gesagt.\nLinks: Ich Nein. Der Verlierer muss abwaschen.\n"
                .. "Rechts: Das sind auch meine Hände!",
            subject_en = "A bet",
            text_en = "Left: We made a bet on whether you will come back.\nRight: I said yes.\nLeft: I said no. Loser does the dishes.\n"
                .. "Right: Those are my hands, too!",
            variants = {
                left = {
                    text_de = "Links: Ich habe recht! Mit Stempel!\nRechts: Ich rede nicht mehr mit euch.\nLinks: Endlich.\nRechts: Ab jetzt!\n"
                        .. "Links: Das war schon wieder geredet.",
                    text_en = "Left: I am right! With a stamp!\nRight: I am not talking to you two anymore.\nLeft: Finally.\nRight: Starting now!\n"
                        .. "Left: That was talking again.",
                },
                right = {
                    text_de = "Rechts: Ich habe recht! Es steht auf Papier!\nLinks: Papier kann man essen.\nRechts: Er hat es gegessen!\n"
                        .. "Links: WIR haben es gegessen.",
                    text_en = "Right: I am right! It says so on paper!\nLeft: Paper can be eaten.\nRight: He ate it!\nLeft: WE ate it.",
                },
            },
        },
        {
            id = "OGR_M_IDLE_3", kind = "idle", avatar = "awe", play = GAME_ID,
            subject_de = "Die Steine leuchten noch",
            text_de = "Rechts: Wir haben allein gespielt. Erst der linke Stein, dann der rechte.\nLinks: Erst der rechte, dann der linke!\n"
                .. "Rechts: Dein links oder mein links?\nLinks: … Komm bitte zurück.",
            subject_en = "The stones still glow",
            text_en = "Right: We played on our own. First the left stone, then the right one.\nLeft: First the right one, then the left one!\n"
                .. "Right: Your left or my left?\nLeft: … Please come back.",
        },
        {
            id = "OGR_M_GOOD", kind = "event", game = GAME_ID, cooldownDays = 45, avatar = "laugh", play = GAME_ID,
            when = function(data) return data.stats.maxSequence >= 15 end,
            subject_de = "Das war sehr viel",
            text_de = "Links: So viele Steine merkt sich keiner!\nRechts: Ich merke mir auch viel.\nLinks: Wie heiße ich?\n"
                .. "Rechts: … Reden wir lieber über unseren Gast.",
            subject_en = "That was a lot",
            text_en = "Left: Nobody remembers that many stones!\nRight: I remember a lot, too.\nLeft: What is my name?\n"
                .. "Right: … Let us talk about our guest instead.",
        },
    },
})
