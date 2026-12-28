local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/ShellGame/Letters.lua
-- Briefe des Händlers aus Gadgetzan Cup Shuffle im Arcadia-Postfach (docs/GDD/Arcadia Postfach/, §5 und §6).
-- Felder und Regeln: Kopf von Core/MailManager.lua. Brief-IDs bleiben für immer gleich.

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\ShellGame\\Assets\\"
local GAME_ID = "SHELLGAME"

ArcadiaNexus.RegisterMailSender({
    id = "DEALER",
    name_de = "Der Händler", name_en = "The Dealer",
    games = { GAME_ID },
    avatars = { idle = ASSET .. "gcs_dealer_lurk", gloat = ASSET .. "gcs_dealer_gloat", angry = ASSET .. "gcs_dealer_angry" },
    box = { 256, 256, 58, 30, 208, 180 },
    boxes = { angry = { 256, 256, 58, 16, 208, 166 } },
    sign_de = "Ein ehrlicher Händler (Name bekannt)", sign_en = "An honest dealer (name withheld)",
    idleDays = 18, stepDays = 12,
    letters = {
        {
            id = "DLR_M_STREAK", kind = "event", game = GAME_ID, cooldownDays = 45, avatar = "angry", play = GAME_ID,
            when = function(data) return data.stats.winStreak >= 5 end,
            subject_de = "Ich weiß, was du tust",
            text_de = "Fünfmal hintereinander richtig. Fünfmal! Ich weiß genau, wie du das machst: Du schaust hin. Das ist gegen die Hausordnung.",
            subject_en = "I know what you are doing",
            text_en = "Right five times in a row. Five! I know exactly how you do it: you are watching. That is against the house rules.",
            stamps = {
                { id = "luck", label_de = "Reines Glück", label_en = "Pure luck" },
                { id = "eyes", label_de = "Gute Augen", label_en = "Good eyes" },
            },
        },
        {
            id = "DLR_M_BROKE", kind = "event", game = GAME_ID, cooldownDays = 45, avatar = "gloat", play = GAME_ID,
            when = function(data) return data.result == "LOSS" and data.finalChips2 < 50 end,
            subject_de = "Danke für dein Vertrauen",
            text_de = "Dein Gold ist bei mir in den besten Händen. Es hat schon neue Freunde gefunden. Besuchen kannst du es leider nicht.",
            subject_en = "Thank you for your trust",
            text_en = "Your gold is in the best of hands with me. It has already made new friends. Sadly, you cannot visit it.",
        },
        {
            id = "DLR_M_IDLE_1", kind = "idle", play = GAME_ID,
            subject_de = "Ganz unverbindlich",
            text_de = "Ich habe die Becher gewaschen. Wirklich nur gewaschen. Warum guckst du so? Man wird ja wohl noch Becher waschen dürfen.",
            subject_en = "No strings attached",
            text_en = "I washed the cups. Really, only washed them. Why are you looking at me like that? A goblin may wash his cups, surely.",
            variants = {
                luck = {
                    text_de = "Reines Glück also. Gut. Dann stört es dich sicher nicht, wenn ich beim nächsten Mal die Lampe ausmache.",
                    text_en = "Pure luck, then. Fine. In that case you surely won't mind if I put out the lamp next time.",
                },
                eyes = {
                    text_de = "Gute Augen, soso. Ich kaufe eins. Nenn mir einen Preis. Das andere darfst du behalten, ich bin ja kein Unmensch.",
                    text_en = "Good eyes, eh? I will buy one. Name your price. You may keep the other, I am not a monster.",
                },
            },
        },
        {
            id = "DLR_M_IDLE_2", kind = "idle", play = GAME_ID,
            subject_de = "Wer hat dich geschickt?",
            text_de = "Du kommst nicht mehr. Du schreibst nicht. Entweder hast du viel zu tun, oder du bist von der Marktaufsicht. Klopf zweimal, wenn du es bist.",
            subject_en = "Who sent you?",
            text_en = "You stopped coming. You do not write. Either you are busy, or you are a market inspector. Knock twice if it is you.",
        },
        {
            id = "DLR_M_IDLE_3", kind = "idle", avatar = "gloat", play = GAME_ID,
            subject_de = "Inventur",
            text_de = "Drei Becher, eine Kugel. Gestern waren es noch drei Becher und zwei Kugeln. Vergiss, dass ich das geschrieben habe.",
            subject_en = "Stocktaking",
            text_en = "Three cups, one ball. Yesterday it was three cups and two balls. Forget that I wrote this.",
        },
        {
            id = "DLR_M_RIVAL", kind = "jealous", avatar = "angry", play = GAME_ID,
            subject_de = "Meine Quellen berichten",
            text_de = "Man hat dich bei „{game}“ gesehen. Meine Quelle ist zuverlässig. Sie hat zwei Kupfer gekostet, und die setze ich dir auf die Rechnung.",
            subject_en = "My sources report",
            text_en = "You were seen at “{game}”. My source is reliable. It cost me two copper, and I am putting those on your bill.",
        },
        -- Irrläufer: Sir Finleys Beschwerde ist beim Händler gelandet.
        {
            id = "DLR_M_STRAY", kind = "story", needs = "FIN_M_HIT", delayDays = 4, cooldownDays = 60, avatar = "gloat",
            subject_de = "Das hier lag bei mir",
            text_de = "Ein Brief an dich, irgendein vornehmer Fisch beschwert sich über einen Hammer. Ich habe ihn gelesen, kopiert und verkauft. "
                .. "Das Original bekommst du gratis. So bin ich.",
            subject_en = "This ended up with me",
            text_en = "A letter for you, some posh fish complaining about a hammer. I read it, copied it and sold it. "
                .. "You get the original for free. That is just who I am.",
        },
    },
})
