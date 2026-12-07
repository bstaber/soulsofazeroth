-- Souls of Azeroth - /souls slash command (see /souls help)

local _, ns = ...
local T, Print = ns.T, ns.Print

local function OnOff(arg, key, onMsg, offMsg)
    local DB = ns.GetDB()
    if arg == "on" then DB[key] = true elseif arg == "off" then DB[key] = false else DB[key] = not DB[key] end
    Print(T(DB[key] and onMsg or offMsg))
end

SLASH_SOULSOFAZEROTH1 = "/souls"
SlashCmdList["SOULSOFAZEROTH"] = function(msg)
    local DB = ns.GetDB()
    local cmd, arg = (msg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")

    if cmd == "" then
        ns.SetEnabled(not DB.enabled)

    elseif cmd == "config" or cmd == "options" then
        if ns.OpenOptions then ns.OpenOptions() end

    elseif cmd == "write" or cmd == "ecrire" then
        if ns.OpenWriter then ns.OpenWriter() end

    elseif cmd == "messages" then
        if ns.Msg then ns.Msg.Stats() end

    elseif cmd == "test" then
        local list
        if arg == "" or arg == "all" then
            list = ns.TestNames()
        elseif ns.HasTest(arg) then
            list = { arg }
        else
            Print(string.format(T("unknownTest"), table.concat(ns.TestNames(), ", ")))
            return
        end
        ns.RunTests(list)

    elseif cmd == "style" and (arg == "ds" or arg == "er" or arg == "mix") then
        DB.style = arg
        Print(string.format(T("styleSet"), arg))

    elseif cmd == "lang" and (arg == "fr" or arg == "en" or arg == "auto") then
        DB.lang = arg
        Print(string.format(T("langSet"), arg))

    elseif cmd == "music" then
        OnOff(arg, "music", "musicOn", "musicOff")
        ns.SetMusicEnabled(DB.music)

    elseif cmd == "sfx" then
        OnOff(arg, "sfx", "sfxOn", "sfxOff")
        ns.SettingsChanged()

    elseif cmd == "debug" then
        DB.debug = not DB.debug
        Print(string.format(T("debugSet"), tostring(DB.debug)))

    else
        Print(T("helpToggle"))
        Print(string.format(T("helpTest"), table.concat(ns.TestNames(), "|")))
        Print(T("helpStyle"))
        Print(T("helpMisc"))
        Print(T("helpConfig"))
        Print(T("helpMessages"))
    end
end
