-- Souls of Azeroth - sounds and effects without a banner
--   emotes         : /hi, /praise, /thank, /bye, /cheer, /bow, by you or a nearby player
--   parry          : when you parry an attack
--   estus          : when you drink a healing potion or use a healthstone
--   low health     : heartbeat (WoW already shows its own red screen warning)

local ADDON, ns = ...
local On, PlaySfx, Listen, AddTest = ns.On, ns.PlaySfx, ns.Listen, ns.AddTest

local function Throttle(seconds)
    local last = -math.huge
    return function()
        local now = GetTime()
        if now - last < seconds then return false end
        last = now
        return true
    end
end

------------------------------------------------------------------------
-- Emotes: hello and praise
------------------------------------------------------------------------
-- Each emote: sound name (sounds\<sound>.ogg), feature that turns it on,
-- game emote tokens (your own emotes) and words found in the emote text
-- of other players (depends on the client language). Checked in order.
local EMOTES = {
    { sound = "hello",  feature = "hello",  tokens = { "HELLO", "HI" },
      words = { "hello", "bonjour" } },
    { sound = "praise", feature = "praise", tokens = { "PRAISE" },
      words = { "praise", "louange", "loue" } },
    { sound = "thank",  feature = "emotes", tokens = { "THANK", "THANKS", "TY" },
      words = { "thank", "remercie" } },
    { sound = "bye",    feature = "emotes", tokens = { "BYE", "GOODBYE", "FAREWELL" },
      words = { "goodbye", "farewell", "au revoir" } },
    { sound = "cheer",  feature = "emotes", tokens = { "CHEER" },
      words = { "cheer", "acclam" } },
    { sound = "bow",    feature = "emotes", tokens = { "BOW" },
      words = { "bows", "bow down", "incline" } },
}
local EMOTE_BY_TOKEN, emoteReady = {}, {}
for _, e in ipairs(EMOTES) do
    for _, token in ipairs(e.tokens) do EMOTE_BY_TOKEN[token] = e end
    emoteReady[e.sound] = Throttle(3)
end

local function PlayEmote(e)
    if On(e.feature) and emoteReady[e.sound]() then PlaySfx(e.sound) end
end

local function IsMe(sender)
    local me = UnitName("player")
    return sender and me and (sender == me or sender:match("^([^-]+)") == me)
end

Listen("CHAT_MSG_TEXT_EMOTE", function(text, sender)
    if type(text) ~= "string" or IsMe(sender) then return end -- yours: see the hook below
    local lower = text:lower()
    for _, e in ipairs(EMOTES) do
        for _, word in ipairs(e.words) do
            if lower:find(word, 1, true) then PlayEmote(e); return end
        end
    end
end)

-- your own emotes: hook the game emote function (without changing it)
local function OnEmote(token)
    local e = type(token) == "string" and EMOTE_BY_TOKEN[token:upper()]
    if e then PlayEmote(e) end
end
if DoEmote then hooksecurefunc("DoEmote", OnEmote) end
if C_ChatInfo and C_ChatInfo.PerformEmote then hooksecurefunc(C_ChatInfo, "PerformEmote", OnEmote) end

-- WoW's own voice lines (all original playable races, both genders) for
-- these emotes are muted while the matching feature is on, so only the
-- Souls sound is heard. /bow has no voice line.
-- File IDs from the community listfile (github.com/wowdev/wow-listfile).
local VOICES = {
    hello = {
        539988, 540021, 540020, 540077, 540082, 540072, 540073,  -- dwarf
        540421, 540428, 540436, 540490, 540505, 540469, 540485,  -- gnome
        540629, 540608, 540657, 540674, 540664, 540681, 540665,  -- human
        541030, 541032, 541041, 541070, 541089, 541097, 541090,  -- night elf
        541370, 541375, 541329, 541408, 541425, 541418,          -- orc
        542699, 542678, 542722, 542761, 542764, 542752,          -- undead
        542982, 542978, 542998, 543074, 543035, 543029,          -- tauren
        543263, 543235, 543227, 543332, 543282, 543309,          -- troll
    },
    emotes = {
        -- thank you
        539973, 539985, 539990, 539991, 540028, 540034, 540075, 540091,  -- dwarf
        540408, 540410, 540437, 540466, 540472, 540507,                  -- gnome
        540635, 540650, 540659, 540662, 540672, 540682,                  -- human
        541027, 541029, 541054, 541080, 541096, 541112,                  -- night elf
        541316, 541323, 541348, 541380, 541388, 541411,                  -- orc
        542715, 542719, 542731, 542737, 542779, 542787,                  -- undead
        542973, 542974, 543000, 543039, 543047, 543060, 543069,          -- tauren
        543230, 543250, 543271, 543290, 543297, 543325,                  -- troll
        -- goodbye
        539966, 539975, 539984, 540033, 540071, 540090,                  -- dwarf
        540407, 540414, 540416, 540460, 540482, 540510, 540511, 540516,  -- gnome
        540606, 540611, 540636, 540685, 540720, 540721,                  -- human
        541052, 541062, 541073, 541100, 541113, 541127,                  -- night elf
        541325, 541333, 541374, 541376, 541393, 541406,                  -- orc
        542685, 542710, 542730, 542736, 542768, 542769,                  -- undead
        542970, 543009, 543015, 543034, 543061, 543068,                  -- tauren
        543229, 543270, 543279, 543289, 543305, 543322,                  -- troll
        -- cheer
        539977, 540014, 540024, 540070, 540076,                          -- dwarf
        540434, 540445, 540463, 540493,                                  -- gnome
        540610, 540628, 540694, 540707,                                  -- human
        541043, 541055, 541126, 541138,                                  -- night elf
        541320, 541328, 541404, 541435,                                  -- orc
        542691, 542697, 542781, 542783,                                  -- undead
        542976, 542985, 543025, 543078,                                  -- tauren
        543253, 543277, 543326, 543330, 543331,                          -- troll
    },
}
local voicesMuted = {} -- feature -> currently muted

local function UpdateVoiceMutes()
    if not (MuteSoundFile and UnmuteSoundFile) then return end
    for feature, ids in pairs(VOICES) do
        local mute = On(feature)
        if mute ~= (voicesMuted[feature] or false) then
            voicesMuted[feature] = mute
            local fn = mute and MuteSoundFile or UnmuteSoundFile
            for _, id in ipairs(ids) do pcall(fn, id) end
        end
    end
end
Listen("PLAYER_ENTERING_WORLD", UpdateVoiceMutes)
ns.OnSettingsChanged(UpdateVoiceMutes)

AddTest("hello", function() PlaySfx("hello") end)
AddTest("praise", function() PlaySfx("praise") end)
-- the four other emotes, one after the other
AddTest("emotes", function()
    for i, sound in ipairs({ "thank", "bye", "cheer", "bow" }) do
        C_Timer.After((i - 1) * 1.5, function() PlaySfx(sound) end)
    end
end)

------------------------------------------------------------------------
-- Parry (combat log: an attack against you missed with "PARRY")
------------------------------------------------------------------------
local parryReady = Throttle(0.4)

if CombatLogGetCurrentEventInfo then
    Listen("COMBAT_LOG_EVENT_UNFILTERED", function()
        local _, sub, _, _, _, _, _, destGUID, _, _, _, a12, _, _, a15 = CombatLogGetCurrentEventInfo()
        if destGUID ~= UnitGUID("player") then return end
        local missType
        if sub == "SWING_MISSED" then
            missType = a12
        elseif sub == "SPELL_MISSED" or sub == "RANGE_MISSED" then
            missType = a15
        end
        if missType == "PARRY" and On("parry") and parryReady() then PlaySfx("parry") end
    end)
end

AddTest("parry", function() PlaySfx("parry") end)

------------------------------------------------------------------------
-- Estus: healing potions and healthstones
------------------------------------------------------------------------
local POTION_SPELLS = {
    [439] = true, [440] = true, [441] = true,        -- healing potions: minor, lesser, normal
    [2024] = true, [4042] = true, [17534] = true,    -- greater, superior, major
}
-- fallback on the spell name when the ID is not listed
local POTION_NAMES = { "healing potion", "healthstone", "potion de soins", "pierre de soins" }
local estusReady = Throttle(1)

local function SpellName(spellID)
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(spellID) end
    if GetSpellInfo then return (GetSpellInfo(spellID)) end
end

local function IsHealingDrink(spellID)
    if POTION_SPELLS[spellID] then return true end
    local name = SpellName(spellID)
    if type(name) ~= "string" then return false end
    name = name:lower()
    for _, word in ipairs(POTION_NAMES) do
        if name:find(word, 1, true) then return true end
    end
    return false
end

Listen("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if unit == "player" and On("estus") and IsHealingDrink(spellID) and estusReady() then
        PlaySfx("estus")
    end
end)

AddTest("estus", function() PlaySfx("estus") end)

------------------------------------------------------------------------
-- Low health: heartbeat. No visual effect: WoW already shows its own
-- red screen warning.
------------------------------------------------------------------------
local LOW_HEALTH     = 0.25  -- below this: alert
local RECOVER_HEALTH = 0.35  -- above this: alert ends (avoids flickering)
local BEAT_INTERVAL  = 1.1   -- seconds between two beats

local lowHealth, beatTicker = false, nil

local function SetLowHealth(active)
    if active == lowHealth then return end
    lowHealth = active
    if active then
        PlaySfx("heartbeat")
        beatTicker = C_Timer.NewTicker(BEAT_INTERVAL, function() PlaySfx("heartbeat") end)
    elseif beatTicker then
        beatTicker:Cancel(); beatTicker = nil
    end
end

local function HealthRatio()
    local ok, ratio = pcall(function()
        local hp, max = UnitHealth("player"), UnitHealthMax("player")
        if max and max > 0 then return hp / max end
    end)
    return ok and ratio or nil -- nil when the client hides health
end

local function CheckHealth()
    if not On("lowhealth") or UnitIsDeadOrGhost("player") then SetLowHealth(false); return end
    local ratio = HealthRatio()
    if not ratio then return end
    if lowHealth then
        if ratio >= RECOVER_HEALTH then SetLowHealth(false) end
    elseif ratio < LOW_HEALTH then
        SetLowHealth(true)
    end
end

Listen("UNIT_HEALTH", function(unit) if unit == "player" then CheckHealth() end end)
Listen("UNIT_MAXHEALTH", function(unit) if unit == "player" then CheckHealth() end end)
for _, event in ipairs({ "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_ENTERING_WORLD" }) do
    Listen(event, CheckHealth)
end

-- test: 4 seconds of alert, then back to the real state
AddTest("lowhealth", function()
    SetLowHealth(true)
    C_Timer.After(4, function() SetLowHealth(false); CheckHealth() end)
end)

-- a setting changed (addon or feature turned off): check again
ns.OnSettingsChanged(CheckHealth)
