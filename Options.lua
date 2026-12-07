-- Souls of Azeroth - options page (Options > AddOns > Souls of Azeroth)
-- Open it directly with /souls config

local ADDON, ns = ...
local T = ns.T

-- Features: key in DB.features, labels, matching test
local FEATURES = {
    { key = "death",     label = "featDeath",     desc = "featDeathD",     test = "death" },
    { key = "retrieved", label = "featRetrieved", desc = "featRetrievedD", test = "retrieved" },
    { key = "boss",      label = "featBoss",      desc = "featBossD",      test = "boss" },
    { key = "elite",     label = "featElite",     desc = "featEliteD",     test = "great" },
    { key = "rest",      label = "featRest",      desc = "featRestD",      test = "rest" },
    { key = "level",     label = "featLevel",     desc = "featLevelD",     test = "level" },
    { key = "zone",      label = "featZone",      desc = "featZoneD",      test = "zone" },
    { key = "summon",    label = "featSummon",    desc = "featSummonD",    test = "summon" },
    { key = "hello",     label = "featHello",     desc = "featHelloD",     test = "hello" },
    { key = "praise",    label = "featPraise",    desc = "featPraiseD",    test = "praise" },
    { key = "emotes",    label = "featEmotes",    desc = "featEmotesD",    test = "emotes" },
    { key = "parry",     label = "featParry",     desc = "featParryD",     test = "parry" },
    { key = "estus",     label = "featEstus",     desc = "featEstusD",     test = "estus" },
    { key = "lowhealth", label = "featLowHealth", desc = "featLowHealthD", test = "lowhealth" },
    { key = "messages",  label = "featMessages",  desc = "featMessagesD",  test = "messages" },
}

local STYLES = { { "ds", "styleDS" }, { "er", "styleER" }, { "mix", "styleMix" } }
local LANGS  = { { "auto", "langAuto" }, { "fr", "Français" }, { "en", "English" } }

local LEFT, ROW = 16, 26
local COL_DESC, COL_TEST = 250, 520

local panel = CreateFrame("Frame", ADDON .. "OptionsPanel")
panel.name = "Souls of Azeroth"
panel:Hide()

-- Everything to refresh when the page is shown (texts and states)
local refreshers = {}
local function OnRefresh(fn) refreshers[#refreshers + 1] = fn end

local function Label(parent, template, key)
    local fs = parent:CreateFontString(nil, "ARTWORK", template)
    fs:SetJustifyH("LEFT")
    -- translation key, or literal text when no such key exists (e.g. "English")
    OnRefresh(function() fs:SetText(T(key)) end)
    return fs
end

local function Check(parent, labelKey, get, set)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(26, 26)
    local text = Label(cb, "GameFontHighlight", labelKey)
    text:SetPoint("LEFT", cb, "RIGHT", 4, 1)
    cb:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
    OnRefresh(function() cb:SetChecked(get()) end)
    return cb
end

local function Button(parent, labelKey, width, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    OnRefresh(function() b:SetText(T(labelKey)) end)
    b:SetScript("OnClick", onClick)
    return b
end

-- Group of buttons with a single selection (style, language)
local function Choice(parent, titleKey, options, get, set, y)
    local title = Label(parent, "GameFontNormal", titleKey)
    title:SetPoint("TOPLEFT", LEFT, y)
    local buttons = {}
    for i, opt in ipairs(options) do
        local value, key = opt[1], opt[2]
        local b = Button(parent, key, 110, function()
            set(value)
            for _, fn in ipairs(refreshers) do fn() end
        end)
        b:SetPoint("TOPLEFT", LEFT + 170 + (i - 1) * 116, y + 4)
        buttons[value] = b
    end
    OnRefresh(function()
        local current = get()
        for value, b in pairs(buttons) do
            if value == current then b:LockHighlight() else b:UnlockHighlight() end
        end
    end)
end

local function Build()
    local DB = ns.GetDB()
    local y = -16

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", LEFT, y)
    title:SetText("|cffe8d08aSouls of Azeroth|r")
    y = y - 22
    local sub = Label(panel, "GameFontHighlightSmall", "optSubtitle")
    sub:SetPoint("TOPLEFT", LEFT, y)
    y = y - 28

    local enabled = Check(panel, "optEnabled", function() return DB.enabled end,
        function(v) ns.SetEnabled(v) end)
    enabled:SetPoint("TOPLEFT", LEFT, y)
    y = y - ROW - 10

    Choice(panel, "optStyle", STYLES, function() return DB.style end,
        function(v) DB.style = v end, y)
    y = y - ROW - 4
    Choice(panel, "optLang", LANGS, function() return DB.lang end,
        function(v) DB.lang = v end, y)
    y = y - ROW - 8

    local sfx = Check(panel, "optSfx", function() return DB.sfx end,
        function(v) DB.sfx = v; ns.SettingsChanged() end)
    sfx:SetPoint("TOPLEFT", LEFT, y)
    local music = Check(panel, "optMusic", function() return DB.music end,
        function(v) ns.SetMusicEnabled(v) end)
    music:SetPoint("TOPLEFT", LEFT + 250, y)
    y = y - ROW
    local duck = Check(panel, "optDuck", function() return DB.duck end,
        function(v) DB.duck = v; ns.SettingsChanged() end)
    duck:SetPoint("TOPLEFT", LEFT, y)
    y = y - ROW - 12

    local header = Label(panel, "GameFontNormal", "optFeatures")
    header:SetPoint("TOPLEFT", LEFT, y)
    local testAll = Button(panel, "optTestAll", 100, function()
        local list = {}
        for _, feat in ipairs(FEATURES) do
            if feat.key ~= "messages" then list[#list + 1] = feat.test end -- opens a window
        end
        ns.RunTests(list)
    end)
    testAll:SetPoint("TOPLEFT", COL_TEST - 40, y + 4)
    y = y - ROW

    for _, feat in ipairs(FEATURES) do
        local key = feat.key
        local cb = Check(panel, feat.label, function() return DB.features[key] ~= false end,
            function(v)
                DB.features[key] = v
                ns.SettingsChanged()
            end)
        cb:SetPoint("TOPLEFT", LEFT, y)

        local desc = Label(panel, "GameFontDisableSmall", feat.desc)
        desc:SetPoint("TOPLEFT", COL_DESC, y - 7)

        local test = Button(panel, "optTest", 60, function() ns.RunTests({ feat.test }) end)
        test:SetPoint("TOPLEFT", COL_TEST, y - 2)
        y = y - ROW
    end
end

local built = false
panel:SetScript("OnShow", function()
    if not ns.GetDB() then return end
    if not built then Build(); built = true end
    for _, fn in ipairs(refreshers) do fn() end
end)

------------------------------------------------------------------------
-- Registration in the game options (new and old interface)
------------------------------------------------------------------------
local category
if Settings and Settings.RegisterCanvasLayoutCategory then
    category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
    Settings.RegisterAddOnCategory(category)
elseif InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(panel)
end

function ns.OpenOptions()
    if category and Settings.OpenToCategory then
        local id = category.GetID and category:GetID() or category.ID
        Settings.OpenToCategory(id)
    elseif InterfaceOptionsFrame_OpenToCategory then
        -- called twice: known workaround for the old interface
        InterfaceOptionsFrame_OpenToCategory(panel)
        InterfaceOptionsFrame_OpenToCategory(panel)
    end
end
