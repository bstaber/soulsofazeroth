-- Souls of Azeroth - sounds and effects without a banner
--   hello / praise : /hi and /praise, by you or a nearby player
--   parry          : when you parry an attack
--   estus          : when you drink a healing potion or use a healthstone
--   low health     : heartbeat and red screen edges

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
-- game emote token -> feature (and sound name)
local EMOTE_TOKENS = { HELLO = "hello", HI = "hello", PRAISE = "praise" }
-- emote text from other players (depends on the client language)
local EMOTE_WORDS = {
    hello  = { "hello", "bonjour" },
    praise = { "praise", "louange", "loue" },
}
local emoteReady = { hello = Throttle(3), praise = Throttle(3) }

local function PlayEmote(kind)
    if emoteReady[kind]() then PlaySfx(kind) end
end

local function IsMe(sender)
    local me = UnitName("player")
    return sender and me and (sender == me or sender:match("^([^-]+)") == me)
end

Listen("CHAT_MSG_TEXT_EMOTE", function(text, sender)
    if type(text) ~= "string" or IsMe(sender) then return end -- yours: see the hook below
    local lower = text:lower()
    for kind, words in pairs(EMOTE_WORDS) do
        if On(kind) then
            for _, word in ipairs(words) do
                if lower:find(word, 1, true) then PlayEmote(kind); return end
            end
        end
    end
end)

-- your own emotes: hook the game emote function (without changing it)
local function OnEmote(token)
    local kind = type(token) == "string" and EMOTE_TOKENS[token:upper()]
    if kind and On(kind) then PlayEmote(kind) end
end
if DoEmote then hooksecurefunc("DoEmote", OnEmote) end
if C_ChatInfo and C_ChatInfo.PerformEmote then hooksecurefunc(C_ChatInfo, "PerformEmote", OnEmote) end

-- WoW's own "hello" voice lines (all playable races, both genders) are
-- muted while the feature is on, so only "Hellooo" is heard.
-- File IDs from the community listfile (github.com/wowdev/wow-listfile).
local HELLO_VOICES = {
    539988, 540021, 540020, 540077, 540082, 540072, 540073,  -- dwarf
    540421, 540428, 540436, 540490, 540505, 540469, 540485,  -- gnome
    540629, 540608, 540657, 540674, 540664, 540681, 540665,  -- human
    541030, 541032, 541041, 541070, 541089, 541097, 541090,  -- night elf
    541370, 541375, 541329, 541408, 541425, 541418,          -- orc
    542699, 542678, 542722, 542761, 542764, 542752,          -- undead
    542982, 542978, 542998, 543074, 543035, 543029,          -- tauren
    543263, 543235, 543227, 543332, 543282, 543309,          -- troll
}
local helloMuted = false

local function UpdateVoiceMutes()
    if not (MuteSoundFile and UnmuteSoundFile) then return end
    local mute = On("hello")
    if mute == helloMuted then return end
    helloMuted = mute
    local fn = mute and MuteSoundFile or UnmuteSoundFile
    for _, id in ipairs(HELLO_VOICES) do pcall(fn, id) end
end
Listen("PLAYER_ENTERING_WORLD", UpdateVoiceMutes)
ns.OnSettingsChanged(UpdateVoiceMutes)

AddTest("hello", function() PlaySfx("hello") end)
AddTest("praise", function() PlaySfx("praise") end)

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
-- Low health: heartbeat + dark red screen edges
------------------------------------------------------------------------
local LOW_HEALTH     = 0.25  -- below this: alert
local RECOVER_HEALTH = 0.35  -- above this: alert ends (avoids flickering)
local BEAT_INTERVAL  = 1.1   -- seconds between two beats
local EDGE_RATIO     = 0.22  -- edge thickness, as a fraction of the screen
local EDGE_COLOR     = { 0.30, 0.0, 0.0, 0.80 }

local vignette = CreateFrame("Frame", nil, UIParent)
vignette:SetFrameStrata("BACKGROUND") -- above the world, below the UI
vignette:SetAllPoints(UIParent)
vignette:EnableMouse(false)
vignette:Hide()

local function Edge(orientation, darkFirst)
    local t = vignette:CreateTexture(nil, "BACKGROUND")
    t:SetColorTexture(1, 1, 1, 1)
    local r, g, b, a = unpack(EDGE_COLOR)
    local dark, clear = CreateColor(r, g, b, a), CreateColor(r, g, b, 0)
    -- first color: bottom (VERTICAL) or left (HORIZONTAL)
    local ok = pcall(t.SetGradient, t, orientation, darkFirst and dark or clear, darkFirst and clear or dark)
    if not ok then t:SetColorTexture(r, g, b, a * 0.35) end
    return t
end

local edgeTop    = Edge("VERTICAL", false)
local edgeBottom = Edge("VERTICAL", true)
local edgeLeft   = Edge("HORIZONTAL", true)
local edgeRight  = Edge("HORIZONTAL", false)

local function LayoutEdges()
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    local th, tw = h * EDGE_RATIO, w * EDGE_RATIO * 0.6
    edgeTop:ClearAllPoints();    edgeTop:SetPoint("TOPLEFT");    edgeTop:SetPoint("TOPRIGHT");       edgeTop:SetHeight(th)
    edgeBottom:ClearAllPoints(); edgeBottom:SetPoint("BOTTOMLEFT"); edgeBottom:SetPoint("BOTTOMRIGHT"); edgeBottom:SetHeight(th)
    edgeLeft:ClearAllPoints();   edgeLeft:SetPoint("TOPLEFT");   edgeLeft:SetPoint("BOTTOMLEFT");    edgeLeft:SetWidth(tw)
    edgeRight:ClearAllPoints();  edgeRight:SetPoint("TOPRIGHT"); edgeRight:SetPoint("BOTTOMRIGHT");  edgeRight:SetWidth(tw)
end

-- slow pulse, in time with the heartbeat
local pulse = vignette:CreateAnimationGroup()
local pulseAlpha = pulse:CreateAnimation("Alpha")
pulseAlpha:SetFromAlpha(0.55); pulseAlpha:SetToAlpha(1)
pulseAlpha:SetDuration(BEAT_INTERVAL / 2)
pulse:SetLooping("BOUNCE")

local lowHealth, beatTicker = false, nil

local function SetLowHealth(active)
    if active == lowHealth then return end
    lowHealth = active
    if active then
        LayoutEdges()
        vignette:Show()
        pulse:Play()
        PlaySfx("heartbeat")
        beatTicker = C_Timer.NewTicker(BEAT_INTERVAL, function() PlaySfx("heartbeat") end)
    else
        pulse:Stop()
        vignette:Hide()
        if beatTicker then beatTicker:Cancel(); beatTicker = nil end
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
