-- Souls of Azeroth - out-of-game tests.
-- Simulates the minimum WoW API, loads the files in .toc order, then fires
-- events and checks the sounds played and the resulting state.
-- Run: uv run tests/run.py   (see tests/run.py)

ROOT = ROOT or "./"

------------------------------------------------------------------------
-- Simulated WoW API
------------------------------------------------------------------------
local now, timers, shown, log = 100, {}, {}, {}
local S = { zone="Elwynn Forest", resting=false, dead=false, inst=false, target=nil, mapID=37 }
function GetTime() return now end
C_Timer = { After=function(d,fn) timers[#timers+1]={t=now+d,fn=fn} end }
local function tick() local i=1
  while i<=#timers do local tm=timers[i]; if tm.t<=now then table.remove(timers,i); tm.fn() else i=i+1 end end end
local function advance(d) local target=now+d; while now<target do now=math.min(target,now+0.1); tick() end end
local function anim() local a={}; return setmetatable(a,{__index=function() return function() return a end end}) end
local function obj(kind)
  local o={_shown=false,_alpha=1}
  return setmetatable(o,{__index=function(t,k)
    if k=="Show" then return function(s) s._shown=true end end
    if k=="Hide" then return function(s) s._shown=false end end
    if k=="SetAlpha" then return function(s,a) s._alpha=a end end
    if k=="SetText" then return function(s,x) s._text=x end end
    if k=="SetFont" then return function(s,p) if p:find("title.ttf") then error("Invalid font asset: file not found") end; s._font=p; return true end end
    if k=="CreateTexture" or k=="CreateFontString" then return function() return obj() end end
    if k=="CreateAnimationGroup" then return function() local g=anim(); g.CreateAnimation=function() return anim() end; return g end end
    if k=="RegisterEvent" then return function(s,e) s.ev=s.ev or {}; s.ev[e]=true end end
    if k=="SetScript" then return function(s,n,fn) s[n]=fn end end
    return function() end end})
end
local frames={}; local named={}
function CreateFrame(_, name) local o=obj(); frames[#frames+1]=o; if name then named[name]=o end; return o end
UIParent=obj(); function CreateColor() return {} end
STANDARD_TEXT_FONT="x"; SOUNDKIT={}
function PlaySoundFile() return false end; function PlaySound() end
function PlayMusic() end; function StopMusic() end
function GetLocale() return "enUS" end
function IsInInstance() return S.inst, S.inst and "party" or "none" end
function GetZoneText() return S.zone end
function IsResting() return S.resting end
function UnitIsDeadOrGhost() return S.dead end
function UnitLevel() return 10 end
C_Map={GetBestMapForUnit=function() return S.mapID end, GetMapInfo=function(id) return {mapID=id,mapType=3,parentMapID=0} end,
  GetPlayerMapPosition=function() return {x=POS.x,y=POS.y} end,
  GetWorldPosFromMapPos=function(m,p) return 0, {x=p.x*1000,y=p.y*1000} end}
function UnitExists(u) return u=="target" and S.target~=nil end
function UnitIsPlayer() return false end
function UnitIsDead(u) return S.target and S.target.dead end
function UnitCanAttack() return true end
function UnitIsFriend() return false end
function UnitIsTapDenied() return false end
function UnitGUID(u) if u=="player" then return "PLAYER" end return S.target and S.target.guid end
function UnitClassification(u) return S.target and S.target.c end
local cleu
function CombatLogGetCurrentEventInfo() return unpack(cleu,1,15) end
COMBATLOG_OBJECT_AFFILIATION_MINE=1
wipe=function(t) for k in pairs(t) do t[k]=nil end return t end
local errs={}
function geterrorhandler() return function(e) errs[#errs+1]=e end end
local prints={}
print=function(m) prints[#prints+1]=m end
SlashCmdList={}
POS={x=0.1,y=0.1}
local sent, chan = {}, 5
C_ChatInfo={ SendAddonMessage=function(p,t,c,id) sent[#sent+1]=t end, RegisterAddonMessagePrefix=function() end }
function GetChannelName() return chan end
local joined, left = 0, 0
function JoinTemporaryChannel() joined=joined+1; chan=5 end
function LeaveChannelByName() left=left+1; chan=0 end
function GetRealmName() return "Realm" end
function GetNormalizedRealmName() return "Realm" end
function strsplit(d,str) local t={} for p in (str..d):gmatch("(.-)"..d:gsub("%p","%%%0")) do t[#t+1]=p end return unpack(t) end
function time() return 1700000000 + math.floor(now) end
UISpecialFrames={}; tinsert=table.insert
GameTooltip=setmetatable({},{__index=function() return function() end end})
function InCombatLockdown() return false end
function CreateVector2D(x,y) return {x=x,y=y,GetXY=function(v) return v.x,v.y end} end
local HP={cur=100,max=100}
function UnitHealth() return HP.cur end
function UnitHealthMax() return HP.max end
local spellNames={[99999]="Major Healing Potion"}
function GetSpellInfo(id) return spellNames[id] end
C_Timer.NewTicker=function(d,fn) local t={c=false}; local function loop() if not t.c then fn(); C_Timer.After(d,loop) end end; C_Timer.After(d,loop); t.Cancel=function() t.c=true end; return t end
UIParent.GetWidth=function() return 1920 end
UIParent.GetHeight=function() return 1080 end
function CopyTable(t) local r={} for k,v in pairs(t) do r[k]=type(v)=="table" and CopyTable(v) or v end return r end
local opened
Settings={ RegisterCanvasLayoutCategory=function(p,n) return {GetID=function() return 42 end} end,
           RegisterAddOnCategory=function() end, OpenToCategory=function(id) opened=id end }
local hooks={}
function hooksecurefunc(a,b,c) if type(a)=="string" then hooks[a]=b else hooks[b]=c end end
function DoEmote() end
function ConfirmSummon() end
function UnitName() return "Khorzak" end
local CVARS={Sound_MasterVolume="1", Sound_SFXVolume="0.8", Sound_AmbienceVolume="0.6",
  Sound_DialogVolume="1", Sound_MusicVolume="0.4"}
function GetCVar(k) return CVARS[k] end
function SetCVar(k,v) CVARS[k]=tostring(v) end
local muted={}
function MuteSoundFile(id) muted[id]=true end
function UnmuteSoundFile(id) muted[id]=nil end
local EXPLORED={[1429]=true}  -- zones explored before the addon was installed
C_MapExplorationInfo={GetExploredMapTextures=function(id) return EXPLORED[id] and {{}} or {} end}
C_Map.GetMapChildrenInfo=function(id) if id==1415 then return {{mapID=1429},{mapID=1430}} end return {} end

local ns={}
-- load files in .toc order
local ev, banner
for line in io.lines(ROOT.."SoulsOfAzeroth.toc") do
  local f=line:match("^%s*([%w_]+%.lua)%s*$")
  if f then
    local before=#frames
    assert(loadfile(ROOT..f))("SoulsOfAzeroth", ns)
    if f=="Core.lua" then ev=frames[#frames] end
    if f=="Banner.lua" then banner=frames[before+1] end
  end
end

------------------------------------------------------------------------
-- Test helpers: banners are observed through the sounds they play
------------------------------------------------------------------------
local function fire(e,...) ev.OnEvent(ev,e,...) end
local sounds={}
PlaySoundFile=function(p) sounds[#sounds+1]=p:match("sounds\\(.-)%.ogg"); return true end

local passed, failed = 0, 0
local function check(name, cond)
  if cond then passed=passed+1 else failed=failed+1 end
  io.write((cond and "PASS " or "FAIL ")..name.."\n")
end
local function last() return sounds[#sounds] end
local function reset() sounds={} end

------------------------------------------------------------------------
-- Tests
------------------------------------------------------------------------

SoulsOfAzerothDB={enabled=true, style="ds", sfx=true}
fire("ADDON_LOADED","SoulsOfAzeroth")
SoulsOfAzerothDB.dedicationShown=true
fire("PLAYER_ENTERING_WORLD", true, false); advance(5)
check("no banner on initial login", #sounds==0)
check("initial zone recorded", SoulsOfAzerothCharDB.zones[37]==true)

-- 1a: enter dungeon through loading screen
reset(); fire("PLAYER_LEAVING_WORLD"); S.zone="Blackrock Depths"; S.inst=true; S.mapID=242
fire("ZONE_CHANGED_NEW_AREA"); fire("PLAYER_ENTERING_WORLD", false, false); advance(5)
check("dungeon zone banner after loading screen", last()=="new_area")
-- 1c: die in dungeon, ghost back through portal
S.inst=false; S.zone="Burning Steppes"; S.mapID=46
reset(); S.dead=true; fire("PLAYER_DEAD"); check("death banner", last()=="you_died"); advance(10)
fire("PLAYER_LEAVING_WORLD"); S.dead=false; S.zone="Blackrock Depths"; S.inst=true; S.mapID=242
fire("PLAYER_UNGHOST"); fire("PLAYER_ENTERING_WORLD", false, false); reset(); advance(5)
check("retrieved after portal revive", sounds[1]=="retrieved")
check("known dungeon not 'new'", #sounds==1)
advance(10)
-- 1b: hearth into inn across a loading screen
reset(); fire("PLAYER_LEAVING_WORLD"); S.inst=false; S.zone="Ironforge"; S.mapID=87; S.resting=true
fire("PLAYER_ENTERING_WORLD", false, false); advance(9)
local hasRest=false; for _,s in ipairs(sounds) do if s=="bonfire" or s=="grace" then hasRest=true end end
check("rest banner after hearth loading screen", hasRest)
advance(20)
-- 2: death interrupts current banner and clears queue
reset(); SlashCmdList.SOULSOFAZEROTH("test level"); advance(0.1)
for i=1,6 do SlashCmdList.SOULSOFAZEROTH("") SlashCmdList.SOULSOFAZEROTH("") end -- toggling spams activate
reset(); S.dead=true; fire("PLAYER_DEAD")
check("death plays immediately", last()=="you_died")
advance(12); check("queue cleared after death", #sounds==1)
S.dead=false; fire("PLAYER_ALIVE"); advance(10)
-- test all plays all 10
reset(); SlashCmdList.SOULSOFAZEROTH("test all"); advance(80)
check("test all plays every banner ("..#sounds.." sounds)", #sounds>=8)
-- 3: CLEU PARTY_KILL on a non-target elite
reset(); S.target={guid="G1", c="elite", dead=false}; fire("PLAYER_TARGET_CHANGED")
S.target={guid="G2", c="normal", dead=false}; fire("PLAYER_TARGET_CHANGED")
cleu={0,"PARTY_KILL",false,"P",nil,1,0,"G1"}; fire("COMBAT_LOG_EVENT_UNFILTERED")
check("elite felled via combat log", last()=="felled")
reset(); fire("COMBAT_LOG_EVENT_UNFILTERED"); advance(10); check("no duplicate", #sounds==0)
-- fallback via target at regen; and not duplicated after CLEU
reset(); S.target={guid="G3", c="rareelite", dead=true}; fire("PLAYER_REGEN_ENABLED")
check("fallback target check", #sounds==1); advance(10)
reset(); S.target={guid="G1", c="elite", dead=true}; fire("PLAYER_REGEN_ENABLED"); check("fallback no dup after CLEU", #sounds==0)
-- 4: errors reach error handler once (this "boom" is the only expected error)
local saved=IsResting; IsResting=function() error("boom") end
fire("PLAYER_UPDATE_RESTING"); fire("PLAYER_UPDATE_RESTING"); IsResting=saved
check("error forwarded once ("..#errs..")", #errs==1)
-- 7: English help
prints={}; SlashCmdList.SOULSOFAZEROTH("help"); check("english help", prints[1]:find("enable / disable")~=nil)
-- 8: old name-keyed zones still known
SoulsOfAzerothCharDB.zones["Duskwood"]=true; reset(); advance(30)
S.zone="Duskwood"; S.mapID=47; fire("ZONE_CHANGED_NEW_AREA"); check("legacy zone not new", #sounds==0)
check("slash registered after load", SlashCmdList.SOULSOFAZEROTH ~= nil)
prints={}; SlashCmdList.SOULSOFAZEROTH("help"); check("real handler (not fallback)", prints[1] and prints[1]:find("enable / disable")~=nil)
-- fonts: accented subtitle avoids custom font; looks applied
check("ds/er looks both render", (function() SlashCmdList.SOULSOFAZEROTH("style er"); SlashCmdList.SOULSOFAZEROTH("test great"); advance(6); SlashCmdList.SOULSOFAZEROTH("style ds"); SlashCmdList.SOULSOFAZEROTH("test great"); advance(6); return #errs==1 end)())

-- summon & hello

reset(); advance(5); fire("UNIT_SPELLCAST_SUCCEEDED","player","x",8690); check("no sound at cast", #sounds==0)
advance(1); check("summon on arrival, no loading screen", last()=="summon")
reset(); fire("UNIT_SPELLCAST_SUCCEEDED","player","x",8690); fire("PLAYER_LEAVING_WORLD"); advance(3)
check("silent during loading screen", #sounds==0)
fire("PLAYER_ENTERING_WORLD", false, false); advance(2); check("summon after loading screen", last()=="summon")
advance(5); reset(); fire("UNIT_SPELLCAST_SUCCEEDED","player","x",133); advance(2); check("other spell silent", #sounds==0)
reset(); fire("CONFIRM_SUMMON"); advance(2); check("summon popup silent", #sounds==0)
reset(); hooks.ConfirmSummon(); advance(1); check("summon accepted -> arrival sound", last()=="summon")
advance(5)
reset(); hooks.DoEmote("HELLO"); check("own /hi", last()=="hello")
reset(); fire("CHAT_MSG_TEXT_EMOTE","Bob greets everyone with a hearty hello!","Bob"); check("hello cooldown", #sounds==0)
advance(4); reset(); fire("CHAT_MSG_TEXT_EMOTE","Bob greets everyone with a hearty hello!","Bob"); check("other player hello", last()=="hello")
advance(4); reset(); fire("CHAT_MSG_TEXT_EMOTE","Bob dances.","Bob"); check("other emote silent", #sounds==0)
advance(4); reset(); fire("CHAT_MSG_TEXT_EMOTE","You greet everyone with a hearty hello!","Khorzak"); check("own emote text not doubled", #sounds==0)

-- settings
check("old saved vars get features table", SoulsOfAzerothDB.features and SoulsOfAzerothDB.features.death==true and SoulsOfAzerothDB.style=="ds")
local okShow, errShow = pcall(named.SoulsOfAzerothOptionsPanel.OnShow, named.SoulsOfAzerothOptionsPanel)
check("options page builds ("..tostring(errShow)..")", okShow)
SlashCmdList.SOULSOFAZEROTH("config"); check("/souls config opens page", opened==42)
advance(20); SoulsOfAzerothDB.features.death=false; reset(); S.dead=true; fire("PLAYER_DEAD"); advance(1)
check("disabled death is silent", #sounds==0)
S.dead=false; fire("PLAYER_ALIVE"); advance(10)
reset(); SlashCmdList.SOULSOFAZEROTH("test death"); check("test still plays disabled feature", last()=="you_died")
SoulsOfAzerothDB.features.death=true; advance(10)
SoulsOfAzerothDB.features.summon=false; reset(); fire("UNIT_SPELLCAST_SUCCEEDED","player","x",8690); advance(2); check("disabled summon silent", #sounds==0)
SoulsOfAzerothDB.features.summon=true

-- extras
advance(10)
reset(); cleu={0,"SWING_MISSED",false,"M",nil,0,0,"PLAYER",nil,0,0,"PARRY"}; fire("COMBAT_LOG_EVENT_UNFILTERED"); check("parry sound", last()=="parry")
reset(); cleu={0,"SWING_MISSED",false,"M",nil,0,0,"OTHER",nil,0,0,"PARRY"}; advance(1); fire("COMBAT_LOG_EVENT_UNFILTERED"); check("others' parry silent", #sounds==0)
reset(); cleu={0,"SWING_MISSED",false,"M",nil,0,0,"PLAYER",nil,0,0,"DODGE"}; fire("COMBAT_LOG_EVENT_UNFILTERED"); check("dodge silent", #sounds==0)
reset(); fire("UNIT_SPELLCAST_SUCCEEDED","player","x",441); check("estus by spell id", last()=="estus")
advance(2); reset(); fire("UNIT_SPELLCAST_SUCCEEDED","player","x",99999); check("estus by name", last()=="estus")
advance(2); reset(); fire("UNIT_SPELLCAST_SUCCEEDED","party1","x",441); check("party potion silent", #sounds==0)
advance(4); reset(); hooks.DoEmote("PRAISE"); check("own /praise", last()=="praise")
advance(4); reset(); HP.cur=20; fire("UNIT_HEALTH","player"); check("heartbeat starts at low hp", last()=="heartbeat")
advance(2.3); check("heartbeat repeats ("..#sounds..")", #sounds>=3)
HP.cur=30; fire("UNIT_HEALTH","player"); local n=#sounds; advance(2.3); check("hysteresis keeps beating at 30%", #sounds>n)
HP.cur=50; fire("UNIT_HEALTH","player"); n=#sounds; advance(3); check("heartbeat stops when healed", #sounds==n)
SoulsOfAzerothDB.features.lowhealth=false; HP.cur=10; reset(); fire("UNIT_HEALTH","player"); advance(2); check("lowhealth disabled silent", #sounds==0)
SoulsOfAzerothDB.features.lowhealth=true; HP.cur=100; fire("UNIT_HEALTH","player")
reset(); SlashCmdList.SOULSOFAZEROTH("test lowhealth"); advance(5); local hb=0; for _,x in ipairs(sounds) do if x=="heartbeat" then hb=hb+1 end end; check("test lowhealth ~4s ("..hb..")", hb>=3 and hb<=5)
reset(); advance(3); SlashCmdList.SOULSOFAZEROTH("test all"); advance(120); check("test all incl. extras ("..#sounds..")", #sounds>=13)

-- messages
local Msg=ns.Msg
local function mine() local n=0 for _,m in pairs(Msg.All()) do if Msg.IsMine(m) then n=n+1 end end return n end
local function count() local n=0 for _ in pairs(Msg.All()) do n=n+1 end return n end
local function inbound(text, sender) fire("CHAT_MSG_ADDON","SoulsAzMsg",text,"CHANNEL",sender) end
S.inst=false; S.zone="Elwynn Forest"; advance(30); sent={}
local ok=Msg.Write(1,1,1); advance(2)
check("write ok", ok and count()==1 and mine()==1)
check("write broadcast W", sent[1] and sent[1]:match("^W;")~=nil)
local ok2,err2=Msg.Write(2,1,1); check("write cooldown", not ok2 and err2=="errCooldown")
advance(20); S.inst=true; local ok3,err3=Msg.Write(2,1,1); check("no write in instance", not ok3 and err3=="errPosition"); S.inst=false
inbound("W;Bob:1;Bob-Realm;0;101.0;101.0;37;4;1;6;1700000000;0","Bob-Realm")
check("receive W", Msg.All()["Bob:1"]~=nil)
inbound("W;Eve:1;Bob-Realm;0;101.0;101.0;37;4;1;6;1700000000;0","Eve-Realm")
check("spoofed author rejected", Msg.All()["Eve:1"]==nil)
inbound("W;Bob:2;Bob-Realm;0;101.0;101.0;37;999;1;6;1700000000;0","Bob-Realm")
check("invalid template rejected", Msg.All()["Bob:2"]==nil)
inbound("W;Bob:3;Bob-Realm;0;5000.0;5000.0;37;1;1;1;1700000000;0","Bob-Realm")
advance(1); check("nearby glyph counts only close ones ("..tostring(ns.MsgUI.nearbyCount)..")", ns.MsgUI.nearbyCount==2)
sent={}; check("appraise", Msg.Appraise("Bob:1")); advance(2)
check("appraise broadcast", sent[1]=="A;Bob:1;Khorzak-Realm")
check("no double appraise", not Msg.Appraise("Bob:1"))
local myId; for id,m in pairs(Msg.All()) do if Msg.IsMine(m) then myId=id end end
reset(); inbound("A;"..myId..";Carl-Realm","Carl-Realm"); advance(0.2)
check("my message appraised -> banner sound", last()=="retrieved" and Msg.All()[myId].rating==1)
inbound("A;"..myId..";Carl-Realm","Carl-Realm"); check("same rater counted once", Msg.All()[myId].rating==1)
inbound("A;"..myId..";Carl-Realm","Dan-Realm"); check("rater spoof ignored", Msg.All()[myId].rating==1)
advance(10)
inbound("D;Bob:1","Eve-Realm"); check("delete by non-author ignored", Msg.All()["Bob:1"]~=nil)
inbound("D;Bob:1","Bob-Realm"); check("delete by author", Msg.All()["Bob:1"]==nil)
for i=1,11 do advance(16); Msg.Write(1,2,i) end
check("own messages capped at 10 ("..mine()..")", mine()==10)
sent={}; advance(400); local g=0 for _,t in ipairs(sent) do if t:match("^G;") then g=g+1 end end
check("gossip sends a few messages ("..g..")", g>=1 and g<=4)
SoulsOfAzerothDB.features.messages=false; ns.SettingsChanged(); check("disabling leaves channel", left>=1)
advance(1); check("glyph hidden when disabled", ns.MsgUI.nearbyCount==0)
SoulsOfAzerothDB.features.messages=true; ns.SettingsChanged(); check("re-enabling joins channel", joined>=2)
SlashCmdList.SOULSOFAZEROTH("messages"); SlashCmdList.SOULSOFAZEROTH("write")
check("no errors overall ("..#errs..")", #errs==1)
for _,e in ipairs(errs) do if not e:find("boom") then io.write("ERROR ",e,"\n") end end

-- zone discovery: explored-before-install zones and hearthstone arrivals are not new
check("explored zones seeded at login", SoulsOfAzerothCharDB.zones[1429]==true and not SoulsOfAzerothCharDB.zones[1430])
advance(30); reset(); S.inst=false; S.zone="Elwynn Forest"; S.mapID=1429; fire("ZONE_CHANGED_NEW_AREA")
check("zone explored before install is not new", #sounds==0)
advance(10); reset(); S.zone="Westfall"; S.mapID=1430; fire("ZONE_CHANGED_NEW_AREA")
check("unexplored zone is new", last()=="new_area")
advance(10); reset(); fire("UNIT_SPELLCAST_SUCCEEDED","player","x",8690); fire("PLAYER_LEAVING_WORLD")
S.zone="Stormwind City"; S.mapID=1453; fire("PLAYER_ENTERING_WORLD", false, false); advance(6)
local newArea=false; for _,x in ipairs(sounds) do if x=="new_area" then newArea=true end end
check("hearthstone destination is not new", not newArea and SoulsOfAzerothCharDB.zones[1453]==true)
check("hearthstone still plays summon on arrival", sounds[1]=="summon")

-- WoW's own hello voices are muted while the hello feature is on
check("hello voices muted", muted[540674]==true and muted[543309]==true)
SoulsOfAzerothDB.features.hello=false; ns.SettingsChanged(); check("hello voices unmuted when feature off", muted[540674]==nil)
SoulsOfAzerothDB.features.hello=true; ns.SettingsChanged(); check("hello voices muted again", muted[540674]==true)
-- same for /thank, /bye and /cheer with the "emotes" feature
check("thank/bye/cheer voices muted", muted[540662]==true and muted[540685]==true and muted[540694]==true)
SoulsOfAzerothDB.features.emotes=false; ns.SettingsChanged()
check("emote voices unmuted when feature off, hello kept", muted[540662]==nil and muted[540694]==nil and muted[540674]==true)
SoulsOfAzerothDB.features.emotes=true; ns.SettingsChanged(); check("emote voices muted again", muted[540685]==true)
SoulsOfAzerothDB.enabled=false; ns.SettingsChanged(); check("unmuted when addon disabled", muted[540674]==nil)
check("emote voices unmuted when addon disabled", muted[540662]==nil)
SoulsOfAzerothDB.enabled=true; ns.SettingsChanged()

-- other emotes: /thank, /bye, /cheer, /bow (yours and nearby players', EN and FR)
advance(10)
reset(); hooks.DoEmote("THANK"); check("own /thank", last()=="thank")
reset(); hooks.DoEmote("bye"); check("own /bye (lowercase token)", last()=="bye")
reset(); hooks.DoEmote("CHEER"); check("own /cheer", last()=="cheer")
reset(); hooks.DoEmote("BOW"); check("own /bow", last()=="bow")
advance(4)
reset(); fire("CHAT_MSG_TEXT_EMOTE","Bob thanks you.","Bob"); check("other /thank", last()=="thank")
reset(); fire("CHAT_MSG_TEXT_EMOTE","Bob waves goodbye to everyone. Farewell!","Bob"); check("other /bye", last()=="bye")
reset(); fire("CHAT_MSG_TEXT_EMOTE","Bob cheers at you.","Bob"); check("other /cheer", last()=="cheer")
reset(); fire("CHAT_MSG_TEXT_EMOTE","Bob bows before you.","Bob"); check("other /bow", last()=="bow")
advance(4); reset(); fire("CHAT_MSG_TEXT_EMOTE","Bob s'incline devant vous.","Bob"); check("other /bow (FR)", last()=="bow")
advance(4); reset(); fire("CHAT_MSG_TEXT_EMOTE","Bob vous remercie.","Bob"); check("other /thank (FR)", last()=="thank")
advance(4); SoulsOfAzerothDB.features.emotes=false
reset(); hooks.DoEmote("CHEER"); fire("CHAT_MSG_TEXT_EMOTE","Bob thanks you.","Bob"); check("emotes off -> silent", #sounds==0)
reset(); hooks.DoEmote("HELLO"); check("emotes off keeps hello", last()=="hello")
SoulsOfAzerothDB.features.emotes=true

-- ducking: game sounds lowered during big moments, Master untouched, then restored
advance(30); S.inst=true
reset(); fire("ENCOUNTER_END", 1, "Hogger", 1, 5, 1)
check("boss kill plays victory", last()=="victory")
check("boss kill ducks game sfx ("..CVARS.Sound_SFXVolume..")", tonumber(CVARS.Sound_SFXVolume)==0.2)
check("boss kill ducks music", tonumber(CVARS.Sound_MusicVolume)==0.1)
check("master volume untouched", CVARS.Sound_MasterVolume=="1")
advance(2); S.dead=true; fire("PLAYER_DEAD")
check("second duck keeps original values", SoulsOfAzerothDB.duckSaved.Sound_SFXVolume=="0.8")
advance(1.5); check("still ducked while death banner plays", tonumber(CVARS.Sound_SFXVolume)==0.2)
advance(8); check("volumes restored after", CVARS.Sound_SFXVolume=="0.8" and CVARS.Sound_MusicVolume=="0.4" and SoulsOfAzerothDB.duckSaved==nil)
S.dead=false; fire("PLAYER_ALIVE"); advance(10)
SoulsOfAzerothDB.duck=false; reset(); fire("ENCOUNTER_END", 2, "Van Cleef", 1, 5, 1)
check("duck option off -> volumes untouched", last()=="victory" and CVARS.Sound_SFXVolume=="0.8")
SoulsOfAzerothDB.duck=true; advance(10)
reset(); fire("ENCOUNTER_END", 3, "Mutanus", 1, 5, 1); check("ducked again", tonumber(CVARS.Sound_SFXVolume)==0.2)
SoulsOfAzerothDB.duck=false; ns.SettingsChanged(); check("turning the option off restores at once", CVARS.Sound_SFXVolume=="0.8")
SoulsOfAzerothDB.duck=true; advance(10)
reset(); fire("ENCOUNTER_END", 4, "Arugal", 1, 5, 1); fire("PLAYER_LOGOUT")
check("logout restores volumes", CVARS.Sound_SFXVolume=="0.8" and SoulsOfAzerothDB.duckSaved==nil)
advance(10)
SoulsOfAzerothDB.duckSaved={Sound_SFXVolume="0.9"}; CVARS.Sound_SFXVolume="0.225"
fire("PLAYER_ENTERING_WORLD", false, false); check("leftover duck restored at login", CVARS.Sound_SFXVolume=="0.9")
CVARS.Sound_SFXVolume="0.8"; S.inst=false; advance(10)

io.write(string.format("\n%d passed, %d failed\n", passed, failed))
return failed
