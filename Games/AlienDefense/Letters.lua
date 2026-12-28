local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/AlienDefense/Letters.lua
-- Briefe des Mutterschafs im Arcadia-Postfach (docs/GDD/Arcadia Postfach/, §5 und §6).
-- Es sagt immer nur „Mäh.“, den Rest übersetzt das Amt in Klammern.
-- Felder und Regeln: Kopf von Core/MailManager.lua. Brief-IDs bleiben für immer gleich.

local GAME_ID = "ALIENDEFENSE"

ArcadiaNexus.RegisterMailSender({
    id = "MOTHERSHEEP",
    name_de = "Das Mutterschaf", name_en = "The Mother Sheep",
    games = { GAME_ID },
    avatars = { idle = "Interface\\AddOns\\ArcadiaNexus\\Games\\AlienDefense\\assets\\ad_sheep" },
    box = { 420, 300, 100, 4, 320, 224 },
    sign_de = "Gezeichnet: ein Hufabdruck", sign_en = "Signed: a hoofprint",
    idleDays = 16, stepDays = 9,
    letters = {
        {
            id = "SHP_M_WOOL", kind = "event", game = GAME_ID, cooldownDays = 60, play = GAME_ID,
            when = function(data) return data.stats.clearedWave >= 20 end,
            subject_de = "Schur ohne Termin",
            text_de = "Mäh! (Sie haben mich ohne Voranmeldung geschoren. Mit Raketen. Es zieht jetzt im Mutterschiff. Ich verlange einen Schal.)",
            subject_en = "Shearing without appointment",
            text_en = "Baa! (You sheared me without prior notice. With rockets. The mothership is draughty now. I demand a scarf.)",
        },
        {
            id = "SHP_M_LOSS", kind = "event", game = GAME_ID, cooldownDays = 30, play = GAME_ID,
            when = function(data) return data.result == "LOSS" end,
            subject_de = "Betrifft: Ihre Basis",
            text_de = "Mäh. (Ihre Basis stand bei der Landung im Weg. Bitte stellen Sie die nächste etwas weiter links auf.)",
            subject_en = "Regarding: your base",
            text_en = "Baa. (Your base was in the way during landing. Please set up the next one a little further to the left.)",
        },
        {
            id = "SHP_M_IDLE_1", kind = "idle", play = GAME_ID,
            subject_de = "Wir warten",
            text_de = "Mäh. (Wir kreisen seit Tagen über Ihrem Haus, und niemand schießt auf uns. Das ist unhöflich.)",
            subject_en = "We are waiting",
            text_en = "Baa. (We have been circling your house for days and nobody is shooting at us. That is impolite.)",
            stamps = {
                { id = "baa", label_de = "Mäh!", label_en = "Baa!" },
                { id = "nosheep", label_de = "Hier wohnt niemand", label_en = "Nobody lives here" },
            },
        },
        {
            id = "SHP_M_IDLE_2", kind = "idle", play = GAME_ID,
            subject_de = "Reklamation, dritte Mahnung",
            text_de = "Mäh. (Die erste und die zweite Mahnung habe ich gegessen. Das Papier war vorzüglich. Woher beziehen Sie es?)",
            subject_en = "Complaint, third reminder",
            text_en = "Baa. (I ate the first and second reminder. The paper was exquisite. Where do you get it?)",
            variants = {
                baa = {
                    text_de = "Mäh?! (So hat noch niemand mit mir gesprochen. Meine Mutter lebt übrigens noch und ist jetzt sehr enttäuscht von Ihnen.)",
                    text_en = "Baa?! (Nobody has ever spoken to me like that. My mother is still alive, by the way, and very disappointed in you.)",
                },
                nosheep = {
                    text_de = "Mäh. (Wenn dort niemand wohnt, wer hat dann gestempelt? Wir haben Zeit. Wir haben sehr viel Zeit. Und Wolle.)",
                    text_en = "Baa. (If nobody lives there, who used the stamp? We have time. We have a lot of time. And wool.)",
                },
            },
        },
        {
            id = "SHP_M_IDLE_3", kind = "idle", play = GAME_ID,
            subject_de = "Schlaflos im Orbit",
            text_de = "Mäh. (Die Besatzung kann nicht einschlafen. Sie zählt Schafe und kommt jedes Mal nur bis eins. Bitte greifen Sie an.)",
            subject_en = "Sleepless in orbit",
            text_en = "Baa. (The crew cannot fall asleep. They count sheep and never get past one. Please attack.)",
        },
        -- Briefwechsel mit Sir Finley: Antwort auf seine Beschwerde. Ohne Übersetzung, das ist der Witz.
        {
            id = "SHP_M_REPLY", kind = "story", needs = "FIN_M_SHEEP", delayDays = 3, cooldownDays = 60,
            subject_de = "Zur Beschwerde des Herrn Finley",
            text_de = "Mäh. (Drohend.)",
            subject_en = "On the complaint of one Mr Finley",
            text_en = "Baa. (Threateningly.)",
        },
    },
})
