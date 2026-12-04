-- Souls of Azeroth
-- Une touche Dark Souls / Elden Ring dans WoW: Forever.
-- Commande : /souls  (voir /souls help)

local ADDON, ns = ...

-- Commande de secours : remplacée en fin de fichier. Si le chargement
-- échoue avant, /souls le signale au lieu d'être une commande inconnue.
SLASH_SOULSOFAZEROTH1 = "/souls"
SlashCmdList["SOULSOFAZEROTH"] = function()
    print("|cffe8d08aSouls of Azeroth|r : load error / erreur de chargement (/console scriptErrors 1, /reload)")
end

------------------------------------------------------------------------
-- Réglages
------------------------------------------------------------------------
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\"
local DEFAULT_FONT = "Fonts\\MORPHEUS.TTF"           -- police gothique fournie avec WoW
local CUSTOM_FONT  = MEDIA .. "fonts\\title.ttf"       -- optionnelle (ex. Optimus Princeps)

local defaults = {
    enabled = true,
    lang = "auto",      -- "auto", "fr" ou "en"
    style = "mix",      -- "ds", "er" ou "mix"
    sfx = true,
    music = false,      -- à activer une fois les fichiers de musique en place
    -- chaque fonctionnalité peut être désactivée (page d'options, /souls config)
    features = {
        death = true, retrieved = true, boss = true, elite = true, rest = true,
        level = true, zone = true, summon = true, hello = true,
        praise = true, parry = true, estus = true, lowhealth = true, messages = true,
    },
}

local LOAD_DELAY   = 4     -- secondes d'attente après un écran de chargement
local REST_COOLDOWN = 120  -- secondes minimum entre deux bannières de repos
local MAX_QUEUE    = 4     -- bannières en attente au maximum
local MAX_WAIT     = 8     -- une bannière en attente depuis plus longtemps est abandonnée
local MAX_TRACKED  = 200   -- ennemis notables mémorisés au maximum

local DB, CharDB

local COLORS = {
    red  = { 0.62, 0.06, 0.06 },
    gold = { 0.93, 0.82, 0.55 },
    pale = { 0.95, 0.92, 0.85 },
}

-- Sons intégrés de WoW utilisés si un fichier .ogg est absent
local KIT = SOUNDKIT or {}
local FALLBACK = {
    you_died  = KIT.RAID_WARNING,
    victory   = KIT.READY_CHECK,
    felled    = KIT.READY_CHECK,
    bonfire   = KIT.IG_QUEST_LIST_COMPLETE,
    grace     = KIT.IG_QUEST_LIST_COMPLETE,
    retrieved = KIT.IG_QUEST_LIST_COMPLETE,
    levelup   = nil,                      -- WoW joue déjà son propre son
    new_area  = nil,
    activate  = KIT.READY_CHECK,
}

------------------------------------------------------------------------
-- Utilitaires
------------------------------------------------------------------------
local function Print(msg)
    print("|cffe8d08aSouls of Azeroth|r : " .. tostring(msg))
end

local function Lang()
    local l = DB and DB.lang or "auto"
    if l == "auto" then
        local loc = GetLocale and GetLocale() or "enUS"
        l = (loc:sub(1, 2) == "fr") and "fr" or "en"
    end
    return l
end

local function Style()
    local s = DB and DB.style or "mix"
    if s == "mix" then
        return (math.random(2) == 1) and "ds" or "er"
    end
    return s
end

local function T(key, style)
    local tbl = ns.L[Lang()] or ns.L.en
    local v = tbl[key]
    if v == nil then v = ns.L.en[key] end
    if type(v) == "table" then v = v[style or "ds"] or v.ds end
    return v or key
end

-- Erreurs : transmises au gestionnaire d'erreurs standard (BugSack,
-- scriptErrors) une fois par source, et toutes affichées en mode debug.
local reportedErrors = {}
local function ReportError(where, err)
    if DB and DB.debug then
        Print(string.format(T("errorMsg"), where, tostring(err)))
    end
    if reportedErrors[where] then return end
    reportedErrors[where] = true
    local handler = geterrorhandler and geterrorhandler()
    if handler then handler(ADDON .. " (" .. where .. "): " .. tostring(err)) end
end

-- Remplacement d'un son par un autre, appliqué avant de jouer. Ce client ne
-- signale pas toujours un fichier manquant : un son absent doit donc être
-- remplacé ici, par ex. { felled = "victory", grace = "bonfire" }.
local SOUND_ALIASES = {}

-- fonctionnalité active ? (addon activé et case cochée dans les options)
local function On(feature)
    return DB.enabled and DB.features[feature] ~= false
end

local function PlaySfx(name)
    if not DB.sfx or not name then return end
    name = SOUND_ALIASES[name] or name
    local ok, willPlay = pcall(PlaySoundFile, MEDIA .. "sounds\\" .. name .. ".ogg", "Master")
    if ok and willPlay then return end
    local kit = FALLBACK[name]
    if kit then pcall(PlaySound, kit, "Master") end
end

local function InInstance()
    local inInstance, kind = IsInInstance()
    return inInstance and (kind == "party" or kind == "raid" or kind == "scenario")
end

-- Identifiant de zone indépendant de la langue du client (mapID),
-- avec repli sur le nom de la zone si la carte est inconnue.
local MAP_TYPE_DUNGEON = (Enum and Enum.UIMapType and Enum.UIMapType.Dungeon) or 4

local function ZoneKey(name)
    if not (C_Map and C_Map.GetBestMapForUnit) then return name end
    local ok, key = pcall(function()
        local id = C_Map.GetBestMapForUnit("player")
        local info = id and C_Map.GetMapInfo(id)
        -- remonte des micro-cartes (grottes, étages) vers la zone parente
        while info and info.mapType and info.mapType > MAP_TYPE_DUNGEON
              and info.parentMapID and info.parentMapID > 0 do
            info = C_Map.GetMapInfo(info.parentMapID)
        end
        return info and info.mapID
    end)
    return (ok and key) or name
end

------------------------------------------------------------------------
-- Bannière plein écran (façon "YOU DIED")
------------------------------------------------------------------------
local BANNER_HEIGHT = 190
local banner = CreateFrame("Frame", ADDON .. "Banner", UIParent)
banner:SetFrameStrata("FULLSCREEN_DIALOG")
banner:SetPoint("LEFT", UIParent, "LEFT", 0, 90)
banner:SetPoint("RIGHT", UIParent, "RIGHT", 0, 90)
banner:SetHeight(BANNER_HEIGHT)
banner:EnableMouse(false)
banner:Hide()

-- Deux "looks" :
--   ds : bande noire étroite et dense, couleurs ternes, sobre ;
--   er : bande plus large et douce, or plus chaud.
local LOOKS = {
    ds = {
        band = 78, bandAlpha = 0.82,
        colors = { red = { 0.55, 0.04, 0.04 }, gold = { 0.90, 0.80, 0.56 }, pale = { 0.92, 0.90, 0.84 } },
    },
    er = {
        band = 112, bandAlpha = 0.62,
        colors = { red = { 0.70, 0.09, 0.06 }, gold = { 1.00, 0.86, 0.50 }, pale = { 0.97, 0.93, 0.82 } },
    },
}

local band = banner:CreateTexture(nil, "BACKGROUND")
band:SetPoint("LEFT", banner, "LEFT")
band:SetPoint("RIGHT", banner, "RIGHT")

local function MakeFade(isTop)
    local t = banner:CreateTexture(nil, "BACKGROUND")
    if isTop then
        t:SetPoint("TOPLEFT", banner, "TOPLEFT")
        t:SetPoint("BOTTOMRIGHT", band, "TOPRIGHT")
    else
        t:SetPoint("TOPLEFT", band, "BOTTOMLEFT")
        t:SetPoint("BOTTOMRIGHT", banner, "BOTTOMRIGHT")
    end
    t:SetColorTexture(1, 1, 1, 1)
    return t
end
local fadeTop, fadeBottom = MakeFade(true), MakeFade(false)

local function SetFadeGradient(t, isTop, alpha)
    local dark, clear = CreateColor(0, 0, 0, alpha), CreateColor(0, 0, 0, 0)
    -- VERTICAL : 1re couleur en bas, 2e en haut
    local ok = pcall(t.SetGradient, t, "VERTICAL", isTop and dark or clear, isTop and clear or dark)
    if not ok then t:SetColorTexture(0, 0, 0, alpha * 0.4) end
end

local function SetBand(height, alpha)
    local inset = (BANNER_HEIGHT - height) / 2
    band:SetPoint("TOP", banner, "TOP", 0, -inset)
    band:SetPoint("BOTTOM", banner, "BOTTOM", 0, inset)
    band:SetColorTexture(0, 0, 0, alpha)
    SetFadeGradient(fadeTop, true, alpha)
    SetFadeGradient(fadeBottom, false, alpha)
end

local textFrame = CreateFrame("Frame", nil, banner)
textFrame:SetAllPoints(banner)

local title = textFrame:CreateFontString(nil, "OVERLAY")
title:SetPoint("CENTER", textFrame, "CENTER", 0, 8)
title:SetShadowOffset(2, -2)
title:SetShadowColor(0, 0, 0, 1)

local subtitle = textFrame:CreateFontString(nil, "OVERLAY")
subtitle:SetPoint("TOP", title, "BOTTOM", 0, -10)
subtitle:SetShadowOffset(1, -1)
subtitle:SetShadowColor(0, 0, 0, 1)

-- Polices. Sur ce client, SetFont lève une erreur si le fichier n'existe
-- pas : chaque police est essayée sous pcall, et les échecs sont retenus.
-- Optimus Princeps SemiBold (fonts\title.ttf) n'a pas certaines minuscules
-- accentuées : un texte qui en contient s'affiche en Morpheus.
local TITLE_FONTS = { CUSTOM_FONT, DEFAULT_FONT, STANDARD_TEXT_FONT }
local PLAIN_FONTS = { DEFAULT_FONT, STANDARD_TEXT_FONT }
local CUSTOM_MISSING = { "é", "ê", "è", "ë", "ô", "î", "ï", "ù", "û", "ü", "ÿ", "œ", "Œ", "Ÿ" }
local badFont = {}

local function CustomFontCanShow(text)
    if not text then return true end
    for _, ch in ipairs(CUSTOM_MISSING) do
        if text:find(ch, 1, true) then return false end
    end
    return true
end

local function ApplyFont(fs, size, text)
    local list = CustomFontCanShow(text) and TITLE_FONTS or PLAIN_FONTS
    for _, path in ipairs(list) do
        if not badFont[path] then
            local ok, res = pcall(fs.SetFont, fs, path, size, "")
            if ok and res ~= false then return end
            badFont[path] = true
        end
    end
end
ApplyFont(subtitle, 20)

local function SetScaleRange(anim, from, to)
    if anim.SetScaleFrom then
        anim:SetScaleFrom(from, from); anim:SetScaleTo(to, to)
    else
        anim:SetFromScale(from, from); anim:SetToScale(to, to)
    end
end

-- Animations : fondu entrant, maintien, fondu sortant + léger zoom
local fadeGroup = banner:CreateAnimationGroup()
local fadeIn = fadeGroup:CreateAnimation("Alpha")
fadeIn:SetFromAlpha(0); fadeIn:SetToAlpha(1); fadeIn:SetOrder(1)
local fadeOut = fadeGroup:CreateAnimation("Alpha")
fadeOut:SetFromAlpha(1); fadeOut:SetToAlpha(0); fadeOut:SetOrder(2)
fadeGroup:SetToFinalAlpha(true)

local zoomGroup = textFrame:CreateAnimationGroup()
local zoom = zoomGroup:CreateAnimation("Scale")
SetScaleRange(zoom, 0.94, 1.0)
zoom:SetOrigin("CENTER", 0, 0)
zoomGroup:SetToFinalAlpha(true)

-- Assombrissement de tout l'écran derrière la bannière (YOU DIED)
local SHADE_ALPHA = 0.65
local shade = CreateFrame("Frame", nil, UIParent)
shade:SetFrameStrata("FULLSCREEN")
shade:SetAllPoints(UIParent)
shade:EnableMouse(false)
shade:Hide()
local shadeTex = shade:CreateTexture(nil, "BACKGROUND")
shadeTex:SetAllPoints(shade)
shadeTex:SetColorTexture(0, 0, 0, SHADE_ALPHA)
local shadeGroup = shade:CreateAnimationGroup()
local shadeIn = shadeGroup:CreateAnimation("Alpha")
shadeIn:SetFromAlpha(0); shadeIn:SetToAlpha(1); shadeIn:SetOrder(1)
local shadeOut = shadeGroup:CreateAnimation("Alpha")
shadeOut:SetFromAlpha(1); shadeOut:SetToAlpha(0); shadeOut:SetOrder(2)
shadeGroup:SetToFinalAlpha(true)
shadeGroup:SetScript("OnFinished", function() shade:Hide() end)

local function HideShade()
    shadeGroup:Stop()
    shade:Hide()
end

-- File d'attente. Les bannières "urgentes" (mort, boss) passent devant :
-- elles interrompent une bannière ordinaire et vident la file.
local queue, current = {}, nil
local token = 0
local testMode = false
local ShowNext

local function Done(t)
    if not current or t ~= token then return end
    banner:Hide()
    current = nil
    ShowNext()
end

fadeGroup:SetScript("OnFinished", function() Done(token) end)

local function Interrupt()
    token = token + 1 -- invalide le filet de sécurité de la bannière en cours
    current = nil
    fadeGroup:Stop(); zoomGroup:Stop()
    banner:Hide()
    HideShade()
end

local function IsStale(b)
    return not (b.keep or b.urgent) and (GetTime() - b.queuedAt > MAX_WAIT)
end

function ShowNext()
    if current then return end
    local b = table.remove(queue, 1)
    while b and IsStale(b) do b = table.remove(queue, 1) end
    if not b then return end
    current = b

    local look = LOOKS[b.look] or LOOKS.ds
    local c = look.colors[b.color or "gold"] or COLORS[b.color or "gold"]
    local size = b.size or 60
    SetBand(look.band, look.bandAlpha)

    ApplyFont(title, size, b.title)
    title:SetText(b.title or "")
    title:SetTextColor(c[1], c[2], c[3])
    ApplyFont(subtitle, 20, b.subtitle)
    subtitle:SetText(b.subtitle or "")
    subtitle:SetTextColor(0.85, 0.82, 0.75)

    local fIn, hold, fOut = b.fadeIn or 0.6, b.hold or 2.2, b.fadeOut or 1.0
    fadeIn:SetDuration(fIn)
    fadeOut:SetDuration(fOut)
    fadeOut:SetStartDelay(hold)
    zoom:SetDuration(fIn + hold + fOut)

    banner:SetAlpha(0) -- le fondu part de 0 : évite un flash d'une image
    banner:Show()
    fadeGroup:Stop(); zoomGroup:Stop()
    fadeGroup:Play(); zoomGroup:Play()

    if b.darken then
        shadeIn:SetDuration(fIn)
        shadeOut:SetDuration(fOut)
        shadeOut:SetStartDelay(hold)
        shadeGroup:Stop()
        shade:SetAlpha(0)
        shade:Show()
        shadeGroup:Play()
    else
        HideShade()
    end

    -- filet de sécurité si l'animation ne signale pas sa fin
    token = token + 1
    local myToken = token
    C_Timer.After(fIn + hold + fOut + 0.5, function() Done(myToken) end)

    PlaySfx(b.sound)
end

local function Show(b)
    b.queuedAt = GetTime()
    if testMode then b.keep, b.urgent = true, nil end

    if b.urgent then
        for i = #queue, 1, -1 do
            if not queue[i].urgent then table.remove(queue, i) end
        end
        if current and not current.urgent then Interrupt() end
    elseif not b.keep and #queue >= MAX_QUEUE then
        return
    end

    queue[#queue + 1] = b
    ShowNext()
end

local function ClearBanners()
    wipe(queue)
    if current then Interrupt() end
end

------------------------------------------------------------------------
-- Les moments "Souls"
------------------------------------------------------------------------
local Moments = {}

function Moments.death()
    Show({ title = T("death"), color = "red", look = Style(), size = 86, urgent = true, darken = true,
           fadeIn = 1.4, hold = 3.2, fadeOut = 1.6, sound = "you_died" })
end

function Moments.boss(name)
    local s = Style()
    Show({ look = s, title = T("boss", s), subtitle = name, color = "gold", size = 60, urgent = true,
           fadeIn = 0.8, hold = 3.0, fadeOut = 1.2,
           sound = (s == "ds") and "victory" or "felled" })
end

function Moments.great()
    local s = Style()
    Show({ look = s, title = T("great", s), color = "gold", size = 60,
           fadeIn = 0.8, hold = 2.6, fadeOut = 1.2,
           sound = (s == "ds") and "victory" or "felled" })
end

function Moments.enemy()
    local s = Style()
    Show({ look = s, title = T("enemy", s), color = "gold", size = 48, sound = "felled" })
end

function Moments.rest()
    local s = Style()
    Show({ look = s, title = T("rest", s), color = "gold", size = 54,
           sound = (s == "ds") and "bonfire" or "grace" })
end

function Moments.retrieved()
    local s = Style()
    Show({ look = s, title = T("retrieved", s), color = "gold", size = 50, sound = "retrieved" })
end

function Moments.level(level)
    local s = Style()
    Show({ look = s, title = string.format(T("level", s), level or UnitLevel("player")),
           subtitle = T("levelSub", s), color = "gold", size = 56, sound = "levelup" })
end

function Moments.zone(name, isNew)
    Show({ look = Style(), title = name or GetZoneText(), subtitle = isNew and T("newArea") or nil,
           color = "pale", size = 50, fadeIn = 0.8, hold = 2.0, fadeOut = 1.2,
           sound = isNew and "new_area" or nil })
end

function Moments.activate()
    Show({ look = Style(), title = T("activate"), subtitle = T("activateSub"), color = "gold", size = 54,
           sound = "activate" })
end

------------------------------------------------------------------------
-- Musique (optionnelle)
------------------------------------------------------------------------
local currentMusic
local inEncounter = false

local function SetMusic(name)
    if not (DB.enabled and DB.music) then name = nil end
    if name == currentMusic then return end
    currentMusic = name
    if name then
        pcall(PlayMusic, MEDIA .. "sounds\\music\\" .. name .. ".ogg")
    else
        StopMusic()
    end
end

local function RefreshMusic()
    if inEncounter then
        SetMusic("boss")
    elseif InInstance() then
        SetMusic("dungeon")
    else
        SetMusic(nil)
    end
end

------------------------------------------------------------------------
-- Élites, rares et boss mondiaux tués en extérieur.
-- On mémorise la classification des ennemis croisés (cible, survol,
-- barres d'info), puis :
--   1) le journal de combat (PARTY_KILL) signale le coup fatal de votre
--      groupe, si le client y donne accès ;
--   2) sinon, en sortie de combat, on regarde si la cible est morte.
-- notable[guid] = "great" | "enemy" (vu), ou false (déjà célébré).
-- Les "secret values" peuvent masquer certaines infos : tout est sous pcall.
------------------------------------------------------------------------
local notable, notableCount = {}, 0

local function KindFor(classification)
    if classification == "worldboss" or classification == "rareelite" then return "great" end
    if classification == "elite" or classification == "rare" then return "enemy" end
end

local function SetNotable(guid, value)
    if notable[guid] == nil then
        if notableCount >= MAX_TRACKED then wipe(notable); notableCount = 0 end
        notableCount = notableCount + 1
    end
    notable[guid] = value
end

local function Remember(unit)
    if InInstance() then return end -- en donjon, seuls les boss comptent
    pcall(function()
        if not UnitExists(unit) or UnitIsPlayer(unit) or UnitIsDead(unit) then return end
        if not UnitCanAttack("player", unit) then return end
        local kind = KindFor(UnitClassification(unit))
        local guid = UnitGUID(unit)
        if kind and guid and notable[guid] == nil then SetNotable(guid, kind) end
    end)
end

local function Felled(guid, kind)
    if not (On("elite") and guid and kind) or notable[guid] == false then return end
    SetNotable(guid, false)
    Moments[kind]()
end

local function CheckFelledTarget()
    if InInstance() then return end
    local ok, guid, kind = pcall(function()
        if not UnitExists("target") or UnitIsPlayer("target") then return end
        if not UnitIsDead("target") then return end
        if UnitIsTapDenied and UnitIsTapDenied("target") then return end
        if UnitIsFriend("player", "target") then return end
        local g = UnitGUID("target")
        if not g or notable[g] == false then return end
        return g, KindFor(UnitClassification("target"))
    end)
    if ok then Felled(guid, kind) end
end

-- coups fataux portés par vous, votre familier ou votre groupe
local KILLER_MASK = (COMBATLOG_OBJECT_AFFILIATION_MINE or 0x1)
                  + (COMBATLOG_OBJECT_AFFILIATION_PARTY or 0x2)
                  + (COMBATLOG_OBJECT_AFFILIATION_RAID or 0x4)

------------------------------------------------------------------------
-- Événements
------------------------------------------------------------------------
local f = CreateFrame("Frame")
local ready = false        -- faux pendant et juste après un écran de chargement
local loadToken = 0
local wasResting = false
local isDead = false
local lastZone             -- nom de la zone actuelle (détection de changement)
local lastRestTime

local events = {}

local function TryRest()
    if not On("rest") then return end
    local now = GetTime()
    if lastRestTime and now - lastRestTime < REST_COOLDOWN then return end
    lastRestTime = now
    Moments.rest()
end

local function EnterZone(name, announce)
    if not name or name == "" then return end
    local key = ZoneKey(name)
    local zones = CharDB.zones
    -- zones[name] : compatibilité avec la 1.0.0, qui indexait par nom
    local isNew = not (zones[key] or zones[name])
    zones[key] = true
    lastZone = name
    if announce and On("zone") then Moments.zone(name, isNew) end
end

function events.ADDON_LOADED(name)
    if name ~= ADDON then return end
    SoulsOfAzerothDB = SoulsOfAzerothDB or {}
    SoulsOfAzerothCharDB = SoulsOfAzerothCharDB or {}
    DB, CharDB = SoulsOfAzerothDB, SoulsOfAzerothCharDB
    for k, v in pairs(defaults) do
        if DB[k] == nil then
            DB[k] = (type(v) == "table") and CopyTable(v) or v
        elseif type(v) == "table" and type(DB[k]) == "table" then
            for fk, fv in pairs(v) do
                if DB[k][fk] == nil then DB[k][fk] = fv end
            end
        end
    end
    CharDB.zones = CharDB.zones or {}
    f:UnregisterEvent("ADDON_LOADED")
end

-- Arrivée après une téléportation ou une invocation acceptée : le son
-- d'invocation joue quand on apparaît, pas au moment du départ.
--   sans écran de chargement : peu après la fin de l'incantation ;
--   avec écran de chargement : juste après celui-ci.
local ARRIVAL_DELAY   = 0.6  -- secondes après le départ, sans écran de chargement
local ARRIVAL_AFTER_LOADING = 1.0
local ARRIVAL_TIMEOUT = 90   -- au-delà, le départ est oublié
local departedAt

local function Arrived()
    local t = departedAt
    departedAt = nil
    if t and GetTime() - t < ARRIVAL_TIMEOUT and On("summon") then PlaySfx("summon") end
end

local function ExpectArrival()
    local t = GetTime()
    departedAt = t
    C_Timer.After(ARRIVAL_DELAY, function()
        -- pas d'écran de chargement entre-temps : on est déjà arrivé
        if departedAt == t and ready then Arrived() end
    end)
end

function events.PLAYER_LEAVING_WORLD()
    ready = false
    loadToken = loadToken + 1 -- annule une attente en cours
end

-- Après un écran de chargement, on compare l'état d'avant (zone, repos,
-- mort) à celui d'après : entrer dans un donjon, rentrer à l'auberge ou
-- ressusciter en franchissant un portail déclenche bien sa bannière.
function events.PLAYER_ENTERING_WORLD(isInitialLogin, isReload)
    ready = false
    loadToken = loadToken + 1
    local myToken = loadToken
    local fresh = isInitialLogin or isReload or lastZone == nil
    local prevResting, prevDead = wasResting, isDead
    RefreshMusic()
    if departedAt then C_Timer.After(ARRIVAL_AFTER_LOADING, Arrived) end

    C_Timer.After(LOAD_DELAY, function()
        if myToken ~= loadToken then return end
        ready = true
        local announce = DB.enabled and not fresh

        local deadNow = UnitIsDeadOrGhost("player")
        if announce and On("retrieved") and prevDead and not deadNow then Moments.retrieved() end
        isDead = deadNow

        local zone = GetZoneText()
        if fresh or zone ~= lastZone then EnterZone(zone, not fresh) end

        local resting = IsResting()
        if announce and resting and not prevResting then TryRest() end
        wasResting = resting
    end)
end

function events.PLAYER_DEAD()
    isDead = true
    if On("death") then Moments.death() end
end

local function CheckRevived()
    if not ready then return end -- traité après l'écran de chargement
    if isDead and not UnitIsDeadOrGhost("player") then
        isDead = false
        if On("retrieved") then Moments.retrieved() end
    end
end
events.PLAYER_ALIVE = CheckRevived
events.PLAYER_UNGHOST = CheckRevived

function events.PLAYER_LEVEL_UP(level)
    if On("level") then Moments.level(level) end
end

function events.PLAYER_UPDATE_RESTING()
    if not ready then return end
    local resting = IsResting()
    if resting and not wasResting and DB.enabled then TryRest() end
    wasResting = resting
end

function events.ZONE_CHANGED_NEW_AREA()
    RefreshMusic()
    if not ready then return end
    local zone = GetZoneText()
    if not zone or zone == "" or zone == lastZone then return end
    EnterZone(zone, true)
end

function events.PLAYER_TARGET_CHANGED() Remember("target") end
function events.UPDATE_MOUSEOVER_UNIT() Remember("mouseover") end
function events.NAME_PLATE_UNIT_ADDED(unit) Remember(unit) end

function events.PLAYER_REGEN_DISABLED() Remember("target") end

function events.PLAYER_REGEN_ENABLED()
    if On("elite") then CheckFelledTarget() end
end

if CombatLogGetCurrentEventInfo then
    function events.COMBAT_LOG_EVENT_UNFILTERED()
        local _, sub, _, _, _, sourceFlags, _, destGUID = CombatLogGetCurrentEventInfo()
        if sub ~= "PARTY_KILL" or not destGUID then return end
        if bit.band(sourceFlags or 0, KILLER_MASK) == 0 then return end
        local kind = notable[destGUID]
        if kind and not InInstance() then Felled(destGUID, kind) end
    end
end

------------------------------------------------------------------------
-- Son d'invocation (summon.ogg), sans bannière : à l'arrivée après pierre
-- de foyer, téléportation ou invocation acceptée (voir ExpectArrival).
-- Les autres sons sans bannière (salut, parade, estus...) : Extras.lua.
------------------------------------------------------------------------
local TELEPORT_SPELLS = {
    [8690]  = true,                                  -- Pierre de foyer
    [556]   = true,                                  -- Rappel astral (chaman)
    [18960] = true,                                  -- Téléportation : Reflet-de-Lune (druide)
    [3561]  = true, [3562]  = true, [3563]  = true,  -- Mage, téléportations : Hurlevent, Forgefer, Fossoyeuse
    [3565]  = true, [3566]  = true, [3567]  = true,  --   Darnassus, Pitons-du-Tonnerre, Orgrimmar
    -- (pas les portails : le mage qui l'ouvre ne voyage pas)
}
function Moments.summon() PlaySfx("summon") end

function events.UNIT_SPELLCAST_SUCCEEDED(unit, _, spellID)
    if unit == "player" and DB.enabled and TELEPORT_SPELLS[spellID] then ExpectArrival() end
end

-- accepter une invocation : on écoute la fonction du jeu (sans la modifier)
local function OnSummonAccepted()
    if DB and DB.enabled then ExpectArrival() end
end
if ConfirmSummon then hooksecurefunc("ConfirmSummon", OnSummonAccepted) end
if C_SummonInfo and C_SummonInfo.ConfirmSummon then
    hooksecurefunc(C_SummonInfo, "ConfirmSummon", OnSummonAccepted)
end

function events.ENCOUNTER_START()
    inEncounter = true
    RefreshMusic()
end

function events.ENCOUNTER_END(encounterID, encounterName, difficultyID, groupSize, success)
    inEncounter = false
    RefreshMusic()
    if On("boss") and success == 1 then
        local okName, name = pcall(tostring, encounterName)
        Moments.boss(okName and name or nil)
    end
end

-- écouteurs supplémentaires (Extras.lua) : plusieurs par événement
local listeners = {}

f:SetScript("OnEvent", function(_, event, ...)
    if not DB and event ~= "ADDON_LOADED" then return end
    local handler = events[event]
    if handler then
        local ok, err = pcall(handler, ...)
        if not ok then ReportError(event, err) end
    end
    local list = listeners[event]
    if list then
        for i = 1, #list do
            local ok, err = pcall(list[i], ...)
            if not ok then ReportError(event, err) end
        end
    end
end)

local function Listen(event, fn)
    if not listeners[event] then
        listeners[event] = {}
        if not events[event] then pcall(f.RegisterEvent, f, event) end
    end
    table.insert(listeners[event], fn)
end
-- certains événements peuvent être absents ou interdits selon le client
for event in pairs(events) do
    pcall(f.RegisterEvent, f, event)
end

------------------------------------------------------------------------
-- Commande /souls
------------------------------------------------------------------------
local TESTS = { "death", "boss", "great", "enemy", "rest", "retrieved", "level", "zone", "activate", "summon" }

local extraTests = {}

-- notInAll : test interactif (ex. fenêtre d'écriture), exclu de "test all"
local function AddTest(name, fn, notInAll)
    extraTests[name] = fn
    if not notInAll then TESTS[#TESTS + 1] = name end
end

local function RunTest(k)
    if extraTests[k] then extraTests[k]()
    elseif k == "boss" then Moments.boss("Ragnaros")
    elseif k == "zone" then Moments.zone(GetZoneText(), true)
    else Moments[k]() end
end

local function OnOff(arg, key, onMsg, offMsg)
    if arg == "on" then DB[key] = true elseif arg == "off" then DB[key] = false else DB[key] = not DB[key] end
    Print(T(DB[key] and onMsg or offMsg))
end

local function SetEnabled(value)
    DB.enabled = value and true or false
    Print(T(DB.enabled and "enabled" or "disabled"))
    if DB.enabled then Moments.activate() else ClearBanners() end
    RefreshMusic()
    if ns.SettingsChanged then ns.SettingsChanged() end
end

local function SetMusicEnabled(value)
    DB.music = value and true or false
    currentMusic = false -- force la mise à jour
    RefreshMusic()
end

local function RunTests(list)
    testMode = true -- les tests passent tous, dans l'ordre
    local ok, err = pcall(function()
        for _, k in ipairs(list) do RunTest(k) end
    end)
    testMode = false
    if not ok then ReportError("test", err) end
end

SLASH_SOULSOFAZEROTH1 = "/souls"
SlashCmdList["SOULSOFAZEROTH"] = function(msg)
    local cmd, arg = (msg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")

    if cmd == "" then
        SetEnabled(not DB.enabled)

    elseif cmd == "config" or cmd == "options" then
        if ns.OpenOptions then ns.OpenOptions() end

    elseif cmd == "write" or cmd == "ecrire" then
        if ns.OpenWriter then ns.OpenWriter() end

    elseif cmd == "messages" then
        if ns.Msg then ns.Msg.Stats() end

    elseif cmd == "test" then
        local list
        if arg == "" or arg == "all" then
            list = TESTS
        elseif Moments[arg] or extraTests[arg] then
            list = { arg }
        else
            Print(string.format(T("unknownTest"), table.concat(TESTS, ", ")))
            return
        end
        RunTests(list)

    elseif cmd == "style" and (arg == "ds" or arg == "er" or arg == "mix") then
        DB.style = arg
        Print(string.format(T("styleSet"), arg))

    elseif cmd == "lang" and (arg == "fr" or arg == "en" or arg == "auto") then
        DB.lang = arg
        Print(string.format(T("langSet"), arg))

    elseif cmd == "music" then
        OnOff(arg, "music", "musicOn", "musicOff")
        SetMusicEnabled(DB.music)

    elseif cmd == "sfx" then
        OnOff(arg, "sfx", "sfxOn", "sfxOff")

    elseif cmd == "debug" then
        DB.debug = not DB.debug
        Print(string.format(T("debugSet"), tostring(DB.debug)))

    else
        Print(T("helpToggle"))
        Print(string.format(T("helpTest"), table.concat(TESTS, "|")))
        Print(T("helpStyle"))
        Print(T("helpMisc"))
        Print(T("helpConfig"))
        Print(T("helpMessages"))
    end
end

------------------------------------------------------------------------
-- Interface pour la page d'options (Options.lua)
------------------------------------------------------------------------
ns.T = T
-- rappels quand un réglage change (Extras, Messages)
local settingsCallbacks = {}
ns.OnSettingsChanged = function(fn) settingsCallbacks[#settingsCallbacks + 1] = fn end
ns.SettingsChanged = function()
    for _, fn in ipairs(settingsCallbacks) do
        local ok, err = pcall(fn)
        if not ok then ReportError("settings", err) end
    end
end
ns.GetDB = function() return DB end
ns.SetEnabled = SetEnabled
ns.SetMusicEnabled = SetMusicEnabled
ns.RunTests = RunTests
ns.On = function(feature) return DB ~= nil and On(feature) end
ns.PlaySfx = PlaySfx
ns.Listen = Listen
ns.AddTest = AddTest
ns.Print = Print
ns.Lang = Lang
ns.ApplyFont = ApplyFont
ns.ShowBanner = Show
