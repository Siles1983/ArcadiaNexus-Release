local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/ReactionStrike/Letters.lua
-- Briefe des Schiedsrichters aus Reaction Strike im Arcadia-Postfach (docs/GDD/Arcadia Postfach/, §5 und §6).
-- Er pfeift alles ab und nimmt sich sehr wichtig.
-- Felder und Regeln: Kopf von Core/MailManager.lua. Brief-IDs bleiben für immer gleich.

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\ReactionStrike\\assets\\"
local GAME_ID = "REACTIONSTRIKE"

ArcadiaNexus.RegisterMailSender({
    id = "REFEREE",
    name_de = "Der Schiedsrichter", name_en = "The Referee",
    games = { GAME_ID },
    avatars = { idle = ASSET .. "rs_imp_wait", laugh = ASSET .. "rs_imp_laugh", cheer = ASSET .. "rs_imp_cheer" },
    box = { 256, 256, 48, 20, 188, 160 },
    boxes = { cheer = { 256, 256, 48, 4, 188, 144 } },
    sign_de = "Die Spielleitung (fast unbestechlich)", sign_en = "The Referee (almost incorruptible)",
    idleDays = 19, stepDays = 13, idleMax = 1,
    letters = {
        {
            id = "IMP_M_EARLY", kind = "event", game = GAME_ID, cooldownDays = 30, play = GAME_ID,
            when = function(data) return data.reason == "EARLYCLICK" end,
            subject_de = "Pfiiiet! Fehlstart!",
            text_de = "Du hast geschlagen, bevor das Zeichen kam! Ich habe vor Schreck die Pfeife verschluckt. Seitdem pfeift es bei jedem Atemzug. Das "
                .. "ist deine Schuld. Pfiiiet.",
            subject_en = "Tweeeet! False start!",
            text_en = "You struck before the signal! It gave me such a fright that I swallowed my whistle. Now every breath I take is a foul. This is "
                .. "your fault. Tweeeet.",
            stamps = {
                { id = "protest", label_de = "Einspruch!", label_en = "Objection!" },
                { id = "whistle", label_de = "Geht es der Pfeife gut?", label_en = "Is the whistle okay?" },
            },
        },
        {
            id = "IMP_M_FAST", kind = "event", game = GAME_ID, cooldownDays = 60, avatar = "cheer", play = GAME_ID,
            when = function(data) return data.result == "WIN" and data.reactionMs < 200 end,
            subject_de = "Die Zeitlupe",
            text_de = "Das ging so schnell, dass ich die Zeitlupe bemühen musste. Sie zeigt das Zeichen, deinen Schlag und mich beim Nasebohren. Der "
                .. "Treffer zählt. Die Aufnahme ist vernichtet.",
            subject_en = "The slow-motion replay",
            text_en = "That was so fast, I had to consult the slow-motion replay. It shows the signal, your strike, and me picking my nose. The hit "
                .. "counts. The recording has been destroyed.",
        },
        {
            id = "IMP_M_IDLE_1", kind = "idle", play = GAME_ID,
            subject_de = "Spielverzögerung!",
            text_de = "Du bist seit Tagen nicht angetreten. Das ist Spielverzögerung! Dafür gibt es die Gelbe Karte. Sie liegt nicht bei, ich habe nur "
                .. "die eine.",
            subject_en = "Delay of game!",
            text_en = "You have not shown up for days. That is delay of game! It earns you a yellow card. It is not enclosed, I only have the one.",
            variants = {
                protest = {
                    text_de = "Dein Einspruch wurde vom Schiedsrichter geprüft, also von mir. Ich habe mir in allen Punkten recht gegeben. Es war ein bewegender "
                        .. "Moment.",
                    text_en = "Your objection was reviewed by the referee, which is me. I agreed with myself on every point. It was a moving moment.",
                },
                whistle = {
                    text_de = "Danke der Nachfrage, die Pfeife ist wieder da. Frag nicht, wie. Sie klingt jetzt etwas tiefer.",
                    text_en = "Thank you for asking, the whistle is back. Do not ask how. It sounds a little deeper now.",
                },
            },
        },
        {
            id = "IMP_M_IDLE_2", kind = "idle", avatar = "laugh", play = GAME_ID,
            subject_de = "Ein packendes Duell",
            text_de = "Mangels Gegner bin ich gegen mich selbst angetreten. Fehlstart auf beiden Seiten! Ich habe mich verwarnt, mir widersprochen und "
                .. "mich vom Platz gestellt.",
            subject_en = "A thrilling duel",
            text_en = "For lack of an opponent, I competed against myself. False start on both sides! I cautioned myself, argued back and sent myself off.",
        },
    },
})
