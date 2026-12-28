local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/GallywixSlots/Letters.lua
-- Gallywix' Briefe im Arcadia-Postfach, für seine beiden Spiele (docs/GDD/Arcadia Postfach/, §7).
-- Felder und Regeln: Kopf von Core/MailManager.lua. Brief-IDs bleiben für immer gleich.

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\GallywixSlots\\assets\\"
local SLOTS = "GALLYWIXSLOTS"

ArcadiaNexus.RegisterMailSender({
    id = "GALLYWIX",
    name_de = "Gallywix", name_en = "Gallywix",
    games = { SLOTS, "GALLYWIX" },
    avatars = {
        idle = ASSET .. "gws_host_idle", laugh = ASSET .. "gws_host_laugh",
        rage = ASSET .. "gws_host_rage", cheer = ASSET .. "gws_host_cheer",
    },
    box = { 292, 408, 5, 2, 287, 284 },
    sign_de = "Gallywix, Handelsprinz", sign_en = "Gallywix, Trade Prince",
    idleDays = 14, stepDays = 7, series = true,
    letters = {
        {
            id = "GWX_M_IDLE_1", kind = "idle", play = SLOTS,
            subject_de = "Eine einmalige Gelegenheit!",
            text_de = "Mein bester Freund! Die Maschine wartet auf dich. Heute ist bestimmt dein Glückstag. Vertrau mir!",
            subject_en = "A once-in-a-lifetime opportunity!",
            text_en = "My very best friend! The machine is waiting for you. Today is bound to be your lucky day. Trust me!",
        },
        {
            id = "GWX_M_IDLE_2", kind = "idle", avatar = "laugh", play = SLOTS,
            subject_de = "Du verpasst etwas!",
            text_de = "Ich habe persönlich dafür gesorgt, dass die Maschine noch da ist. Das kostet mich übrigens wertvolle Stellfläche.",
            subject_en = "You are missing out!",
            text_en = "I personally made sure the machine is still here. Which, by the way, is costing me valuable floor space.",
            stamps = {
                { id = "later", label_de = "Vielleicht morgen", label_en = "Maybe tomorrow" },
                { id = "never", label_de = "Niemals!", label_en = "Never!" },
            },
        },
        {
            id = "GWX_M_IDLE_3", kind = "idle", play = SLOTS,
            subject_de = "Geschäftliche Rückfrage",
            text_de = "Sind meine Nachrichten überhaupt angekommen? Mein Buchhalter wird langsam nervös.",
            subject_en = "A business inquiry",
            text_en = "Have my messages arrived at all? My accountant is getting nervous.",
            variants = {
                later = {
                    text_de = "„Vielleicht morgen“, hast du gestempelt. Das war letzte Woche. Mein Buchhalter hat „morgen“ inzwischen als Verlust verbucht.",
                    text_en = "“Maybe tomorrow”, you stamped. That was last week. My accountant has since written off “tomorrow” as a loss.",
                },
                never = {
                    text_de = "Niemals? Das ist in meiner Sprache ein ANFANGSGEBOT.",
                    text_en = "Never? In my language, that is an OPENING BID.",
                },
            },
        },
        {
            id = "GWX_M_IDLE_4", kind = "idle", play = SLOTS,
            subject_de = "Nur eine einzige Runde …",
            text_de = "Bitte. Eine Runde. Mehr verlange ich doch gar nicht. Ich würde sogar persönlich den Hebel für dich polieren.",
            subject_en = "Just one single round …",
            text_en = "Please. One round. That is all I ask. I would even polish the lever for you personally.",
        },
        {
            id = "GWX_M_IDLE_5", kind = "idle", avatar = "rage", play = SLOTS,
            subject_de = "Undankbare Kundschaft",
            text_de = "Fünf Nachrichten! Weißt du eigentlich, was mich diese Korrespondenz kostet?!",
            subject_en = "Ungrateful clientele",
            text_en = "Five messages! Do you have any idea what this correspondence is costing me?!",
        },
        {
            id = "GWX_M_IDLE_6", kind = "idle", avatar = "rage", play = SLOTS,
            subject_de = "DU BIST GEFEUERT!",
            text_de = "WAS HEISST HIER, DU BIST KEIN ANGESTELLTER?! DAS IST MIR EGAL! DU BIST TROTZDEM GEFEUERT!",
            subject_en = "YOU ARE FIRED!",
            text_en = "WHAT DO YOU MEAN, YOU DON'T WORK HERE?! I DON'T CARE! YOU ARE FIRED ANYWAY!",
        },
        -- Nach dem fünften Brief, sonst stimmt dessen Zählung nicht.
        {
            id = "GWX_M_RIVAL_SOLITAIRE", kind = "jealous", rival = "SOLITAIRE", after = 5, avatar = "rage", play = SLOTS,
            subject_de = "Ich habe davon gehört …",
            text_de = "Solitaire?! Da gewinnt man ja nicht mal MEIN Geld!",
            subject_en = "I have heard about it …",
            text_en = "Solitaire?! You can't even win MY money there!",
        },
        -- Ebenso erst nach dem fünften: der allgemeine Text für jedes andere Spiel.
        {
            id = "GWX_M_RIVAL", kind = "jealous", after = 5, avatar = "rage", play = SLOTS,
            subject_de = "Fremdgegangen!",
            text_de = "„{game}“?! Wer führt denn DIESEN Laden? Und warum verdiene ich nichts daran?!",
            subject_en = "Unfaithful!",
            text_en = "“{game}”?! Who runs THAT place? And why am I not making any money from it?!",
        },
        {
            id = "GWX_M_RETURN", kind = "return", after = 3, avatar = "cheer", play = SLOTS,
            subject_de = "Mein bester Kunde!",
            text_de = "Ich wusste, dass du zurückkommst. Gefeuert? Ich? Dich? Das muss ein Missverständnis gewesen sein.",
            subject_en = "My best customer!",
            text_en = "I knew you would come back. Fired? Me? You? That must have been a misunderstanding.",
        },
        -- Kommt nach der Versöhnung. Bucht nichts, darum steht „nie“ im Text und es gibt keinen Knopf.
        {
            id = "GWX_M_BILL", kind = "story", needs = "GWX_M_RETURN", delayDays = 7, cooldownDays = 60, avatar = "laugh",
            subject_de = "Rechnung Nr. 1 (von vielen)",
            text_de = "Hebelabnutzung durch Nichtbenutzung: 500 Gold\nTränen meines Buchhalters, 3 Eimer: 90 Gold\n"
                .. "Papier dieser Rechnung: 200 Gold\n\nZahlbar: nie. Aber ich wollte, dass du es WEISST.",
            subject_en = "Invoice no. 1 (of many)",
            text_en = "Lever wear due to lack of use: 500 gold\nTears of my accountant, 3 buckets: 90 gold\n"
                .. "Paper for this invoice: 200 gold\n\nPayable: never. But I wanted you to KNOW.",
        },
        {
            id = "GWX_M_JACKPOT", kind = "event", game = SLOTS, cooldownDays = 60, avatar = "rage", play = SLOTS,
            when = function(data) return data.result ~= "STATS" and data.stats.jackpots >= 1 end,
            subject_de = "Bedauerlicher Buchungsfehler",
            text_de = "Der Jackpot ist Dekoration! DEKORATION! Niemand sollte ihn jemals gewinnen! Glückwunsch. Das Wort hat mich gerade einen Zahn gekostet.",
            subject_en = "Regrettable accounting error",
            text_en = "The jackpot is decoration! DECORATION! Nobody was ever supposed to win it! Congratulations. That word just cost me a tooth.",
        },
    },
})
