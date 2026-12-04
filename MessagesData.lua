-- Souls of Azeroth - messages au sol : modèles, mots et textes d'interface.
--
-- IMPORTANT : les messages circulent entre joueurs sous forme de numéros
-- (modèle, catégorie, mot). Ne jamais réordonner ni supprimer une entrée :
-- ajouter uniquement à la fin de chaque liste, sinon les messages déjà
-- écrits changeraient de sens.

local _, ns = ...

-- { anglais, français } ; %s = le mot choisi
local TEMPLATES = {
    { "%s ahead",                 "%s plus loin" },
    { "No %s ahead",              "Pas de %s plus loin" },
    { "%s required ahead",        "%s requis plus loin" },
    { "Be wary of %s",            "Méfie-toi : %s" },
    { "Try %s",                   "Essaie : %s" },
    { "Could this be %s?",        "Serait-ce : %s ?" },
    { "If only I had %s...",      "Si seulement j'avais : %s..." },
    { "Visions of %s...",         "Visions : %s..." },
    { "Time for %s",              "L'heure est venue : %s" },
    { "%s",                       "%s" },
    { "%s!",                      "%s !" },
    { "%s?",                      "%s ?" },
    { "Didn't expect %s...",      "Je ne m'attendais pas à ça : %s..." },
    { "Why is it always %s?",     "Pourquoi toujours : %s ?" },
    { "Praise the %s!",           "Louez : %s !" },
    { "Ahh, %s...",               "Ahh, %s..." },
    { "Still no %s...",           "Toujours pas de %s..." },
    { "Seek %s",                  "Cherche : %s" },
    { "Behold, %s!",              "Contemple : %s !" },
    { "Fear %s",                  "Crains : %s" },
}

local CATEGORIES = {
    {
        name = { "Creatures", "Créatures" },
        words = {
            { "enemy", "ennemi" }, { "monster", "monstre" }, { "elite", "élite" },
            { "rare", "rare" }, { "boss", "boss" }, { "murloc", "murloc" },
            { "kobold", "kobold" }, { "gnoll", "gnoll" }, { "ogre", "ogre" },
            { "dragon", "dragon" }, { "undead", "mort-vivant" }, { "demon", "démon" },
            { "spider", "araignée" }, { "ambush", "embuscade" }, { "patrol", "patrouille" },
            { "pack of wolves", "meute de loups" },
        },
    },
    {
        name = { "People", "Personnes" },
        words = {
            { "adventurer", "aventurier" }, { "hero", "héros" }, { "healer", "soigneur" },
            { "tank", "tank" }, { "rogue", "voleur" }, { "mage", "mage" },
            { "hunter", "chasseur" }, { "friend", "ami" }, { "liar", "menteur" },
            { "fool", "idiot" }, { "Leeroy", "Leeroy" }, { "gnome", "gnome" },
        },
    },
    {
        name = { "Places & things", "Lieux et objets" },
        words = {
            { "chest", "coffre" }, { "treasure", "trésor" }, { "loot", "butin" },
            { "gold", "or" }, { "quest", "quête" }, { "herb", "herbe" },
            { "ore", "minerai" }, { "inn", "auberge" }, { "flight master", "maître de vol" },
            { "shortcut", "raccourci" }, { "hidden path", "passage secret" }, { "cave", "grotte" },
            { "bridge", "pont" }, { "ledge", "corniche" }, { "trap", "piège" },
            { "dead end", "cul-de-sac" }, { "water", "eau" }, { "mailbox", "boîte aux lettres" },
        },
    },
    {
        name = { "Actions", "Actions" },
        words = {
            { "jumping", "sauter" }, { "running", "courir" }, { "stealth", "furtivité" },
            { "mounting up", "monture" }, { "fishing", "pêcher" }, { "patience", "patience" },
            { "attacking", "attaquer" }, { "retreating", "battre en retraite" }, { "kiting", "kiter" },
            { "crowd control", "contrôle de foule" }, { "resting", "se reposer" }, { "dancing", "danser" },
            { "hiding", "se cacher" }, { "praying", "prier" },
        },
    },
    {
        name = { "Concepts", "Concepts" },
        words = {
            { "courage", "courage" }, { "hope", "espoir" }, { "despair", "désespoir" },
            { "death", "mort" }, { "life", "vie" }, { "light", "lumière" },
            { "shadow", "ombre" }, { "grace", "grâce" }, { "fortune", "fortune" },
            { "sorrow", "chagrin" }, { "victory", "victoire" }, { "defeat", "défaite" },
            { "sun", "soleil" }, { "regret", "regret" }, { "beauty", "beauté" },
            { "sleep", "sommeil" },
        },
    },
}

local UI = {
    en = {
        writeTitle  = "Write a message",
        template    = "Template",
        category    = "Category",
        word        = "Word",
        write       = "Write",
        cancel      = "Cancel",
        close       = "Close",
        appraise    = "Appraise",
        delete      = "Delete",
        glyph       = "Message",
        glyphHint   = "Click to read",
        rating      = "Appraised %d time(s)",
        yours       = "(your message)",
        written     = "message written.",
        deleted     = "message deleted.",
        appraisedTitle = "MESSAGE APPRAISED",
        errDisabled = "messages are disabled (/souls config).",
        errPosition = "messages can only be written outdoors.",
        errCooldown = "wait a moment before writing another message.",
        stats       = "%d message(s) known on this realm, %d written by you.",
    },
    fr = {
        writeTitle  = "Écrire un message",
        template    = "Modèle",
        category    = "Catégorie",
        word        = "Mot",
        write       = "Écrire",
        cancel      = "Annuler",
        close       = "Fermer",
        appraise    = "Apprécier",
        delete      = "Supprimer",
        glyph       = "Message",
        glyphHint   = "Clic : lire",
        rating      = "Apprécié %d fois",
        yours       = "(votre message)",
        written     = "message écrit.",
        deleted     = "message supprimé.",
        appraisedTitle = "MESSAGE APPRÉCIÉ",
        errDisabled = "les messages sont désactivés (/souls config).",
        errPosition = "les messages ne peuvent être écrits qu'en extérieur.",
        errCooldown = "patientez un instant avant d'écrire un autre message.",
        stats       = "%d message(s) connus sur ce royaume, dont %d écrits par vous.",
    },
}

local function LangIndex()
    return (ns.Lang and ns.Lang() == "fr") and 2 or 1
end

local Data = {}
ns.MsgData = Data

Data.NUM_TEMPLATES = #TEMPLATES
Data.NUM_CATEGORIES = #CATEGORIES

function Data.NumWords(cat)
    local c = CATEGORIES[cat]
    return c and #c.words or 0
end

function Data.Valid(tpl, cat, word)
    return type(tpl) == "number" and TEMPLATES[tpl] ~= nil
       and type(cat) == "number" and CATEGORIES[cat] ~= nil
       and type(word) == "number" and CATEGORIES[cat].words[word] ~= nil
end

function Data.TemplateText(tpl)
    return TEMPLATES[tpl][LangIndex()]
end

function Data.CategoryName(cat)
    return CATEGORIES[cat].name[LangIndex()]
end

function Data.Word(cat, word)
    return CATEGORIES[cat].words[word][LangIndex()]
end

function Data.Text(tpl, cat, word)
    if not Data.Valid(tpl, cat, word) then return "?" end
    return string.format(Data.TemplateText(tpl), Data.Word(cat, word))
end

function Data.UI(key)
    local lang = (LangIndex() == 2) and "fr" or "en"
    return UI[lang][key] or UI.en[key] or key
end
