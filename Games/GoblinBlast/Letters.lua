local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/GoblinBlast/Letters.lua
-- Briefe des Vorarbeiters aus Goblin Blast im Arcadia-Postfach (docs/GDD/Arcadia Postfach/, §5 und §6).
-- Amtsdeutsch aus einer Sprengstofffabrik.
-- Felder und Regeln: Kopf von Core/MailManager.lua. Brief-IDs bleiben für immer gleich.

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\GoblinBlast\\assets\\"
local GAME_ID = "GOBLINBLAST"

ArcadiaNexus.RegisterMailSender({
    id = "FOREMAN",
    name_de = "Der Vorarbeiter", name_en = "The Foreman",
    games = { GAME_ID },
    avatars = { idle = ASSET .. "gb_foreman_calm", angry = ASSET .. "gb_foreman_angry", joy = ASSET .. "gb_foreman_joy" },
    box = { 256, 256, 58, 4, 198, 144 },
    boxes = { idle = { 256, 256, 58, 24, 198, 164 } },
    sign_de = "Die Betriebsleitung", sign_en = "The Management",
    idleDays = 17, stepDays = 12, idleMax = 1,
    letters = {
        {
            id = "FRM_M_FUSE", kind = "event", game = GAME_ID, cooldownDays = 30, avatar = "angry", play = GAME_ID,
            when = function(data) return data.mode == "campaign" and data.stats.burned == 1 end,
            subject_de = "Unfallbericht Nr. 4718",
            text_de = "Hergang: Die Zündschnur ist abgebrannt. Ursache: Sie war an. Schuld: Sie. Zustand der Halle: vorher auch schon hässlich. Bitte "
                .. "unterschreiben Sie und legen Sie Ihre Augenbrauen bei.",
            subject_en = "Accident report no. 4718",
            text_en = "Incident: The fuse burned down. Cause: It was lit. Fault: yours. Condition of the hall: was ugly before, too. Please sign and "
                .. "enclose your eyebrows.",
            stamps = {
                { id = "signed", label_de = "Unterschrieben", label_en = "Signed" },
                { id = "brows", label_de = "Augenbrauen fehlen", label_en = "Eyebrows missing" },
            },
        },
        {
            id = "FRM_M_BIRD", kind = "story", needs = "SEE_M_BLAST", delayDays = 3, cooldownDays = 60,
            subject_de = "Hinweis auf einen Verdächtigen",
            text_de = "Ein Vogel behauptet, er habe von der Explosion VORHER gewusst. Laut Vorschrift ist er damit verdächtig. Oder unser neuer "
                .. "Sicherheitsbeauftragter. Beides wird gleich bezahlt: gar nicht.",
            subject_en = "Regarding a suspect",
            text_en = "A bird claims to have known about the explosion IN ADVANCE. By regulation, this makes him a suspect. Or our new safety officer. "
                .. "Both pay the same: nothing.",
        },
        {
            id = "FRM_M_IDLE_1", kind = "idle", play = GAME_ID,
            subject_de = "Auffällig unauffällig",
            text_de = "Seit Sie weg sind, gab es keinen einzigen Unfall. So geht das nicht weiter! Die Versicherung glaubt inzwischen, wir hätten geschlossen.",
            subject_en = "Suspiciously quiet",
            text_en = "Since you left, there has not been a single accident. This cannot go on! The insurance company thinks we have shut down.",
            variants = {
                signed = {
                    text_de = "Danke für Ihre Unterschrift. Der Krater gehört damit offiziell Ihnen. Bitte holen Sie ihn zeitnah ab, er steht im Weg.",
                    text_en = "Thank you for your signature. The crater is now officially yours. Please collect it soon, it is in the way.",
                },
                brows = {
                    text_de = "Ihre Augenbrauen wurden gefunden: Lagerhalle, Decke, links. Abholung täglich zwischen acht Uhr und der nächsten Explosion.",
                    text_en = "Your eyebrows have been found: warehouse, ceiling, left. Collect them any day between eight o'clock and the next explosion.",
                },
            },
        },
        {
            id = "FRM_M_IDLE_2", kind = "idle", avatar = "joy", play = GAME_ID,
            subject_de = "Neue Sicherheitsregeln",
            text_de = "1. Nicht rennen.\n2. Wenn es zischt: rennen.\n3. Regel 1 gilt trotzdem.\n"
                .. "Verstöße werden vom Lohn abgezogen. Welcher Lohn, fragen Sie? Eben.",
            subject_en = "New safety rules",
            text_en = "1. No running.\n2. If it hisses: run.\n3. Rule 1 still applies.\n"
                .. "Violations will be deducted from your wages. What wages, you ask? Exactly.",
        },
    },
})
