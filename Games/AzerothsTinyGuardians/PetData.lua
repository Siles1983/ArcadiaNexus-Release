-- ============================================================
--  Azeroth's Tiny Guardians – PetData.lua
--  Tierarten, gemalte Figuren, Namen und Titel
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.ATG_PetData = {}
local P = ArcadiaNexus.ATG_PetData

P.types = {
    MURLOC     = { localeKey = "pet_murloc",     defaultName = "Mrgl" },
    DRAGON     = { localeKey = "pet_dragon",     defaultName = "Ember" },
    UNDEAD     = { localeKey = "pet_undead",     defaultName = "Rotgrins" },
    MECHAGNOME = { localeKey = "pet_mechagnome", defaultName = "Bolts" },
    FROSTWOLF  = { localeKey = "pet_frostwolf",  defaultName = "Snowpaw" },
    QUILBOAR   = { localeKey = "pet_quilboar",   defaultName = "Spike" },
}

P.adoptionOrder = { "MURLOC", "DRAGON", "UNDEAD", "MECHAGNOME", "FROSTWOLF", "QUILBOAR" }

P.titles = {
    MURLOC = {
        default = "title_murloc_default",
        GREEDY = "title_murloc_greedy", PICKY = "title_murloc_picky",
        WARRIOR = "title_murloc_warrior", CLINGY = "title_murloc_clingy",
        HYPOCHONDRIAC = "title_murloc_hypochondriac", LAZY = "title_murloc_lazy",
        BALANCED = "title_murloc_balanced", PLAYFUL = "title_murloc_playful",
    },
    DRAGON = {
        default = "title_dragon_default",
        GREEDY = "title_dragon_greedy", PICKY = "title_dragon_picky",
        WARRIOR = "title_dragon_warrior", CLINGY = "title_dragon_clingy",
        HYPOCHONDRIAC = "title_dragon_hypochondriac", LAZY = "title_dragon_lazy",
        BALANCED = "title_dragon_balanced", PLAYFUL = "title_dragon_playful",
    },
    UNDEAD = {
        default = "title_undead_default",
        GREEDY = "title_undead_greedy", PICKY = "title_undead_picky",
        WARRIOR = "title_undead_warrior", CLINGY = "title_undead_clingy",
        HYPOCHONDRIAC = "title_undead_hypochondriac", LAZY = "title_undead_lazy",
        BALANCED = "title_undead_balanced", PLAYFUL = "title_undead_playful",
    },
    MECHAGNOME = {
        default = "title_mechagnome_default",
        GREEDY = "title_mechagnome_greedy", PICKY = "title_mechagnome_picky",
        WARRIOR = "title_mechagnome_warrior", CLINGY = "title_mechagnome_clingy",
        HYPOCHONDRIAC = "title_mechagnome_hypochondriac", LAZY = "title_mechagnome_lazy",
        BALANCED = "title_mechagnome_balanced", PLAYFUL = "title_mechagnome_playful",
    },
    FROSTWOLF = {
        default = "title_frostwolf_default",
        GREEDY = "title_frostwolf_greedy", PICKY = "title_frostwolf_picky",
        WARRIOR = "title_frostwolf_warrior", CLINGY = "title_frostwolf_clingy",
        HYPOCHONDRIAC = "title_frostwolf_hypochondriac", LAZY = "title_frostwolf_lazy",
        BALANCED = "title_frostwolf_balanced", PLAYFUL = "title_frostwolf_playful",
    },
    QUILBOAR = {
        default = "title_quilboar_default",
        GREEDY = "title_quilboar_greedy", PICKY = "title_quilboar_picky",
        WARRIOR = "title_quilboar_warrior", CLINGY = "title_quilboar_clingy",
        HYPOCHONDRIAC = "title_quilboar_hypochondriac", LAZY = "title_quilboar_lazy",
        BALANCED = "title_quilboar_balanced", PLAYFUL = "title_quilboar_playful",
    },
}

local function Label(key)
    local loc = ArcadiaNexus.GetLocaleTable and ArcadiaNexus.GetLocaleTable("AZEROTHTINYGUARDIANS") or {}
    return loc[key] or key
end

function P:GetTitleKey(petType, traitId)
    local byType = self.titles[petType]
    if not byType then return "title_default" end
    if traitId and byType[traitId] then return byType[traitId] end
    return byType.default or "title_default"
end

function P:GetTitle(petType, traitId)
    return Label(self:GetTitleKey(petType, traitId))
end

--- Ein Spruch zum Anlass, in der Sprache des Addons; das Wesen Erwachsener bringt eigene dazu.
function P:PickComment(petType, context, dominantTrait)
    local lang, pool = ArcadiaNexus.ActiveLocale == "deDE" and "de" or "en", {}
    local function Take(byContext)
        for _, line in ipairs(byContext and byContext[context] and byContext[context][lang] or {}) do pool[#pool + 1] = line end
    end
    Take(self.comments[petType])
    Take(self.traitComments[petType] and self.traitComments[petType][dominantTrait or ""])
    return pool[math.random(math.max(1, #pool))]
end

function P:IsValidType(petType)
    return petType ~= nil and self.types[petType] ~= nil
end

function P:GetDefaultName(petType)
    local info = self.types[petType]
    return info and info.defaultName or "Pet"
end

-- Gemalte Figuren (Quadrat 520, Sohlen auf 488): atg_<art>_<stufe>, dazu je ein schlafendes und ein frohes Gesicht (_sleep, _happy).
-- height: Anteil der Figur an der Bildhöhe; top, crop: Ausschnitt für kleine Symbole (Oberkante, Kantenlänge); spread: Breite der Schmutzflecken beim Waschen
local ASSETS = "Interface\\AddOns\\ArcadiaNexus\\Games\\AzerothsTinyGuardians\\assets\\"
P.FEET = 488 / 520
P.figure = {
    BABY  = { height = 0.565, top = 166, crop = 330, spread = 0.85 },
    YOUTH = { height = 0.757, top = 84, crop = 250, spread = 0.35 },
    ADULT = { height = 0.885, top = 18, crop = 290, spread = 0.60 },
}

--- Rückgabe: Bildpfad und Maße der Stufe, oder nil bei unbekannter Art.
function P:GetPainted(petType, stage)
    if not self:IsValidType(petType) then return nil end
    stage = self.figure[stage] and stage or "BABY"
    return ASSETS .. "atg_" .. petType:lower() .. "_" .. stage:lower(), self.figure[stage]
end

--- Kleines Bild eines Tiers setzen, die Figur füllt dabei die Fläche.
function P:SetIcon(tex, petType, stage)
    local path, figure = self:GetPainted(petType, stage)
    local half = figure.crop / 1040
    tex:SetTexture(path)
    tex:SetTexCoord(0.5 - half, 0.5 + half, figure.top / 520, (figure.top + figure.crop) / 520)
end
