-- Souls of Azeroth - ground messages: storage, position and sharing.
--
-- Sharing: a hidden chat channel shared by every player on the realm who
-- has the addon. Only numbers travel (template, category, word), never free
-- text. Format: op;field;field;... (see Encode).
--   W: message written (the sender must be its author)
--   G: message relayed (gossip, for players who were offline when it was written)
--   A: message appraised (the sender must be the appraiser)
--   D: message deleted (the sender must be its author)

local _, ns = ...
local On, Listen, AddTest, Print = ns.On, ns.Listen, ns.AddTest, ns.Print
local Data = ns.MsgData

local PREFIX           = "SoulsAzMsg"
local CHANNEL          = "SoulsOfAzeroth"
local CHANNEL_PASSWORD = "praisethesun"
local JOIN_DELAY       = 10     -- seconds after login (keeps General/Trade as channels 1/2)
local RADIUS           = 12     -- meters: distance at which a message is visible
local SCAN_INTERVAL    = 0.5
local MAX_STORED       = 400    -- messages kept per realm
local MAX_OWN          = 10     -- messages per player
local WRITE_COOLDOWN   = 15
local SEND_GAP         = 1.2    -- seconds between two channel sends
local GOSSIP_MIN, GOSSIP_RANDOM = 180, 120
local GOSSIP_COUNT     = 2
local GOSSIP_QUIET     = 1800   -- do not relay a message heard in the last 30 min
local BUSY_LIMIT       = 20     -- messages heard per minute above which we stop relaying
local MAX_RATERS       = 50

local Msg = {}
ns.Msg = Msg

------------------------------------------------------------------------
-- Identity and storage
------------------------------------------------------------------------
local function RealmSuffix()
    local r = GetNormalizedRealmName and GetNormalizedRealmName()
    if not r or r == "" then r = (GetRealmName() or ""):gsub("[%s%-]", "") end
    return r
end

local function FullName(name)
    if not name or name == "" then return nil end
    if name:find("-", 1, true) then return name end
    return name .. "-" .. RealmSuffix()
end

local function Me() return FullName(UnitName("player")) end

local function Store()
    local DB = ns.GetDB()
    DB.messages = DB.messages or {}
    local realm = GetRealmName() or "?"
    DB.messages[realm] = DB.messages[realm] or {}
    return DB.messages[realm]
end

local changedCallbacks = {}
function Msg.OnChanged(fn) changedCallbacks[#changedCallbacks + 1] = fn end
local function Changed()
    for _, fn in ipairs(changedCallbacks) do pcall(fn) end
end

function Msg.All() return Store() end
function Msg.IsMine(m) return m.author == Me() end

------------------------------------------------------------------------
-- Position (meters, world coordinates; nil in instances)
------------------------------------------------------------------------
function Msg.Position()
    local ok, cont, wx, wy, mapID = pcall(function()
        if IsInInstance() then return end
        local mapID = C_Map.GetBestMapForUnit("player")
        if not mapID then return end
        local pos = C_Map.GetPlayerMapPosition(mapID, "player")
        if not pos then return end
        local cont, world = C_Map.GetWorldPosFromMapPos(mapID, pos)
        if not cont or not world then return end
        return cont, world.x, world.y, mapID
    end)
    if ok and cont then return cont, wx, wy, mapID end
end

------------------------------------------------------------------------
-- Encoding and validation
------------------------------------------------------------------------
local function Encode(op, m)
    return table.concat({ op, m.id, m.author, m.cont, string.format("%.1f", m.wx),
        string.format("%.1f", m.wy), m.mapID or 0, m.tpl, m.cat, m.word, m.time, m.rating or 0 }, ";")
end

local function Decode(fields)
    local m = {
        id = fields[2], author = fields[3], cont = tonumber(fields[4]),
        wx = tonumber(fields[5]), wy = tonumber(fields[6]), mapID = tonumber(fields[7]),
        tpl = tonumber(fields[8]), cat = tonumber(fields[9]), word = tonumber(fields[10]),
        time = tonumber(fields[11]), rating = tonumber(fields[12]) or 0,
    }
    if type(m.id) ~= "string" or #m.id > 64 or m.id == "" then return nil end
    if type(m.author) ~= "string" or #m.author > 48 or not m.author:find("-", 1, true) then return nil end
    if not (m.cont and m.wx and m.wy and m.time) then return nil end
    if math.abs(m.wx) > 100000 or math.abs(m.wy) > 100000 then return nil end
    if not Data.Valid(m.tpl, m.cat, m.word) then return nil end
    m.rating = math.max(0, math.min(m.rating, 9999))
    return m
end

------------------------------------------------------------------------
-- Sending on the channel (queue, one send every SEND_GAP s)
------------------------------------------------------------------------
local outbox, sending = {}, false

local function ChannelID()
    local id = GetChannelName(CHANNEL)
    return (id and id > 0) and id or nil
end

local function Flush()
    local text = table.remove(outbox, 1)
    if not text then sending = false; return end
    local id = ChannelID()
    if id and C_ChatInfo and C_ChatInfo.SendAddonMessage then
        pcall(C_ChatInfo.SendAddonMessage, PREFIX, text, "CHANNEL", id)
    end
    C_Timer.After(SEND_GAP, Flush)
end

local function Send(text)
    if #outbox > 20 then return end -- channel unavailable: do not pile up
    outbox[#outbox + 1] = text
    if not sending then sending = true; Flush() end
end

------------------------------------------------------------------------
-- Adding, pruning, deleting
------------------------------------------------------------------------
local function Count(store, author)
    local n, own = 0, {}
    for id, m in pairs(store) do
        n = n + 1
        if author and m.author == author then own[#own + 1] = m end
    end
    return n, own
end

local function Prune(store)
    local n = Count(store)
    if n <= MAX_STORED then return end
    local list, me = {}, Me()
    for _, m in pairs(store) do
        if m.author ~= me then list[#list + 1] = m end
    end
    -- lowest-rated and oldest go first
    table.sort(list, function(a, b)
        local sa, sb = (a.rating or 0) * 3 * 86400 + a.time, (b.rating or 0) * 3 * 86400 + b.time
        return sa < sb
    end)
    for i = 1, n - MAX_STORED do
        if list[i] then store[list[i].id] = nil end
    end
end

-- returns true if the message is new
local function Add(m)
    local store = Store()
    local known = store[m.id]
    if known then
        if (m.rating or 0) > (known.rating or 0) then known.rating = m.rating end
        return false
    end
    local _, own = Count(store, m.author)
    if #own >= MAX_OWN * 2 then return false end -- author is too prolific
    m.raters = {}
    store[m.id] = m
    Prune(store)
    return true
end

function Msg.Delete(id)
    local store = Store()
    local m = store[id]
    if not m or not Msg.IsMine(m) then return false end
    store[id] = nil
    Send("D;" .. id)
    Changed()
    return true
end

------------------------------------------------------------------------
-- Writing and appraising
------------------------------------------------------------------------
local lastWrite = -math.huge

function Msg.Write(tpl, cat, word)
    if not On("messages") then return false, "errDisabled" end
    if GetTime() - lastWrite < WRITE_COOLDOWN then return false, "errCooldown" end
    local cont, wx, wy, mapID = Msg.Position()
    if not cont then return false, "errPosition" end
    if not Data.Valid(tpl, cat, word) then return false, "errPosition" end

    local me = Me()
    local store = Store()
    local _, own = Count(store, me)
    table.sort(own, function(a, b) return a.time < b.time end)
    for i = 1, #own - MAX_OWN + 1 do Msg.Delete(own[i].id) end

    local m = {
        id = string.format("%s:%x%03d", UnitName("player"), time(), math.random(0, 999)),
        author = me, cont = cont, wx = wx, wy = wy, mapID = mapID,
        tpl = tpl, cat = cat, word = word, time = time(), rating = 0,
    }
    Add(m)
    lastWrite = GetTime()
    Send(Encode("W", m))
    Changed()
    return true
end

function Msg.CanAppraise(m)
    return m and not Msg.IsMine(m) and not m.appraised
end

function Msg.Appraise(id)
    local m = Store()[id]
    if not Msg.CanAppraise(m) then return false end
    m.appraised = true
    m.rating = (m.rating or 0) + 1
    Send("A;" .. id .. ";" .. Me())
    Changed()
    return true
end

------------------------------------------------------------------------
-- Receiving
------------------------------------------------------------------------
local heard = {}          -- id -> last time heard on the channel
local heardTimes = {}     -- timestamps of received messages (channel load)

local function NoteTraffic()
    local now = GetTime()
    heardTimes[#heardTimes + 1] = now
    while heardTimes[1] and now - heardTimes[1] > 60 do table.remove(heardTimes, 1) end
end

-- banner for the author (the caller updates the rating)
local function OnAppraised(m)
    if ns.ShowBanner then
        ns.ShowBanner({ title = Data.UI("appraisedTitle"), subtitle = Data.Text(m.tpl, m.cat, m.word),
            color = "gold", size = 40, hold = 2.5, sound = "retrieved" })
    end
end

local handlers = {}

function handlers.W(fields, sender)
    local m = Decode(fields)
    if not m or m.author ~= sender then return end
    heard[m.id] = GetTime()
    if Add(m) then Changed() end
end

function handlers.G(fields)
    local m = Decode(fields)
    if not m then return end
    heard[m.id] = GetTime()
    local store = Store()
    local known = store[m.id]
    -- your message was appraised while you were away
    if known and Msg.IsMine(known) and m.rating > (known.rating or 0) then
        known.rating = m.rating
        OnAppraised(known)
        Changed()
        return
    end
    if Add(m) then Changed() end
end

function handlers.A(fields, sender)
    local id, rater = fields[2], fields[3]
    if not id or rater ~= sender then return end
    local m = Store()[id]
    if not m or m.raters[rater] then return end
    local n = 0
    for _ in pairs(m.raters) do n = n + 1 end
    if n < MAX_RATERS then m.raters[rater] = true end
    m.rating = (m.rating or 0) + 1
    if Msg.IsMine(m) then OnAppraised(m) end
    Changed()
end

function handlers.D(fields, sender)
    local store = Store()
    local m = store[fields[2] or ""]
    if m and m.author == sender then
        store[m.id] = nil
        Changed()
    end
end

-- in instances, chat arrives as secret values that can't be read: skip it
local IsSecret = issecretvalue or function() return false end

Listen("CHAT_MSG_ADDON", function(prefix, text, channel, sender)
    if IsSecret(prefix) or IsSecret(text) or IsSecret(channel) or IsSecret(sender) then return end
    if prefix ~= PREFIX or channel ~= "CHANNEL" or type(text) ~= "string" then return end
    if not On("messages") then return end
    sender = FullName(sender)
    if sender == Me() then return end -- our own send, echoed back by the server
    NoteTraffic()
    local fields = { strsplit(";", text) }
    local handler = handlers[fields[1]]
    if handler then handler(fields, sender) end
end)

------------------------------------------------------------------------
-- Gossip: relay a few rarely heard messages
------------------------------------------------------------------------
local function Gossip()
    C_Timer.After(GOSSIP_MIN + math.random(0, GOSSIP_RANDOM), Gossip)
    if not On("messages") or not ChannelID() or #heardTimes >= BUSY_LIMIT then return end
    if InCombatLockdown and InCombatLockdown() then return end
    local now, me, list = GetTime(), Me(), {}
    for id, m in pairs(Store()) do
        if not heard[id] or now - heard[id] > GOSSIP_QUIET then
            local score = (m.rating or 0) + (m.author == me and 5 or 0) + math.random()
            list[#list + 1] = { m = m, score = score }
        end
    end
    table.sort(list, function(a, b) return a.score > b.score end)
    for i = 1, math.min(GOSSIP_COUNT, #list) do
        heard[list[i].m.id] = now
        Send(Encode("G", list[i].m))
    end
end

------------------------------------------------------------------------
-- Channel: join (hidden from chat windows) or leave
------------------------------------------------------------------------
local function HideChannel()
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
        local frame = _G["ChatFrame" .. i]
        if frame and ChatFrame_RemoveChannel then pcall(ChatFrame_RemoveChannel, frame, CHANNEL) end
    end
end

local function UpdateChannel()
    local joined = ChannelID() ~= nil
    if On("messages") and not joined then
        pcall(JoinTemporaryChannel, CHANNEL, CHANNEL_PASSWORD)
        C_Timer.After(1, HideChannel)
    elseif not On("messages") and joined then
        pcall(LeaveChannelByName, CHANNEL)
    end
end

local started = false
Listen("PLAYER_ENTERING_WORLD", function()
    if started then return end
    started = true
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    end
    C_Timer.After(JOIN_DELAY, UpdateChannel)
    C_Timer.After(JOIN_DELAY + GOSSIP_MIN / 2, Gossip)
end)

ns.OnSettingsChanged(function()
    if started then UpdateChannel() end
    Changed()
end)

------------------------------------------------------------------------
-- Nearby messages (checked every SCAN_INTERVAL s)
------------------------------------------------------------------------
local nearbyCallbacks = {}
function Msg.OnNearby(fn) nearbyCallbacks[#nearbyCallbacks + 1] = fn end

local function Scan()
    local list = {}
    if ns.GetDB() and On("messages") then
        local cont, x, y = Msg.Position()
        if cont then
            for _, m in pairs(Store()) do
                if m.cont == cont then
                    local d = math.sqrt((m.wx - x) ^ 2 + (m.wy - y) ^ 2)
                    if d <= RADIUS then list[#list + 1] = { m = m, d = d } end
                end
            end
            table.sort(list, function(a, b) return a.d < b.d end)
        end
    end
    for i, e in ipairs(list) do list[i] = e.m end
    for _, fn in ipairs(nearbyCallbacks) do pcall(fn, list) end
end
C_Timer.NewTicker(SCAN_INTERVAL, Scan)
Msg.Scan = Scan

function Msg.Stats()
    local n, own = Count(Store(), Me())
    Print(string.format(Data.UI("stats"), n, #own))
end
