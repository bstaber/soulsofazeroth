-- Souls of Azeroth
-- A Dark Souls / Elden Ring touch for WoW: Forever.
-- Command: /souls  (see /souls help)

local ADDON, ns = ...

-- Fallback command, replaced by Commands.lua. If loading fails before
-- that, /souls reports it instead of being an unknown command.
SLASH_SOULSOFAZEROTH1 = "/souls"
SlashCmdList["SOULSOFAZEROTH"] = function()
    print("|cffe8d08aSouls of Azeroth|r : load error / erreur de chargement (/console scriptErrors 1, /reload)")
end

------------------------------------------------------------------------
-- Settings
------------------------------------------------------------------------
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\"

local defaults = {
    enabled = true,
    lang = "auto",      -- "auto", "fr" or "en"
    style = "mix",      -- "ds", "er" or "mix"
    sfx = true,
    music = false,      -- enable once the music files are in place
    duck = true,        -- lower the game's sounds during the big moments (Ducking.lua)
    -- every feature can be turned off (options page, /souls config)
    features = {
        death = true, retrieved = true, boss = true, elite = true, rest = true,
        level = true, zone = true, summon = true, hello = true,
        praise = true, emotes = true, parry = true, estus = true, lowhealth = true, messages = true,
    },
}

local LOAD_DELAY   = 4     -- seconds to wait after a loading screen
local REST_COOLDOWN = 120  -- minimum seconds between two rest banners
local MAX_TRACKED  = 200   -- maximum number of notable enemies remembered

local DB, CharDB

-- Built-in WoW sounds used when an .ogg file is missing
local KIT = SOUNDKIT or {}
local FALLBACK = {
    you_died  = KIT.RAID_WARNING,
    victory   = KIT.READY_CHECK,
    felled    = KIT.READY_CHECK,
    bonfire   = KIT.IG_QUEST_LIST_COMPLETE,
    grace     = KIT.IG_QUEST_LIST_COMPLETE,
    retrieved = KIT.IG_QUEST_LIST_COMPLETE,
    levelup   = nil,                      -- WoW already plays its own sound
    new_area  = nil,
    activate  = KIT.READY_CHECK,
}

------------------------------------------------------------------------
-- Utilities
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

-- Errors go to the standard error handler (BugSack, scriptErrors) once
-- per source, and are all printed in debug mode.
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

-- Replace one sound with another, applied before playing. This client does
-- not always report a missing file, so a missing sound must be aliased
-- here, e.g. { felled = "victory", grace = "bonfire" }.
local SOUND_ALIASES = {}

-- is a feature active? (addon enabled and feature ticked in the options)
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

-- Zone key independent of the client language (mapID), falling back to
-- the zone name when the map is unknown.
local MAP_TYPE_DUNGEON = (Enum and Enum.UIMapType and Enum.UIMapType.Dungeon) or 4

local function ZoneKey(name)
    if not (C_Map and C_Map.GetBestMapForUnit) then return name end
    local ok, key = pcall(function()
        local id = C_Map.GetBestMapForUnit("player")
        local info = id and C_Map.GetMapInfo(id)
        -- climb from micro-maps (caves, floors) up to the parent zone
        while info and info.mapType and info.mapType > MAP_TYPE_DUNGEON
              and info.parentMapID and info.parentMapID > 0 do
            info = C_Map.GetMapInfo(info.parentMapID)
        end
        return info and info.mapID
    end)
    return (ok and key) or name
end

------------------------------------------------------------------------
-- The "Souls" moments (banner display: Banner.lua)
------------------------------------------------------------------------
local function Show(b) ns.ShowBanner(b) end

local Moments = {}

function Moments.death()
    Show({ title = T("death"), color = "red", look = Style(), size = 86, urgent = true, darken = true, duck = true,
           y = 0.5, -- in the middle of the screen, as in the games
           fadeIn = 1.4, hold = 3.2, fadeOut = 1.6, sound = "you_died" })
end

function Moments.boss(name)
    local s = Style()
    Show({ look = s, title = T("boss", s), subtitle = name, color = "gold", size = 60, urgent = true, duck = true,
           fadeIn = 0.8, hold = 3.0, fadeOut = 1.2,
           sound = (s == "ds") and "victory" or "felled" })
end

function Moments.great()
    local s = Style()
    Show({ look = s, title = T("great", s), color = "gold", size = 60, duck = true,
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
-- Music (optional)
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
-- Elites, rares and world bosses killed outdoors.
-- We remember the classification of enemies we come across (target,
-- mouseover, nameplates), then:
--   1) the combat log (PARTY_KILL) reports your group's killing blow,
--      if the client exposes it;
--   2) otherwise, when combat ends, we check whether the target is dead.
-- notable[guid] = "great" | "enemy" (seen), or false (already celebrated).
-- "Secret values" may hide some information, so everything runs in pcall.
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
    if InInstance() then return end -- in dungeons, only bosses count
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

-- killing blows by you, your pet or your group
local KILLER_MASK = (COMBATLOG_OBJECT_AFFILIATION_MINE or 0x1)
                  + (COMBATLOG_OBJECT_AFFILIATION_PARTY or 0x2)
                  + (COMBATLOG_OBJECT_AFFILIATION_RAID or 0x4)

------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------
local f = CreateFrame("Frame")
local ready = false        -- false during and right after a loading screen
local loadToken = 0
local wasResting = false
local isDead = false
local lastZone             -- current zone name (change detection)
local lastRestTime

local events = {}

local function TryRest()
    if not On("rest") then return end
    local now = GetTime()
    if lastRestTime and now - lastRestTime < REST_COOLDOWN then return end
    lastRestTime = now
    Moments.rest()
end

-- Zones explored before the addon was installed: WoW's world map already
-- reveals at least one area there. Checked at each login (not on arrival,
-- since entering a zone reveals its first area immediately).
-- Limitation: cities have no map overlays, so they cannot be detected here.
local KALIMDOR, EASTERN_KINGDOMS = 1414, 1415
local MAP_TYPE_ZONE = (Enum and Enum.UIMapType and Enum.UIMapType.Zone) or 3

local function SeedExploredZones()
    if not (C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures
            and C_Map and C_Map.GetMapChildrenInfo) then return end
    for _, continent in ipairs({ KALIMDOR, EASTERN_KINGDOMS }) do
        local ok, children = pcall(C_Map.GetMapChildrenInfo, continent, MAP_TYPE_ZONE)
        if ok and type(children) == "table" then
            for _, info in ipairs(children) do
                local okTex, textures = pcall(C_MapExplorationInfo.GetExploredMapTextures, info.mapID)
                if okTex and type(textures) == "table" and #textures > 0 then
                    CharDB.zones[info.mapID] = true
                end
            end
        end
    end
end

-- Hearthstone and Astral Recall always lead to your bind point, a place you
-- have been to: the destination is never announced as new.
local HOME_SPELLS = { [8690] = true, [556] = true }
local HOMEBOUND_WINDOW = 120 -- seconds after the cast during which this applies
local homeboundAt

local function EnterZone(name, announce)
    if not name or name == "" then return end
    local key = ZoneKey(name)
    local zones = CharDB.zones
    -- zones[name]: compatibility with 1.0.0, which keyed zones by name
    local isNew = not (zones[key] or zones[name])
    if homeboundAt and GetTime() - homeboundAt < HOMEBOUND_WINDOW then
        isNew = false
        homeboundAt = nil
    end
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

-- Arrival after a teleport or an accepted summon: the summoning sound
-- plays when you appear, not when you leave.
--   without a loading screen: shortly after the cast ends;
--   with a loading screen: right after it.
local ARRIVAL_DELAY   = 0.6  -- seconds after leaving, without a loading screen
local ARRIVAL_AFTER_LOADING = 1.0
local ARRIVAL_TIMEOUT = 90   -- after this, the departure is forgotten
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
        -- no loading screen in between: we have already arrived
        if departedAt == t and ready then Arrived() end
    end)
end

function events.PLAYER_LEAVING_WORLD()
    ready = false
    loadToken = loadToken + 1 -- cancels a pending wait
end

-- After a loading screen, compare the state before (zone, resting, dead)
-- with the state after, so entering a dungeon, hearthing to an inn or
-- reviving through a portal still shows its banner.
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

        if fresh then pcall(SeedExploredZones) end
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
    if not ready then return end -- handled after the loading screen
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
-- Summoning sound (summon.ogg), no banner: on arrival after a hearthstone,
-- teleport or accepted summon (see ExpectArrival).
-- Other sounds without a banner (hello, parry, Estus...): Extras.lua.
------------------------------------------------------------------------
local TELEPORT_SPELLS = {
    [8690]  = true,                                  -- Hearthstone
    [556]   = true,                                  -- Astral Recall (shaman)
    [18960] = true,                                  -- Teleport: Moonglade (druid)
    [3561]  = true, [3562]  = true, [3563]  = true,  -- Mage teleports: Stormwind, Ironforge, Undercity
    [3565]  = true, [3566]  = true, [3567]  = true,  --   Darnassus, Thunder Bluff, Orgrimmar
    -- (not portals: the mage who opens one does not travel)
}
function Moments.summon() PlaySfx("summon") end

function events.UNIT_SPELLCAST_SUCCEEDED(unit, _, spellID)
    if unit ~= "player" then return end
    if HOME_SPELLS[spellID] then homeboundAt = GetTime() end
    if DB.enabled and TELEPORT_SPELLS[spellID] then ExpectArrival() end
end

-- accepting a summon: hook the game function (without changing it)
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

-- extra listeners (Extras.lua, Messages.lua): several per event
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
-- some events may be missing or forbidden depending on the client
for event in pairs(events) do
    pcall(f.RegisterEvent, f, event)
end

------------------------------------------------------------------------
-- Tests (/souls test, options page); the command lives in Commands.lua
------------------------------------------------------------------------
local TESTS = { "death", "boss", "great", "enemy", "rest", "retrieved", "level", "zone", "activate", "summon" }

local extraTests = {}

-- notInAll: interactive test (e.g. the writing window), left out of "test all"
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


local function SetEnabled(value)
    DB.enabled = value and true or false
    Print(T(DB.enabled and "enabled" or "disabled"))
    if DB.enabled then Moments.activate() else ns.ClearBanners() end
    RefreshMusic()
    if ns.SettingsChanged then ns.SettingsChanged() end
end

local function SetMusicEnabled(value)
    DB.music = value and true or false
    currentMusic = false -- forces a refresh
    RefreshMusic()
end

local function RunTests(list)
    ns.SetBannerTestMode(true) -- every test plays, in order
    local ok, err = pcall(function()
        for _, k in ipairs(list) do RunTest(k) end
    end)
    ns.SetBannerTestMode(false)
    if not ok then ReportError("test", err) end
end

------------------------------------------------------------------------
-- Interface for the other files (Banner, Extras, Messages, Options, Commands)
------------------------------------------------------------------------
ns.T = T
-- callbacks run when a setting changes (Extras, Messages)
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
ns.RunTests = RunTests
ns.On = function(feature) return DB ~= nil and On(feature) end
ns.PlaySfx = PlaySfx
ns.Listen = Listen
ns.AddTest = AddTest
ns.Print = Print
ns.Lang = Lang
ns.ReportError = ReportError
ns.SetMusicEnabled = SetMusicEnabled
ns.HasTest = function(name) return Moments[name] ~= nil or extraTests[name] ~= nil end
ns.TestNames = function() return TESTS end
