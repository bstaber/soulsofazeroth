-- Souls of Azeroth - sons et effets sans bannière
--   salut / louange : /salut (/hi) et /louer (/praise), par vous ou un joueur proche
--   parade          : quand vous parez une attaque
--   estus           : quand vous buvez une potion de soins ou une pierre de soins
--   santé basse     : battements de cœur et bords de l'écran rougis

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
-- Émotes : salut et louange
------------------------------------------------------------------------
-- jeton d'émote du jeu -> fonctionnalité (et nom du son)
local EMOTE_TOKENS = { HELLO = "hello", HI = "hello", PRAISE = "praise" }
-- texte des émotes des autres joueurs (dépend de la langue du client)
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
    if type(text) ~= "string" or IsMe(sender) then return end -- vous : voir le hook
    local lower = text:lower()
    for kind, words in pairs(EMOTE_WORDS) do
        if On(kind) then
            for _, word in ipairs(words) do
                if lower:find(word, 1, true) then PlayEmote(kind); return end
            end
        end
    end
end)

-- vos propres émotes : on écoute la fonction d'émote du jeu (sans la modifier)
local function OnEmote(token)
    local kind = type(token) == "string" and EMOTE_TOKENS[token:upper()]
    if kind and On(kind) then PlayEmote(kind) end
end
if DoEmote then hooksecurefunc("DoEmote", OnEmote) end
if C_ChatInfo and C_ChatInfo.PerformEmote then hooksecurefunc(C_ChatInfo, "PerformEmote", OnEmote) end

AddTest("hello", function() PlaySfx("hello") end)
AddTest("praise", function() PlaySfx("praise") end)

------------------------------------------------------------------------
-- Parade (journal de combat : une attaque contre vous est "PARRY")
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
-- Estus : potions de soins et pierres de soins
------------------------------------------------------------------------
local POTION_SPELLS = {
    [439] = true, [440] = true, [441] = true,        -- potions de soins : mineure, inférieure, normale
    [2024] = true, [4042] = true, [17534] = true,    -- supérieure, excellente, majeure
}
-- repli par nom de sort, si l'ID n'est pas dans la liste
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
-- Santé basse : battements de cœur + bords de l'écran rouge sombre
------------------------------------------------------------------------
local LOW_HEALTH     = 0.25  -- en dessous : alerte
local RECOVER_HEALTH = 0.35  -- au-dessus : fin de l'alerte (évite le clignotement)
local BEAT_INTERVAL  = 1.1   -- secondes entre deux battements
local EDGE_RATIO     = 0.22  -- épaisseur des bords, en fraction de l'écran
local EDGE_COLOR     = { 0.30, 0.0, 0.0, 0.80 }

local vignette = CreateFrame("Frame", nil, UIParent)
vignette:SetFrameStrata("BACKGROUND") -- au-dessus du monde, sous l'interface
vignette:SetAllPoints(UIParent)
vignette:EnableMouse(false)
vignette:Hide()

local function Edge(orientation, darkFirst)
    local t = vignette:CreateTexture(nil, "BACKGROUND")
    t:SetColorTexture(1, 1, 1, 1)
    local r, g, b, a = unpack(EDGE_COLOR)
    local dark, clear = CreateColor(r, g, b, a), CreateColor(r, g, b, 0)
    -- 1re couleur : bas (VERTICAL) ou gauche (HORIZONTAL)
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

-- pulsation lente, au rythme du cœur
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
    return ok and ratio or nil -- nil si la santé est masquée par le client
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

-- test : 4 secondes d'alerte, puis retour à l'état réel
AddTest("lowhealth", function()
    SetLowHealth(true)
    C_Timer.After(4, function() SetLowHealth(false); CheckHealth() end)
end)

-- réglage modifié (addon ou fonctionnalité désactivé) : on revérifie
ns.OnSettingsChanged(CheckHealth)
