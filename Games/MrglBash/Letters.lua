local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/MrglBash/Letters.lua
-- Sir Finleys Briefe im Arcadia-Postfach (docs/GDD/Arcadia Postfach/, §5 und §6).
-- Felder und Regeln: Kopf von Core/MailManager.lua. Brief-IDs bleiben für immer gleich.

local GAME_ID = "MRGLBASH"

ArcadiaNexus.RegisterMailSender({
    id = "FINLEY",
    name_de = "Sir Finley", name_en = "Sir Finley",
    games = { GAME_ID },
    avatars = { idle = "Interface\\AddOns\\ArcadiaNexus\\Games\\MrglBash\\assets\\murloc\\murloc_sir" },
    box = { 256, 256, 62, 22, 222, 182 },
    sign_de = "Hochachtungsvoll, Sir Finley Mrrgglton", sign_en = "Yours faithfully, Sir Finley Mrrgglton",
    idleDays = 21, stepDays = 14,
    letters = {
        {
            id = "FIN_M_HIT", kind = "event", game = GAME_ID, cooldownDays = 30, play = GAME_ID,
            when = function(data) return data.stats.finleyHit == 1 end,
            subject_de = "Eine kleine Klarstellung",
            text_de = "Ich möchte höflich darauf hinweisen, dass ich nicht Bestandteil der Zielgruppe war.",
            subject_en = "A minor clarification",
            text_en = "I should like to point out, politely, that I was not part of the target group.",
            stamps = {
                { id = "sorry", label_de = "Verzeihung!", label_en = "My apologies!" },
                { id = "intent", label_de = "War Absicht", label_en = "It was on purpose" },
            },
            variants = {
                sorry = {
                    text_de = "Sie hatten sich entschuldigt. In aller Form. Mit Stempel! Die neue Beule sitzt genau neben der alten.",
                    text_en = "You had apologised. Formally. With a stamp! The new bump sits right next to the old one.",
                },
                intent = {
                    text_de = "Immerhin sind Sie ehrlich. Schon wieder. Mein Helm und ich bitten dennoch um einen Mindestabstand von einem Hammer.",
                    text_en = "At least you are honest. Yet again. My helmet and I nevertheless request a minimum distance of one hammer.",
                },
            },
        },
        {
            id = "FIN_M_IDLE_1", kind = "idle", play = GAME_ID,
            subject_de = "Bedenkliche Ruhe am Strand",
            text_de = "Es ist ausgesprochen friedlich hier. Die Murlocs haben begonnen, Tee zu trinken. Aus Eimern. Bitte unternehmen Sie etwas.",
            subject_en = "A worrying calm at the beach",
            text_en = "It is remarkably peaceful here. The murlocs have taken up drinking tea. From buckets. Please do something.",
            variants = {
                sorry = {
                    text_de = "Ihre Entschuldigung hängt gerahmt über meinem Kamin. Er ist aus, es ist ein Unterwasserkamin. Die Geste zählt.",
                    text_en = "Your apology hangs framed above my fireplace. It is not lit, being an underwater fireplace. It is the gesture that counts.",
                },
                intent = {
                    text_de = "Ich habe über Ihre „Absicht“ nachgedacht und einen zweiten Helm erworben. Er sitzt über dem ersten. Ich sehe nichts, aber mit Würde.",
                    text_en = "I have reflected on your “purpose” and acquired a second helmet. It sits on top of the first. I see nothing, but with dignity.",
                },
            },
        },
        {
            id = "FIN_M_IDLE_2", kind = "idle", play = GAME_ID,
            subject_de = "Expeditionsbericht, Tag 21",
            text_de = "Habe heute eine unbekannte Insel entdeckt und nach mir benannt. Sie hat sich bewegt. Es war eine Schildkröte. Der Name bleibt.",
            subject_en = "Expedition report, day 21",
            text_en = "Discovered an unknown island today and named it after myself. It moved. It was a turtle. The name stays.",
        },
        {
            id = "FIN_M_IDLE_3", kind = "idle", play = GAME_ID,
            subject_de = "Zur Aussprache",
            text_de = "Man schreibt es „Mrrgglton“, mit zwei R und zwei G. Mein Nachbar schreibt es mit drei. Wir sprechen nicht mehr miteinander.",
            subject_en = "On pronunciation",
            text_en = "It is spelled “Mrrgglton”, with two Rs and two Gs. My neighbour spells it with three. We are no longer on speaking terms.",
        },
        {
            id = "FIN_M_RIVAL", kind = "jealous", play = GAME_ID,
            subject_de = "Man munkelt so einiges",
            text_de = "Wie ich höre, verkehren Sie neuerdings bei „{game}“. Ich bin keineswegs gekränkt. Ich habe lediglich laut in den Tee geblubbert.",
            subject_en = "One hears things",
            text_en = "I am told you now frequent “{game}”. I am not offended in the least. I merely blubbered loudly into my tea.",
        },
        -- Briefwechsel mit dem Mutterschaf: Beschwerde, dessen Antwort (Games/AlienDefense/Letters.lua), Rückzug.
        {
            id = "FIN_M_SHEEP", kind = "story", needs = "SHP_M_LOSS", delayDays = 3, cooldownDays = 60,
            subject_de = "Beschwerde über ein Schaf",
            text_de = "Über meinem Strand schwebt ein Schaf. In einem Raumschiff. Es hat meine Seekarte gefressen und mich dabei angesehen. "
                .. "Ich verlange eine schriftliche Entschuldigung.",
            subject_en = "Complaint about a sheep",
            text_en = "There is a sheep hovering over my beach. In a spaceship. It ate my nautical chart and looked me in the eye while doing so. "
                .. "I demand a written apology.",
        },
        {
            id = "FIN_M_TRUCE", kind = "story", needs = "SHP_M_REPLY", delayDays = 3, cooldownDays = 60,
            subject_de = "Ich ziehe die Beschwerde zurück",
            text_de = "Das Schaf hat geantwortet. Ich habe den Brief dreimal gelesen und danach das Licht angelassen. Die Seekarte war ohnehin veraltet.",
            subject_en = "I withdraw my complaint",
            text_en = "The sheep has replied. I read the letter three times and left the light on afterwards. The chart was outdated anyway.",
        },
    },
})
