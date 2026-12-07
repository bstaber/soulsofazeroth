-- Souls of Azeroth - "ducking": during the big moments (boss killed, great
-- enemy felled, death), the game's own sounds (combat, ambience, voices,
-- music) are lowered for a few seconds so the Souls sound stands out.
-- Our sounds play on the Master channel, which is not lowered.
--
-- The original volumes are kept in the saved variables while lowered, so
-- they are restored at the next login even if the game closes mid-duck.

local ADDON, ns = ...

local DUCK_FACTOR = 0.25   -- game volumes are multiplied by this while ducked
local DUCK_CVARS  = {
    "Sound_SFXVolume", "Sound_AmbienceVolume", "Sound_DialogVolume", "Sound_MusicVolume",
}

local GetCVarFn = (C_CVar and C_CVar.GetCVar) or GetCVar
local SetCVarFn = (C_CVar and C_CVar.SetCVar) or SetCVar

local token = 0

local function Restore()
    local DB = ns.GetDB()
    local saved = DB and DB.duckSaved
    if not saved then return end
    for cvar, value in pairs(saved) do pcall(SetCVarFn, cvar, value) end
    DB.duckSaved = nil
end

-- Lower the game's sounds for `seconds`. A new duck while one is running
-- only extends it (the saved volumes are the original ones).
local function Duck(seconds)
    local DB = ns.GetDB()
    if not (DB and DB.sfx and DB.duck and GetCVarFn and SetCVarFn) then return end
    if not DB.duckSaved then
        local saved = {}
        for _, cvar in ipairs(DUCK_CVARS) do
            local ok, value = pcall(GetCVarFn, cvar)
            local n = ok and tonumber(value)
            if n then
                saved[cvar] = value
                pcall(SetCVarFn, cvar, string.format("%.3f", n * DUCK_FACTOR))
            end
        end
        if not next(saved) then return end
        DB.duckSaved = saved
    end
    token = token + 1
    local myToken = token
    C_Timer.After(seconds, function()
        if myToken == token then Restore() end
    end)
end

-- leftovers from a session closed mid-duck; volumes saved cleanly on logout
ns.Listen("PLAYER_ENTERING_WORLD", Restore)
ns.Listen("PLAYER_LOGOUT", Restore)
-- option turned off while ducked
ns.OnSettingsChanged(function()
    local DB = ns.GetDB()
    if DB and not (DB.duck and DB.sfx) then token = token + 1; Restore() end
end)

ns.DuckGameSounds = Duck
