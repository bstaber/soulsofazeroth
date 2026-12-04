-- Souls of Azeroth - textes affichés à l'écran
-- Chaque entrée peut avoir une version "ds" (Dark Souls) et "er" (Elden Ring).

local _, ns = ...

ns.L = {
    fr = {
        death      = { ds = "VOUS ÊTES MORT",      er = "VOUS ÊTES MORT" },
        boss       = { ds = "VICTOIRE ACQUISE",    er = "GRAND ENNEMI ABATTU" },
        great      = { ds = "VICTOIRE ACQUISE",    er = "GRAND ENNEMI ABATTU" },
        enemy      = { ds = "ENNEMI VAINCU",       er = "ENNEMI ABATTU" },
        rest       = { ds = "FEU ALLUMÉ",          er = "SITE DE GRÂCE DÉCOUVERT" },
        retrieved  = { ds = "ÂMES RÉCUPÉRÉES",     er = "RUNES RÉCUPÉRÉES" },
        level      = { ds = "NIVEAU %d",           er = "NIVEAU %d" },
        levelSub   = { ds = "Votre âme se renforce", er = "La grâce guide vos pas" },
        newArea    = "Nouvelle région découverte",
        activate   = "SOULS OF AZEROTH",
        activateSub = "Le mode Souls est activé",
        -- chat
        enabled    = "activé.",
        disabled   = "désactivé.",
        musicOn    = "musique activée (fichiers dans sounds\\music\\).",
        musicOff   = "musique désactivée.",
        sfxOn      = "bruitages activés.",
        sfxOff     = "bruitages désactivés.",
        styleSet   = "style : %s",
        langSet    = "langue : %s",
        unknownTest = "test inconnu. Choix : %s",
    },
    en = {
        death      = { ds = "YOU DIED",            er = "YOU DIED" },
        boss       = { ds = "VICTORY ACHIEVED",    er = "GREAT ENEMY FELLED" },
        great      = { ds = "VICTORY ACHIEVED",    er = "GREAT ENEMY FELLED" },
        enemy      = { ds = "ENEMY DEFEATED",      er = "ENEMY FELLED" },
        rest       = { ds = "BONFIRE LIT",         er = "SITE OF GRACE DISCOVERED" },
        retrieved  = { ds = "SOULS RETRIEVED",     er = "RUNES RECOVERED" },
        level      = { ds = "LEVEL %d",            er = "LEVEL %d" },
        levelSub   = { ds = "Your soul grows stronger", er = "Grace guides your steps" },
        newArea    = "New region discovered",
        activate   = "SOULS OF AZEROTH",
        activateSub = "Souls mode enabled",
        enabled    = "enabled.",
        disabled   = "disabled.",
        musicOn    = "music enabled (files in sounds\\music\\).",
        musicOff   = "music disabled.",
        sfxOn      = "sound effects enabled.",
        sfxOff     = "sound effects disabled.",
        styleSet   = "style: %s",
        langSet    = "language: %s",
        unknownTest = "unknown test. Options: %s",
    },
}
