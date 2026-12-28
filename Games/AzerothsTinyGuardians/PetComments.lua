--[[
    ArcadiaNexus – Games/AzerothsTinyGuardians/PetComments.lua
    Was die Tiere in der Sprechblase sagen, je Art und Anlass (de, en). Ausgewählt in PetData:PickComment.

    Anlässe: hungry, dirty, bored, tired (ein Bedürfnis ist niedrig), happy (alles gut), nach der Pflege feed, wash, ball,
    train, pet, sleep, dazu evolved. traitComments kommen bei Erwachsenen mit diesem Wesen dazu.
    Ton: Das Tier bittet, es macht nie Vorwürfe (docs/GDD/ATG/01_GDD.md). Höchstens rund 45 Zeichen, sonst wird die Blase zu hoch.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local P = ArcadiaNexus.ATG_PetData

local function T(de, en) return { de = de, en = en } end

P.comments = {
    MURLOC = {
        hungry  = T({ "Mrgl? (Fisch?)", "Mrgl mrgl! (Bauch ist leer!)" }, { "Mrgl? (Fish?)", "Mrgl mrgl! (Tummy empty!)" }),
        dirty   = T({ "Mrgl. (Das ist kein guter Schlamm.)", "Mrgl? (Wasser?)" }, { "Mrgl. (This is not the good mud.)", "Mrgl? (Water?)" }),
        bored   = T({ "Mrgl! (Spielen!)", "Mrrrgl. (So langweilig.)" }, { "Mrgl! (Play!)", "Mrrrgl. (So boring.)" }),
        tired   = T({ "Mrgl... *gähn*", "Mrr... (Augen schwer.)" }, { "Mrgl... *yawn*", "Mrr... (Eyes heavy.)" }),
        happy   = T({ "Mrgl mrgl mrgl!", "Mrgl! (Schönes Haus!)", "*blubbert zufrieden*" }, { "Mrgl mrgl mrgl!", "Mrgl! (Nice house!)", "*bubbles happily*" }),
        feed    = T({ "Mrgl! *schmatz*", "Mrgl? (Gibt es Nachschlag?)" }, { "Mrgl! *munch*", "Mrgl? (Any seconds?)" }),
        wash    = T({ "Mrgl! *blubb*", "Mrgl! (Noch mal!)" }, { "Mrgl! *blub*", "Mrgl! (Again!)" }),
        ball    = T({ "Mrgl! (Mein Ball!)", "Mrglglgl! (Hoch, hoch!)" }, { "Mrgl! (My ball!)", "Mrglglgl! (Up, up!)" }),
        train   = T({ "Mrgl! (Hast du das gesehen?)", "Mrgl, mrgl, mrgl! (Im Takt!)" }, { "Mrgl! (Did you see that?)", "Mrgl, mrgl, mrgl! (On the beat!)" }),
        pet     = T({ "Mrrrgl... (Ja, genau da.)", "Mrgl! (Du bist nett.)" }, { "Mrrrgl... (Yes, right there.)", "Mrgl! (You are nice.)" }),
        sleep   = T({ "Mrgl... zzz...", "Mrgl... (Bis morgen.)" }, { "Mrgl... zzz...", "Mrgl... (See you tomorrow.)" }),
        evolved = T({ "MRGLGLGLGL!", "Mrgl! (Ich bin größer als der Korb!)" }, { "MRGLGLGLGL!", "Mrgl! (I am bigger than the basket!)" }),
    },
    DRAGON = {
        hungry  = T({ "Mein Bauch grollt. Oder war das Donner?", "Ein kleiner Happen? Oder ein großer?" }, { "My tummy growls. Or was that thunder?", "A small bite? Or a big one?" }),
        dirty   = T({ "Meine Schuppen glänzen gar nicht mehr.", "Ist das Ruß? Von mir?" }, { "My scales have lost their shine.", "Is that soot? From me?" }),
        bored   = T({ "Spielst du mit mir?", "Ich habe alle Funken gezählt. Zweimal." }, { "Will you play with me?", "I counted all the sparks. Twice." }),
        tired   = T({ "*gähnt ein Rauchwölkchen*", "Meine Flügel sind so schwer..." }, { "*yawns a puff of smoke*", "My wings are so heavy..." }),
        happy   = T({ "Hier ist mein Hort. Du gehörst dazu.", "*flattert ein bisschen*", "Heute spucke ich nichts an. Versprochen." },
                    { "This is my hoard. You are part of it.", "*flutters a little*", "I won't scorch anything today. Promise." }),
        feed    = T({ "Schön knusprig!", "Beim nächsten Mal grille ich selbst." }, { "Nice and crispy!", "Next time I do the grilling." }),
        wash    = T({ "Das Wasser ist jetzt auch warm. Gern geschehen.", "Seht nur, wie ich funkle!" }, { "The water is warm now, too. You're welcome.", "Look how I sparkle!" }),
        ball    = T({ "Er fliegt! Fast so gut wie ich!", "Noch mal! Höher!" }, { "It flies! Almost as well as I do!", "Again! Higher!" }),
        train   = T({ "Das üben sonst nur die Großen!", "Hast du das gesehen? Mit Schwung!" }, { "Only the big ones practice that!", "Did you see that? With style!" }),
        pet     = T({ "Hinter dem Horn. Ja, genau da.", "Das kitzelt! Vorsicht, Funken!" }, { "Behind the horn. Yes, right there.", "That tickles! Careful, sparks!" }),
        sleep   = T({ "Weck mich, wenn es Gold gibt...", "Gute Nacht. Ich passe auf." }, { "Wake me if there is gold...", "Good night. I'll keep watch." }),
        evolved = T({ "Meine Flügel! Sie sind gewachsen!", "Ich glaube, die Decke war mal höher." }, { "My wings! They have grown!", "I think the ceiling used to be higher." }),
    },
    UNDEAD = {
        hungry  = T({ "Mein Magen knurrt. Schön, dass er noch da ist.", "Gehirn? Nein. Kekse?" }, { "My stomach growls. Good, it's still there.", "Brains? No. Cookies?" }),
        dirty   = T({ "Ich rieche. Diesmal mehr als sonst.", "Da wächst Moos. Darf es bleiben?" }, { "I smell. More than usual, this time.", "There is moss growing. Can it stay?" }),
        bored   = T({ "Mir ist sterbenslangweilig.", "Wollen wir etwas spielen? Ich habe ewig Zeit." }, { "I am bored to death.", "Shall we play? I have forever." }),
        tired   = T({ "Ich könnte ewig schlafen. Wieder.", "Mir fallen die Augen zu. Zum Glück nicht raus." }, { "I could sleep forever. Again.", "My eyes are falling shut. Not out, luckily." }),
        happy   = T({ "Heute fühle ich mich fast lebendig.", "Alles noch dran. Ein guter Tag.", "*summt ein Grablied, aber fröhlich*" },
                    { "I feel almost alive today.", "Nothing fell off. A good day.", "*hums a dirge, but cheerfully*" }),
        feed    = T({ "Schmeckt wie früher. Glaube ich.", "Köstlich. Es hat sich kaum gewehrt." }, { "Tastes like the old days. I think.", "Delicious. It hardly fought back." }),
        wash    = T({ "Vorsicht mit dem Ohr, das ist nur geliehen.", "So sauber war ich zuletzt zu Lebzeiten." }, { "Careful with the ear, it's only borrowed.", "I haven't been this clean since I was alive." }),
        ball    = T({ "Das war doch ein Ball? Gut.", "Ich halte ihn hoch. Und mich zusammen." }, { "That was a ball, right? Good.", "I keep it up. And myself together." }),
        train   = T({ "Totstellen kann ich schon.", "Es hat geknackt. Das soll so." }, { "I already know how to play dead.", "Something cracked. It's meant to." }),
        pet     = T({ "Oh. Warme Hände.", "Das ist nett. Bitte nichts abreißen." }, { "Oh. Warm hands.", "That's nice. Please don't pull anything off." }),
        sleep   = T({ "Ruhe sanft, sagt man wohl.", "Nur ein Nickerchen. Kein Begräbnis, bitte." }, { "Rest in peace, as they say.", "Just a nap. No funeral, please." }),
        evolved = T({ "Ich wachse? Das ist medizinisch interessant.", "Größer. Und fast alles gehört mir." }, { "I'm growing? How medically interesting.", "Bigger. And almost all of it is mine." }),
    },
    MECHAGNOME = {
        hungry  = T({ "Treibstoff niedrig. Kekse werden akzeptiert.", "Hinweis: Tank zu 90 % leer." }, { "Fuel low. Cookies accepted.", "Note: tank is 90% empty." }),
        dirty   = T({ "Fremdkörper im Getriebe. Vermutlich Krümel.", "Reinigung empfohlen. Bitte ohne Drahtbürste." }, { "Foreign object in gears. Probably crumbs.", "Cleaning advised. No wire brush, please." }),
        bored   = T({ "Spaßpegel unter Sollwert.", "Suche Mitspieler... Du wurdest gefunden." }, { "Fun level below target.", "Searching for playmate... Found you." }),
        tired   = T({ "Feder fast abgelaufen...", "Bitte aufziehen. Oder ins Körbchen legen." }, { "Spring almost wound down...", "Please wind me up. Or tuck me in." }),
        happy   = T({ "Alle Zahnräder drehen sich in die richtige Richtung.", "Zufriedenheit: 100 %. Zweimal gemessen.", "*tickt fröhlich*" },
                    { "All gears are turning the right way.", "Contentment: 100%. Measured twice.", "*ticks cheerfully*" }),
        feed    = T({ "Energiezufuhr: köstlich.", "Tank gefüllt. Rülpsventil geöffnet." }, { "Energy intake: delicious.", "Tank full. Burp valve open." }),
        wash    = T({ "Poliert! Ich kann mich in mir selbst sehen.", "Hinweis: Bart noch feucht." }, { "Polished! I can see myself in myself.", "Note: beard still damp." }),
        ball    = T({ "Flugbahn berechnet. Trotzdem gestaunt.", "Ball erkannt. Freude eingeleitet." }, { "Trajectory calculated. Still amazed.", "Ball detected. Joy initiated." }),
        train   = T({ "Bewegungsablauf gespeichert.", "Taktgeber justiert. Klick, klack, klick." }, { "Movement sequence saved.", "Timing adjusted. Click, clack, click." }),
        pet     = T({ "Berührung erkannt. Bitte fortsetzen.", "Warnung: Herzkammer wird warm." }, { "Touch detected. Please continue.", "Warning: heart chamber getting warm." }),
        sleep   = T({ "Ruhemodus. Träume werden geladen...", "Gute Nacht. *klick*" }, { "Sleep mode. Loading dreams...", "Good night. *click*" }),
        evolved = T({ "Umbau abgeschlossen. Eine Schraube blieb übrig.", "Neue Version installiert: Ich, nur größer." }, { "Rebuild complete. One screw left over.", "New version installed: me, but bigger." }),
    },
    FROSTWOLF = {
        hungry  = T({ "*schaut dich an, dann den Napf*", "Wuff? (Knochen?)" }, { "*looks at you, then at the bowl*", "Woof? (Bone?)" }),
        dirty   = T({ "Ich war im Matsch. Es war herrlich.", "*kratzt sich am Ohr*" }, { "I was in the mud. It was glorious.", "*scratches an ear*" }),
        bored   = T({ "*stupst dich mit der Nase an*", "Rennen wir? Rennen wir jetzt?" }, { "*nudges you with its nose*", "Shall we run? Shall we run now?" }),
        tired   = T({ "*gähnt mit allen Zähnen*", "Meine Pfoten sind schon eingeschlafen." }, { "*yawns with all its teeth*", "My paws are already asleep." }),
        happy   = T({ "*wedelt mit dem ganzen Wolf*", "Du und ich, das ist ein Rudel.", "Awuuu! (Nur zum Spaß.)" },
                    { "*wags the entire wolf*", "You and me, that's a pack.", "Awooo! (Just for fun.)" }),
        feed    = T({ "Weg! Alles weg! War das lecker?", "*leckt den Napf blank*" }, { "Gone! All gone! Was it tasty?", "*licks the bowl clean*" }),
        wash    = T({ "*schüttelt sich, genau neben dir*", "Jetzt rieche ich nach Blumen. Na gut." }, { "*shakes itself, right next to you*", "Now I smell like flowers. Oh well." }),
        ball    = T({ "Ball! Ball! Ball!", "Ich gebe ihn wieder her. Vielleicht." }, { "Ball! Ball! Ball!", "I'll give it back. Maybe." }),
        train   = T({ "War das gut? Gibt es dafür etwas?", "Ich kann das! Guck! Guck!" }, { "Was that good? Do I get something?", "I can do it! Look! Look!" }),
        pet     = T({ "*lehnt sich an dich*", "Nicht aufhören. Nie mehr." }, { "*leans against you*", "Don't stop. Ever." }),
        sleep   = T({ "*dreht sich dreimal im Kreis*", "Wuff... *die Pfoten zucken*" }, { "*turns around three times*", "Woof... *paws twitching*" }),
        evolved = T({ "Awuuuu! Das klang schon richtig groß!", "Mein Schwanz ist jetzt weiter weg." }, { "Awoooo! That sounded really big!", "My tail is farther away now." }),
    },
    QUILBOAR = {
        hungry  = T({ "Grunz? (Wurzel?)", "Mein Bauch grunzt lauter als ich." }, { "Grunt? (Roots?)", "My tummy grunts louder than I do." }),
        dirty   = T({ "Das ist guter Schlamm. Aber viel davon.", "In den Stacheln steckt noch ein Blatt. Und Käse." }, { "This is good mud. But a lot of it.", "There's a leaf in my quills. And cheese." }),
        bored   = T({ "Grunz. Ich habe den Boden fertig gewühlt.", "Spielen? Ich piekse auch nicht. Fast nicht." }, { "Grunt. I finished digging up the floor.", "Play? I won't prick you. Hardly." }),
        tired   = T({ "*gähnt, die Stacheln hängen*", "Nur kurz hinlegen. Auf den Bauch." }, { "*yawns, quills drooping*", "Just a short lie-down. On my belly." }),
        happy   = T({ "Grunz grunz! *schnaubt zufrieden*", "Hier riecht es nach Zuhause.", "Die Stacheln sitzen heute gut." },
                    { "Grunt grunt! *snorts happily*", "It smells like home here.", "My quills look good today." }),
        feed    = T({ "Mampf! Mit Erde schmeckt es noch besser.", "Grunz! Den Teller auch?" }, { "Munch! It's even better with dirt.", "Grunt! The plate, too?" }),
        wash    = T({ "Sauber. Wo ist die nächste Pfütze?", "Der Schwamm ist jetzt ein Sieb. Tut mir leid." }, { "Clean. Where's the next puddle?", "The sponge is a sieve now. Sorry." }),
        ball    = T({ "Mit der Nase! Nicht mit den Stacheln!", "Er lebt noch! Guter Ball!" }, { "With the nose! Not the quills!", "It's still alive! Good ball!" }),
        train   = T({ "Grunz! Elegant, oder?", "Der Boden hat gewackelt. Das war ich." }, { "Grunt! Elegant, right?", "The floor shook. That was me." }),
        pet     = T({ "Immer mit dem Strich, nie dagegen!", "Grunz... *stupst deine Hand*" }, { "Always with the quills, never against!", "Grunt... *nudges your hand*" }),
        sleep   = T({ "Grunz... schnarch...", "Die Decke bleibt an mir hängen. Praktisch." }, { "Grunt... snore...", "The blanket sticks to me. Handy." }),
        evolved = T({ "GRUNZ! Mehr Stacheln!", "Ich bin groß! Wo ist der Schlamm für Große?" }, { "GRUNT! More quills!", "I'm big! Where's the mud for big ones?" }),
    },
}

P.traitComments = {
    MURLOC = { GREEDY = {
        hungry = T({ "Mrgl! (Zweites Frühstück!)" }, { "Mrgl! (Second breakfast!)" }),
        feed   = T({ "Mrgl! (Und jetzt der Nachtisch.)" }, { "Mrgl! (And now dessert.)" }),
    } },
    DRAGON = { WARRIOR = {
        train = T({ "Für Azeroth! Und für den Applaus!" }, { "For Azeroth! And for the applause!" }),
        happy = T({ "Ich bewache die Stube. Der Teppich ist sicher." }, { "I guard this room. The rug is safe." }),
    } },
    UNDEAD = { LAZY = {
        tired = T({ "Bewegung wird überschätzt." }, { "Moving is overrated." }),
        sleep = T({ "Endlich. Das kann ich am besten." }, { "Finally. This is what I do best." }),
    } },
    MECHAGNOME = { BALANCED = {
        happy = T({ "Alle Werte in der Mitte. Wunderschön." }, { "All values in the middle. Beautiful." }),
    } },
    FROSTWOLF = { CLINGY = {
        pet   = T({ "Du bleibst heute hier. Ich habe entschieden." }, { "You're staying today. I have decided." }),
        happy = T({ "Du bist da! Du warst kurz nicht da!" }, { "You're here! You were gone for a moment!" }),
    } },
    QUILBOAR = { PICKY = {
        dirty = T({ "Das ist der falsche Schlamm." }, { "This is the wrong kind of mud." }),
        wash  = T({ "Hinter dem linken Ohr fehlt noch etwas." }, { "You missed a spot behind the left ear." }),
    } },
}
