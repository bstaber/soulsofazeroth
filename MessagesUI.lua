-- Souls of Azeroth - messages au sol : fenêtre d'écriture, glyphe, lecture
-- et repères sur la carte du monde.

local ADDON, ns = ...
local Msg, Data, On, Print = ns.Msg, ns.MsgData, ns.On, ns.Print
local L = Data.UI

local GOLD   = { 0.93, 0.82, 0.55 }
local ORANGE = { 1.0, 0.55, 0.15 }
local GLYPH_TEXTURE = "Interface\\Cooldown\\star4"

------------------------------------------------------------------------
-- Éléments communs
------------------------------------------------------------------------
local function Box(name, width, height)
    local f = CreateFrame("Frame", name, UIParent)
    f:SetSize(width, height)
    f:SetFrameStrata("DIALOG")
    f:EnableMouse(true)
    f:Hide()
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(f)
    bg:SetColorTexture(0, 0, 0, 0.85)
    -- liseré doré d'un pixel
    for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT", 0, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", 0, 1 },
                            { "TOPLEFT", "BOTTOMLEFT", 1, 0 }, { "TOPRIGHT", "BOTTOMRIGHT", 1, 0 } }) do
        local t = f:CreateTexture(nil, "BORDER")
        t:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.6)
        t:SetPoint(side[1]); t:SetPoint(side[2])
        if side[3] == 1 then t:SetWidth(1) else t:SetHeight(1) end
    end
    if name and UISpecialFrames then tinsert(UISpecialFrames, name) end -- Échap ferme
    return f
end

local function Button(parent, width, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetScript("OnClick", onClick)
    return b
end

local function Text(parent, template)
    local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
    return fs
end

local function SetTitleText(fs, size, text)
    ns.ApplyFont(fs, size, text)
    fs:SetText(text)
end

------------------------------------------------------------------------
-- Fenêtre d'écriture : modèle, catégorie, mot
------------------------------------------------------------------------
local writer = Box(ADDON .. "Writer", 480, 250)
writer:SetPoint("CENTER", 0, 80)
local choice = { tpl = 1, cat = 1, word = 1 }
local writerRefresh = {}

local function Wrap(value, max)
    if value < 1 then return max end
    if value > max then return 1 end
    return value
end

local function Spinner(labelKey, y, getText, step)
    local label = Text(writer, "GameFontNormal")
    label:SetPoint("TOPLEFT", 20, y)
    local prev = Button(writer, 26, function() step(-1) end)
    prev:SetText("<")
    prev:SetPoint("TOPLEFT", 130, y + 4)
    local value = Text(writer)
    value:SetPoint("LEFT", prev, "RIGHT", 10, 0)
    value:SetWidth(250)
    local nextB = Button(writer, 26, function() step(1) end)
    nextB:SetText(">")
    nextB:SetPoint("LEFT", value, "RIGHT", 10, 0)
    writerRefresh[#writerRefresh + 1] = function()
        label:SetText(L(labelKey))
        value:SetText(getText())
    end
end

local writerTitle = Text(writer, "GameFontNormalLarge")
writerTitle:SetPoint("TOP", 0, -14)
local preview = Text(writer)
preview:SetPoint("TOP", 0, -150)
preview:SetWidth(440)
preview:SetTextColor(GOLD[1], GOLD[2], GOLD[3])

local function RefreshWriter()
    writerTitle:SetText(L("writeTitle"))
    for _, fn in ipairs(writerRefresh) do fn() end
    SetTitleText(preview, 22, Data.Text(choice.tpl, choice.cat, choice.word))
end

Spinner("template", -50, function() return string.format(Data.TemplateText(choice.tpl), "****") end,
    function(d) choice.tpl = Wrap(choice.tpl + d, Data.NUM_TEMPLATES); RefreshWriter() end)
Spinner("category", -80, function() return Data.CategoryName(choice.cat) end,
    function(d) choice.cat = Wrap(choice.cat + d, Data.NUM_CATEGORIES); choice.word = 1; RefreshWriter() end)
Spinner("word", -110, function() return Data.Word(choice.cat, choice.word) end,
    function(d) choice.word = Wrap(choice.word + d, Data.NumWords(choice.cat)); RefreshWriter() end)

local writeButton = Button(writer, 110, function()
    local ok, err = Msg.Write(choice.tpl, choice.cat, choice.word)
    if ok then
        writer:Hide()
        Print(L("written"))
    else
        Print(L(err))
    end
end)
writeButton:SetPoint("BOTTOMRIGHT", writer, "BOTTOM", -8, 16)
local cancelButton = Button(writer, 110, function() writer:Hide() end)
cancelButton:SetPoint("BOTTOMLEFT", writer, "BOTTOM", 8, 16)

writer:SetScript("OnShow", function()
    writeButton:SetText(L("write"))
    cancelButton:SetText(L("cancel"))
    RefreshWriter()
end)

function ns.OpenWriter()
    if not On("messages") then Print(L("errDisabled")); return end
    writer:Show()
end

------------------------------------------------------------------------
-- Lecture d'un message (au-dessus du glyphe)
------------------------------------------------------------------------
local reader = Box(ADDON .. "Reader", 500, 130)
reader:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 270)
local readerText = Text(reader)
readerText:SetPoint("TOP", 0, -22)
readerText:SetWidth(470)
local readerInfo = Text(reader, "GameFontDisableSmall")
readerInfo:SetPoint("TOP", readerText, "BOTTOM", 0, -8)

local nearby, readIndex = {}, 1
local RefreshReader

local appraiseButton = Button(reader, 100, function()
    local m = nearby[readIndex]
    if m and Msg.Appraise(m.id) then RefreshReader() end
end)
appraiseButton:SetPoint("BOTTOMRIGHT", reader, "BOTTOM", -56, 12)
local deleteButton = Button(reader, 100, function()
    local m = nearby[readIndex]
    if m and Msg.Delete(m.id) then Print(L("deleted")); reader:Hide() end
end)
deleteButton:SetPoint("BOTTOMRIGHT", reader, "BOTTOM", -56, 12)
local closeButton = Button(reader, 100, function() reader:Hide() end)
closeButton:SetPoint("BOTTOMLEFT", reader, "BOTTOM", 56, 12)
local prevButton = Button(reader, 26, function() readIndex = Wrap(readIndex - 1, #nearby); RefreshReader() end)
prevButton:SetText("<")
prevButton:SetPoint("BOTTOMLEFT", 12, 12)
local nextButton = Button(reader, 26, function() readIndex = Wrap(readIndex + 1, #nearby); RefreshReader() end)
nextButton:SetText(">")
nextButton:SetPoint("BOTTOMRIGHT", -12, 12)

function RefreshReader()
    local m = nearby[readIndex]
    if not m then reader:Hide(); return end
    readerText:SetTextColor(1, 1, 1)
    SetTitleText(readerText, 24, Data.Text(m.tpl, m.cat, m.word))
    local info = string.format(L("rating"), m.rating or 0)
    if Msg.IsMine(m) then info = info .. "  " .. L("yours") end
    if #nearby > 1 then info = string.format("%d/%d   ", readIndex, #nearby) .. info end
    readerInfo:SetText(info)
    appraiseButton:SetText(L("appraise"))
    deleteButton:SetText(L("delete"))
    closeButton:SetText(L("close"))
    local mine = Msg.IsMine(m)
    appraiseButton:SetShown(not mine)
    appraiseButton:SetEnabled(Msg.CanAppraise(m))
    deleteButton:SetShown(mine)
    prevButton:SetShown(#nearby > 1)
    nextButton:SetShown(#nearby > 1)
end

------------------------------------------------------------------------
-- Glyphe : apparaît quand un message est à portée
------------------------------------------------------------------------
local glyph = CreateFrame("Button", ADDON .. "Glyph", UIParent)
glyph:SetSize(220, 64)
glyph:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 200)
glyph:SetFrameStrata("MEDIUM")
glyph:Hide()
local glyphIcon = glyph:CreateTexture(nil, "ARTWORK")
glyphIcon:SetSize(44, 44)
glyphIcon:SetPoint("TOP", 0, 0)
glyphIcon:SetTexture(GLYPH_TEXTURE)
glyphIcon:SetBlendMode("ADD")
glyphIcon:SetVertexColor(ORANGE[1], ORANGE[2], ORANGE[3])
local glyphLabel = Text(glyph, "GameFontNormal")
glyphLabel:SetPoint("TOP", glyphIcon, "BOTTOM", 0, 2)
local glyphPulse = glyph:CreateAnimationGroup()
local glyphAlpha = glyphPulse:CreateAnimation("Alpha")
glyphAlpha:SetFromAlpha(0.6); glyphAlpha:SetToAlpha(1); glyphAlpha:SetDuration(0.9)
glyphPulse:SetLooping("BOUNCE")

glyph:SetScript("OnClick", function()
    readIndex = 1
    reader:Show()
    RefreshReader()
end)
glyph:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(L("glyphHint"))
    GameTooltip:Show()
end)
glyph:SetScript("OnLeave", function() GameTooltip:Hide() end)

local function IndexOf(list, m)
    for i, x in ipairs(list) do if x == m then return i end end
end

Msg.OnNearby(function(list)
    local current = reader:IsShown() and nearby[readIndex]
    nearby = list
    ns.MsgUI.nearbyCount = #list
    if #list == 0 then
        if glyph:IsShown() then glyphPulse:Stop(); glyph:Hide() end
        reader:Hide()
        return
    end
    glyphLabel:SetText(#list > 1 and string.format("%s (%d)", L("glyph"), #list) or L("glyph"))
    if not glyph:IsShown() then glyph:Show(); glyphPulse:Play() end
    if current then
        local i = IndexOf(list, current)
        if i then readIndex = i; RefreshReader() else reader:Hide() end
    end
end)

------------------------------------------------------------------------
-- Repères sur la carte du monde
------------------------------------------------------------------------
local MAX_PINS = 300
local pins = {}

local function Pin(i, canvas)
    local pin = pins[i]
    if not pin then
        pin = CreateFrame("Frame", nil, canvas)
        pin:SetSize(16, 16)
        pin:EnableMouse(true)
        local tex = pin:CreateTexture(nil, "OVERLAY")
        tex:SetAllPoints(pin)
        tex:SetTexture(GLYPH_TEXTURE)
        tex:SetBlendMode("ADD")
        tex:SetVertexColor(ORANGE[1], ORANGE[2], ORANGE[3])
        pin:SetScript("OnEnter", function(self)
            local m = self.message
            if not m then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(Data.Text(m.tpl, m.cat, m.word), 1, 1, 1)
            GameTooltip:AddLine(string.format(L("rating"), m.rating or 0), 0.7, 0.7, 0.7)
            GameTooltip:Show()
        end)
        pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
        pins[i] = pin
    end
    pin:SetParent(canvas)
    pin:SetFrameLevel(canvas:GetFrameLevel() + 2000)
    return pin
end

local function RefreshPins()
    for _, pin in ipairs(pins) do pin:Hide() end
    if not (WorldMapFrame and WorldMapFrame:IsShown() and ns.GetDB() and On("messages")) then return end
    local mapID = WorldMapFrame:GetMapID()
    local canvas = WorldMapFrame.GetCanvas and WorldMapFrame:GetCanvas()
    if not (mapID and canvas and C_Map.GetMapPosFromWorldPos and CreateVector2D) then return end
    local w, h = canvas:GetSize()
    local n = 0
    for _, m in pairs(Msg.All()) do
        if n >= MAX_PINS then break end
        local ok, _, pos = pcall(C_Map.GetMapPosFromWorldPos, m.cont, CreateVector2D(m.wx, m.wy), mapID)
        if ok and pos then
            local x, y = pos:GetXY()
            if x >= 0 and x <= 1 and y >= 0 and y <= 1 then
                n = n + 1
                local pin = Pin(n, canvas)
                pin.message = m
                pin:ClearAllPoints()
                pin:SetPoint("CENTER", canvas, "TOPLEFT", x * w, -y * h)
                pin:Show()
            end
        end
    end
end

local function HookMap()
    if not WorldMapFrame or WorldMapFrame.soulsHooked then return end
    WorldMapFrame.soulsHooked = true
    WorldMapFrame:HookScript("OnShow", RefreshPins)
    if WorldMapFrame.OnMapChanged then hooksecurefunc(WorldMapFrame, "OnMapChanged", RefreshPins) end
end
HookMap()
ns.Listen("ADDON_LOADED", function(name) if name == "Blizzard_WorldMap" then HookMap() end end)

Msg.OnChanged(function()
    RefreshPins()
    if reader:IsShown() then RefreshReader() end
end)

------------------------------------------------------------------------
-- Test (bouton des options, /souls test messages) : ouvre l'écriture
------------------------------------------------------------------------
ns.AddTest("messages", function() ns.OpenWriter() end, true)

ns.MsgUI = { nearbyCount = 0, RefreshPins = RefreshPins }
