local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/HigherOrLower/Letters.lua
-- Briefe des Sehers aus Higher or Lower im Arcadia-Postfach (docs/GDD/Arcadia Postfach/, §5 und §6).
-- Er sagt alles voraus, immer erst hinterher.
-- Felder und Regeln: Kopf von Core/MailManager.lua. Brief-IDs bleiben für immer gleich.

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\HigherOrLower\\assets\\"
local GAME_ID = "HIGHERORLOWER"

ArcadiaNexus.RegisterMailSender({
    id = "SEER",
    name_de = "Der Seher", name_en = "The Seer",
    games = { GAME_ID },
    avatars = { idle = ASSET .. "hol_seer_wait", nod = ASSET .. "hol_seer_nod", ruffle = ASSET .. "hol_seer_ruffle" },
    box = { 256, 256, 38, 10, 218, 190 },
    sign_de = "Der Seher (du wusstest es)", sign_en = "The Seer (you knew that)",
    idleDays = 22, stepDays = 14, idleMax = 1,
    letters = {
        {
            id = "SEE_M_FALL", kind = "event", game = GAME_ID, cooldownDays = 30, avatar = "nod", play = GAME_ID,
            when = function(data) return data.reason == "LOSS" and data.roundBest >= 5 end,
            subject_de = "Ich hatte dich gewarnt",
            text_de = "So hoch warst du schon! Und dann noch eine Karte. Ich habe es kommen sehen. Ich habe sogar gehustet! Das war eine Warnung, kein Husten.",
            subject_en = "I did warn you",
            text_en = "You had climbed so high! And then, one more card. I saw it coming. I even coughed! That was a warning, not a cough.",
            stamps = {
                { id = "heard", label_de = "Habe ich gehört", label_en = "I heard it" },
                { id = "well", label_de = "Gute Besserung!", label_en = "Get well soon!" },
            },
        },
        {
            id = "SEE_M_IDLE_1", kind = "idle", play = GAME_ID,
            subject_de = "Du wirst diesen Brief öffnen",
            text_de = "Siehst du? Und nun liest du die zweite Zeile. Unheimlich, nicht wahr? Manchmal fürchte ich mich vor mir selbst.",
            subject_en = "You will open this letter",
            text_en = "You see? And now you are reading the second line. Uncanny, isn't it? Sometimes I frighten myself.",
            variants = {
                heard = {
                    text_de = "Du hast mein Husten gehört und trotzdem weitergespielt. Auch das habe ich vorhergesehen. Gerade eben.",
                    text_en = "You heard my cough and played on regardless. I foresaw that, too. Just now.",
                },
                well = {
                    text_de = "Du wünschst mir gute Besserung. Rührend! Ich blicke in die Zukunft und sehe Gesundheit. Und Suppe. Vor allem Suppe.",
                    text_en = "You wish me well. How touching! I gaze into the future and see good health. And soup. Mostly soup.",
                },
            },
        },
        {
            id = "SEE_M_IDLE_2", kind = "idle", avatar = "nod", play = GAME_ID,
            subject_de = "Vorhersage für diese Woche",
            text_de = "Morgen wird es hell. Danach dunkel. Gegen Mitte der Woche ist eine Karte höher. Oder niedriger. Bisher lag ich nie daneben.",
            subject_en = "Forecast for this week",
            text_en = "Tomorrow it will be bright. Then dark. Around midweek, a card will be higher. Or lower. I have never been wrong so far.",
        },
        {
            id = "SEE_M_BLAST", kind = "story", needs = "FRM_M_FUSE", delayDays = 3, cooldownDays = 60, avatar = "ruffle",
            subject_de = "Ich habe den Knall gesehen",
            text_de = "Eine Fabrik. Eine Zündschnur. Ein lauter Knall. All das habe ich vorausgesehen! Dann hatte die Post schon zu. Mein Beileid an "
                .. "deine Augenbrauen.",
            subject_en = "I foresaw the bang",
            text_en = "A factory. A fuse. A loud bang. I foresaw it all! But by then the post office had closed. My condolences to your eyebrows.",
        },
    },
})
