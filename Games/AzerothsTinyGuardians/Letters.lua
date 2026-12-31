local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/AzerothsTinyGuardians/Letters.lua
-- Briefe der Tiere aus Azeroth's Tiny Guardians im Arcadia-Postfach (docs/GDD/Arcadia Postfach/, §5 und §6).
-- Ein Tier schreibt nur aus dem Ruhestand, ohne Vorwürfe und nie wegen Ruhe. Seine Art (form) bestimmt Bild und Postkarte; der Text ohne form ist der des Murlocs.
-- Felder und Regeln: Kopf von Core/MailManager.lua. Brief-IDs bleiben für immer gleich.

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\AzerothsTinyGuardians\\assets\\"
local GAME_ID = "AZEROTHTINYGUARDIANS"

ArcadiaNexus.RegisterMailSender({
    id = "GUARDIAN",
    name_de = "Dein Schützling", name_en = "Your Little Guardian",
    games = { GAME_ID },
    avatars = {
        idle = ASSET .. "atg_murloc_adult_happy",
        murloc = ASSET .. "atg_murloc_adult_happy",
        dragon = ASSET .. "atg_dragon_adult_happy",
        frostwolf = ASSET .. "atg_frostwolf_adult_happy",
        mechagnome = ASSET .. "atg_mechagnome_adult_happy",
        quilboar = ASSET .. "atg_quilboar_adult_happy",
        undead = ASSET .. "atg_undead_adult_happy",
    },
    box = { 520, 520, 150, 20, 370, 240 },
    sign_de = "Dein Schützling (jetzt groß)", sign_en = "Your little guardian (all grown up)",
    idleDays = 30, stepDays = 4,
    letters = {
        {
            id = "TGP_M_BYE", kind = "event", game = GAME_ID, cooldownDays = 14, waitDays = 7,
            when = function(data) return data.result == "WIN" end,
            form = function(data) return data.petType and data.petType:lower() end,
            subject_de = "Der Koffer ist gepackt",
            text_de = "Ich ziehe jetzt in den Ruhestand! Ich habe alles dabei: den Ball, das Kissen und deinen linken Schuh. Den brauche ich. Er riecht "
                .. "nach dir.",
            subject_en = "My suitcase is packed",
            text_en = "I am off to my retirement! I packed everything: the ball, the pillow and your left shoe. I need that one. It smells like you.",
        },
        {
            id = "TGP_M_CARD", kind = "story", needs = "TGP_M_BYE", delayDays = 5, cooldownDays = 14,
            subject_de = "Postkarte",
            text_de = "Mrgl mrgl! (Das Meer ist groß. Ich habe schon einen Freund. Er ist eine Muschel. Er sagt nicht viel, aber er hört gut zu.)",
            subject_en = "Postcard",
            text_en = "Mrgl mrgl! (The sea is big. I already made a friend. He is a clam. He does not say much, but he is a good listener.)",
            forms = {
                dragon = {
                    text_de = "Die Aussicht vom Berg ist herrlich! Gestern habe ich ein kleines Lagerfeuer gemacht. Den Wald habe ich fast schon wieder aus.",
                    text_en = "The view from the mountain is lovely! Yesterday I made a little campfire. I have almost finished putting out the forest.",
                },
                frostwolf = {
                    text_de = "Hier gibt es SO viel Schnee! Ich habe ein Loch gegraben. Dann noch eins. In einem davon liegt dein Schuh. Ich finde es bestimmt wieder.",
                    text_en = "There is SO much snow here! I dug a hole. Then another one. Your shoe is in one of them. I am sure I will find it again.",
                },
                mechagnome = {
                    text_de = "Status: glücklich. Fehler: keine. Habe am Strand Sand gefunden. Danach Sand in mir gefunden. Neuer Status: glücklich, knirscht.",
                    text_en = "Status: happy. Errors: none. Found sand at the beach. Then found sand inside me. New status: happy, crunchy.",
                },
                quilboar = {
                    text_de = "Hier gibt es drei Sorten Schlamm! Ich habe alle probiert. Von der besten schicke ich dir etwas mit. Klebt hinten auf der Karte.",
                    text_en = "They have three kinds of mud here! I tried them all. I am sending you some of the best one. It is stuck to the back of this card.",
                },
                undead = {
                    text_de = "Die Seeluft tut mir gut. Heute ist mir ein Arm abgefallen, aber er hat noch gewinkt. Das war für dich.",
                    text_en = "The sea air does me good. One of my arms fell off today, but it was still waving. That was for you.",
                },
            },
            stamps = {
                { id = "keep", label_de = "Behalt den Schuh", label_en = "Keep the shoe" },
                { id = "give", label_de = "Schuh zurück!", label_en = "Shoe back!" },
            },
        },
        {
            id = "TGP_M_SHOE", kind = "story", needs = "TGP_M_CARD", delayDays = 10, cooldownDays = 14,
            subject_de = "Wegen des Schuhs",
            text_de = "Ich habe jetzt einen Garten! Eingepflanzt habe ich deinen Schuh. Ich gieße ihn jeden Tag. Bald haben wir zwei.",
            subject_en = "About the shoe",
            text_en = "I have a garden now! I planted your shoe in it. I water it every day. Soon we will have two.",
            variants = {
                keep = {
                    text_de = "Ich darf ihn behalten! Er hat jetzt einen Platz am Fenster und eine eigene Decke. Den rechten würde er gern einmal kennenlernen.",
                    text_en = "I get to keep it! It has a spot by the window now, and its own blanket. It would love to meet the right one some day.",
                },
                give = {
                    text_de = "Klar bekommst du ihn zurück! Er ist nur etwas kürzer als früher. Und luftiger. Eigentlich ist es jetzt eine Sandale.",
                    text_en = "Of course you will get it back! It is just a little shorter than before. And airier. Actually, it is a sandal now.",
                },
            },
        },
        {
            id = "TGP_M_BAND", kind = "story", needs = "TGP_M_SHOE", delayDays = 20, cooldownDays = 14,
            subject_de = "Wir haben eine Band",
            text_de = "Im Ruhestand gibt es jetzt eine Band! Ich spiele Topf. Wir können ein Lied, es ist sehr laut. Zugaben gibt es immer, auch wenn "
                .. "keiner fragt.",
            subject_en = "We have a band",
            text_en = "The retirement home has a band now! I play the pot. We know one song, and it is very loud. There is always an encore, even if "
                .. "nobody asks.",
        },
    },
})
