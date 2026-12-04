-- Souls of Azeroth
-- Une touche Dark Souls / Elden Ring dans WoW: Forever.
-- Commande : /souls  (voir /souls help)

local ADDON, ns = ...

------------------------------------------------------------------------
-- Dédicace : s'affiche une seule fois, à la première connexion avec
-- l'addon (et à tout moment avec /souls dedicace). Modifie le texte ici.
------------------------------------------------------------------------
local DEDICATION = {
    title    = "POUR ROXANE",
    subtitle = "Que la grâce guide tes pas en Azeroth.",
}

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
    dedicationShown = false,
}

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

local function PlaySfx(name)
    if not DB.sfx or not name then return end
    local ok, willPlay = pcall(PlaySoundFile, MEDIA .. "sounds\\" .. name .. ".ogg", "Master")
    if not (ok and willPlay) then
        local kit = FALLBACK[name]
        if kit then pcall(PlaySound, kit, "Master") end
    end
end

local function InInstance()
    local inInstance, kind = IsInInstance()
    return inInstance and (kind == "party" or kind == "raid" or kind == "scenario")
end

------------------------------------------------------------------------
-- Bannière plein écran (façon "YOU DIED")
------------------------------------------------------------------------
local banner = CreateFrame("Frame", ADDON .. "Banner", UIParent)
banner:SetFrameStrata("FULLSCREEN_DIALOG")
banner:SetPoint("LEFT", UIParent, "LEFT", 0, 90)
banner:SetPoint("RIGHT", UIParent, "RIGHT", 0, 90)
banner:SetHeight(190)
banner:EnableMouse(false)
banner:Hide()

local BAND_ALPHA = 0.72

local band = banner:CreateTexture(nil, "BACKGROUND")
band:SetPoint("TOPLEFT", banner, "TOPLEFT", 0, -45)
band:SetPoint("BOTTOMRIGHT", banner, "BOTTOMRIGHT", 0, 45)
band:SetColorTexture(0, 0, 0, BAND_ALPHA)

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
    local dark, clear = CreateColor(0, 0, 0, BAND_ALPHA), CreateColor(0, 0, 0, 0)
    -- VERTICAL : 1re couleur en bas, 2e en haut
    local ok = pcall(t.SetGradient, t, "VERTICAL", isTop and dark or clear, isTop and clear or dark)
    if not ok then t:SetColorTexture(0, 0, 0, BAND_ALPHA * 0.4) end
    return t
end
MakeFade(true)
MakeFade(false)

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

local function ApplyFont(fs, size)
    if not fs:SetFont(CUSTOM_FONT, size, "") then
        if not fs:SetFont(DEFAULT_FONT, size, "") then
            fs:SetFont(STANDARD_TEXT_FONT, size, "")
        end
    end
end
ApplyFont(subtitle, 20)

-- Animations : fondu entrant, maintien, fondu sortant + léger zoom
local fadeGroup = banner:CreateAnimationGroup()
local fadeIn = fadeGroup:CreateAnimation("Alpha")
fadeIn:SetFromAlpha(0); fadeIn:SetToAlpha(1); fadeIn:SetOrder(1)
local fadeOut = fadeGroup:CreateAnimation("Alpha")
fadeOut:SetFromAlpha(1); fadeOut:SetToAlpha(0); fadeOut:SetOrder(2)
fadeGroup:SetToFinalAlpha(true)

local zoomGroup = textFrame:CreateAnimationGroup()
local zoom = zoomGroup:CreateAnimation("Scale")
if zoom.SetScaleFrom then
    zoom:SetScaleFrom(0.94, 0.94); zoom:SetScaleTo(1.0, 1.0)
else
    zoom:SetFromScale(0.94, 0.94); zoom:SetToScale(1.0, 1.0)
end
zoom:SetOrigin("CENTER", 0, 0)
zoomGroup:SetToFinalAlpha(true)

local queue, playing = {}, false
local token = 0
local ShowNext

local function Done(t)
    if not playing or t ~= token then return end
    banner:Hide()
    playing = false
    ShowNext()
end

fadeGroup:SetScript("OnFinished", function() Done(token) end)

function ShowNext()
    if playing then return end
    local b = table.remove(queue, 1)
    if not b then return end
    playing = true

    local c = COLORS[b.color or "gold"]
    ApplyFont(title, b.size or 60)
    title:SetText(b.title or "")
    title:SetTextColor(c[1], c[2], c[3])
    subtitle:SetText(b.subtitle or "")
    subtitle:SetTextColor(0.85, 0.82, 0.75)

    local fIn, hold, fOut = b.fadeIn or 0.6, b.hold or 2.2, b.fadeOut or 1.0
    fadeIn:SetDuration(fIn)
    fadeOut:SetDuration(fOut)
    fadeOut:SetStartDelay(hold)
    zoom:SetDuration(fIn + hold + fOut)

    banner:SetAlpha(1)
    banner:Show()
    fadeGroup:Stop(); zoomGroup:Stop()
    fadeGroup:Play(); zoomGroup:Play()

    -- filet de sécurité si l'animation ne signale pas sa fin
    token = token + 1
    local myToken = token
    C_Timer.After(fIn + hold + fOut + 0.5, function() Done(myToken) end)

    PlaySfx(b.sound)
end

local function Show(b)
    queue[#queue + 1] = b
    ShowNext()
end

------------------------------------------------------------------------
-- Les moments "Souls"
------------------------------------------------------------------------
local Moments = {}

function Moments.death()
    Show({ title = T("death"), color = "red", size = 72,
           fadeIn = 1.4, hold = 3.2, fadeOut = 1.6, sound = "you_died" })
end

function Moments.boss(name)
    local s = Style()
    Show({ title = T("boss", s), subtitle = name, color = "gold", size = 60,
           fadeIn = 0.8, hold = 3.0, fadeOut = 1.2,
           sound = (s == "ds") and "victory" or "felled" })
end

function Moments.great()
    local s = Style()
    Show({ title = T("great", s), color = "gold", size = 60,
           fadeIn = 0.8, hold = 2.6, fadeOut = 1.2,
           sound = (s == "ds") and "victory" or "felled" })
end

function Moments.enemy()
    local s = Style()
    Show({ title = T("enemy", s), color = "gold", size = 48, sound = "felled" })
end

function Moments.rest()
    local s = Style()
    Show({ title = T("rest", s), color = "gold", size = 54,
           sound = (s == "ds") and "bonfire" or "grace" })
end

function Moments.retrieved()
    Show({ title = T("retrieved", Style()), color = "gold", size = 50, sound = "retrieved" })
end

function Moments.level(level)
    local s = Style()
    Show({ title = string.format(T("level", s), level or UnitLevel("player")),
           subtitle = T("levelSub", s), color = "gold", size = 56, sound = "levelup" })
end

function Moments.zone(name, isNew)
    Show({ title = name or GetZoneText(), subtitle = isNew and T("newArea") or nil,
           color = "pale", size = 50, fadeIn = 0.8, hold = 2.0, fadeOut = 1.2,
           sound = isNew and "new_area" or nil })
end

function Moments.activate()
    Show({ title = T("activate"), subtitle = T("activateSub"), color = "gold", size = 54,
           sound = "activate" })
end

function Moments.dedication()
    Show({ title = DEDICATION.title, subtitle = DEDICATION.subtitle, color = "gold", size = 56,
           fadeIn = 1.5, hold = 4.5, fadeOut = 2.0, sound = "grace" })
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
        PlayMusic(MEDIA .. "sounds\\music\\" .. name .. ".ogg")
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
-- Détection d'un élite tué en extérieur.
-- Les "secret values" de Midnight peuvent masquer certaines infos en
-- combat : on vérifie hors combat, et tout est protégé par pcall.
------------------------------------------------------------------------
local lastFelledGUID

local function CheckFelledTarget()
    if InInstance() then return end -- en donjon, seuls les boss comptent
    local ok, kind = pcall(function()
        if not UnitExists("target") or UnitIsPlayer("target") then return end
        if not UnitIsDead("target") then return end
        if UnitIsTapDenied and UnitIsTapDenied("target") then return end
        if not UnitCanAttack("player", "target") then return end
        local guid = UnitGUID("target")
        if guid and guid == lastFelledGUID then return end
        local c = UnitClassification("target")
        local k
        if c == "worldboss" or c == "rareelite" then
            k = "great"
        elseif c == "elite" or c == "rare" then
            k = "enemy"
        end
        if k then lastFelledGUID = guid end
        return k
    end)
    if ok and kind then Moments[kind]() end
end

------------------------------------------------------------------------
-- Événements
------------------------------------------------------------------------
local f = CreateFrame("Frame")
local ready = false        -- évite les bannières pendant le chargement
local wasResting = false
local isDead = false
local lastZone
local lastRestTime = 0

local events = {}

function events.ADDON_LOADED(name)
    if name ~= ADDON then return end
    SoulsOfAzerothDB = SoulsOfAzerothDB or {}
    SoulsOfAzerothCharDB = SoulsOfAzerothCharDB or {}
    DB, CharDB = SoulsOfAzerothDB, SoulsOfAzerothCharDB
    for k, v in pairs(defaults) do
        if DB[k] == nil then DB[k] = v end
    end
    CharDB.zones = CharDB.zones or {}
    f:UnregisterEvent("ADDON_LOADED")
end

function events.PLAYER_ENTERING_WORLD(isInitialLogin, isReload)
    ready = false
    wasResting = IsResting()
    isDead = UnitIsDeadOrGhost("player")
    lastZone = GetZoneText()
    if lastZone and lastZone ~= "" then CharDB.zones[lastZone] = true end
    RefreshMusic()
    C_Timer.After(4, function()
        ready = true
        if DB.enabled and isInitialLogin and not DB.dedicationShown then
            DB.dedicationShown = true
            Moments.dedication()
        end
    end)
end

function events.PLAYER_DEAD()
    isDead = true
    if DB.enabled then Moments.death() end
end

local function CheckRevived()
    if isDead and not UnitIsDeadOrGhost("player") then
        isDead = false
        if DB.enabled and ready then Moments.retrieved() end
    end
end
events.PLAYER_ALIVE = CheckRevived
events.PLAYER_UNGHOST = CheckRevived

function events.PLAYER_LEVEL_UP(level)
    if DB.enabled then Moments.level(level) end
end

function events.PLAYER_UPDATE_RESTING()
    local resting = IsResting()
    if resting and not wasResting and ready and DB.enabled then
        local now = GetTime()
        if now - lastRestTime > 120 then
            lastRestTime = now
            Moments.rest()
        end
    end
    wasResting = resting
end

function events.ZONE_CHANGED_NEW_AREA()
    local zone = GetZoneText()
    RefreshMusic()
    if not zone or zone == "" or zone == lastZone then return end
    lastZone = zone
    local isNew = not CharDB.zones[zone]
    CharDB.zones[zone] = true
    if ready and DB.enabled then Moments.zone(zone, isNew) end
end

function events.PLAYER_REGEN_ENABLED()
    if DB.enabled then CheckFelledTarget() end
end

function events.ENCOUNTER_START()
    inEncounter = true
    RefreshMusic()
end

function events.ENCOUNTER_END(encounterID, encounterName, difficultyID, groupSize, success)
    inEncounter = false
    RefreshMusic()
    if DB.enabled and success == 1 then
        local okName, name = pcall(tostring, encounterName)
        Moments.boss(okName and name or nil)
    end
end

f:SetScript("OnEvent", function(_, event, ...)
    local handler = events[event]
    if handler then
        local ok, err = pcall(handler, ...)
        if not ok and DB and DB.debug then Print("erreur " .. event .. " : " .. tostring(err)) end
    end
end)
for event in pairs(events) do
    f:RegisterEvent(event)
end

------------------------------------------------------------------------
-- Commande /souls
------------------------------------------------------------------------
local TESTS = { "death", "boss", "great", "enemy", "rest", "retrieved", "level", "zone", "activate", "dedication" }

local function OnOff(arg, key, onMsg, offMsg)
    if arg == "on" then DB[key] = true elseif arg == "off" then DB[key] = false else DB[key] = not DB[key] end
    Print(T(DB[key] and onMsg or offMsg))
end

SLASH_SOULSOFAZEROTH1 = "/souls"
SlashCmdList["SOULSOFAZEROTH"] = function(msg)
    local cmd, arg = (msg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")

    if cmd == "" then
        DB.enabled = not DB.enabled
        Print(T(DB.enabled and "enabled" or "disabled"))
        if DB.enabled then Moments.activate() end
        RefreshMusic()

    elseif cmd == "test" then
        if arg == "" or arg == "all" then
            for _, k in ipairs(TESTS) do
                if k == "boss" then Moments.boss("Ragnaros")
                elseif k == "zone" then Moments.zone(GetZoneText(), true)
                else Moments[k]() end
            end
        elseif Moments[arg] then
            if arg == "boss" then Moments.boss("Ragnaros")
            elseif arg == "zone" then Moments.zone(GetZoneText(), true)
            else Moments[arg]() end
        else
            Print(string.format(T("unknownTest"), table.concat(TESTS, ", ")))
        end

    elseif cmd == "style" and (arg == "ds" or arg == "er" or arg == "mix") then
        DB.style = arg
        Print(string.format(T("styleSet"), arg))

    elseif cmd == "lang" and (arg == "fr" or arg == "en" or arg == "auto") then
        DB.lang = arg
        Print(string.format(T("langSet"), arg))

    elseif cmd == "music" then
        OnOff(arg, "music", "musicOn", "musicOff")
        currentMusic = false -- force la mise à jour
        RefreshMusic()

    elseif cmd == "sfx" then
        OnOff(arg, "sfx", "sfxOn", "sfxOff")

    elseif cmd == "dedicace" or cmd == "dedication" then
        Moments.dedication()

    elseif cmd == "debug" then
        DB.debug = not DB.debug
        Print("debug : " .. tostring(DB.debug))

    else
        Print("/souls  -  activer / désactiver")
        Print("/souls test [all|" .. table.concat(TESTS, "|") .. "]")
        Print("/souls style ds|er|mix   -   /souls lang fr|en|auto")
        Print("/souls music on|off   -   /souls sfx on|off   -   /souls dedicace")
    end
end
