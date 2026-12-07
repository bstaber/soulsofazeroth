-- Souls of Azeroth - full-screen banner ("YOU DIED" style): queue, fonts,
-- animations and screen darkening.
-- Banners are requested by Core.lua (the "moments") and Messages.lua.

local ADDON, ns = ...
local PlaySfx = ns.PlaySfx

local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\"
local DEFAULT_FONT = "Fonts\\MORPHEUS.TTF"           -- gothic font shipped with WoW
local CUSTOM_FONT  = MEDIA .. "fonts\\title.ttf"       -- optional (e.g. Optimus Princeps)
local MAX_QUEUE    = 4     -- maximum number of queued banners
local MAX_WAIT     = 8     -- a banner queued for longer than this is dropped

local COLORS = {
    red  = { 0.62, 0.06, 0.06 },
    gold = { 0.93, 0.82, 0.55 },
    pale = { 0.95, 0.92, 0.85 },
}

local BANNER_HEIGHT = 190
local BANNER_Y      = 0.30 -- default banner center, as a fraction of the screen height from the top
local banner = CreateFrame("Frame", ADDON .. "Banner", UIParent)
banner:SetFrameStrata("FULLSCREEN_DIALOG")
banner:SetHeight(BANNER_HEIGHT)

-- recomputed for each banner: follows resolution and UI scale changes.
-- fraction: center position from the top (0.5 = middle of the screen)
local function PositionBanner(fraction)
    local y = -(UIParent:GetHeight() or 768) * (fraction or BANNER_Y)
    banner:ClearAllPoints()
    banner:SetPoint("LEFT", UIParent, "TOPLEFT", 0, y)
    banner:SetPoint("RIGHT", UIParent, "TOPRIGHT", 0, y)
end
banner:EnableMouse(false)
banner:Hide()

-- Two "looks":
--   ds: narrow, dense black band, muted colors, understated;
--   er: wider, softer band, warmer gold.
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
    -- VERTICAL: first color at the bottom, second at the top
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

-- Fonts. On this client SetFont throws when the file does not exist, so
-- each font is tried in pcall and failures are remembered.
-- Optimus Princeps SemiBold (fonts\title.ttf) lacks some accented lowercase
-- letters: text containing them is shown in Morpheus instead.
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

-- Animation: fade in, hold, fade out. The text itself stays still (a zoom
-- looked like lag in game).
local fadeGroup = banner:CreateAnimationGroup()
local fadeIn = fadeGroup:CreateAnimation("Alpha")
fadeIn:SetFromAlpha(0); fadeIn:SetToAlpha(1); fadeIn:SetOrder(1)
local fadeOut = fadeGroup:CreateAnimation("Alpha")
fadeOut:SetFromAlpha(1); fadeOut:SetToAlpha(0); fadeOut:SetOrder(2)
fadeGroup:SetToFinalAlpha(true)

-- Darken the whole screen behind the banner (YOU DIED)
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

-- Queue. "Urgent" banners (death, boss) jump ahead: they interrupt an
-- ordinary banner and clear the queue.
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
    token = token + 1 -- invalidates the current banner's safety timer
    current = nil
    fadeGroup:Stop()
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

    PositionBanner(b.y)
    banner:SetAlpha(0) -- the fade starts at 0: avoids a one-frame flash
    banner:Show()
    fadeGroup:Stop()
    fadeGroup:Play()

    -- big moments: lower the game's own sounds while ours plays (Ducking.lua)
    if b.duck and b.sound and ns.DuckGameSounds then ns.DuckGameSounds(fIn + hold) end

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

    -- safety timer in case the animation never reports its end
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

ns.ShowBanner = Show
ns.ClearBanners = ClearBanners
ns.ApplyFont = ApplyFont
ns.SetBannerTestMode = function(value) testMode = value and true or false end
