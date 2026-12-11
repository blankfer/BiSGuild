--[[
  BiSGuild :: Core/Options.lua - the options window and the BiS> page (Forever 1.0, 7 Nov 2026).

  Until 1.0 every setting was a slash command (`/bisg logins on|off`, `/bisg dots on|off`). Arn, 7 Nov: "when they
  open the options, they go to add-ons ... they'll just see BiS> ... click into that add-on", and every extra a new
  install starts with OFF must have a switch a player can find. So:

    * a small options window, BiSTheme's shared kit (Libs\BiSTheme\Options.lua, canon bytes) - the login pop-up,
      the world-map dots, the newer-version note, the shared channel and sharing your spot;
    * "BiS> Guild" in the game's own options (Esc > Options > AddOns > BiS>), registered at PLAYER_LOGIN: BiSTheme's
      full-page dashboard (Settings minor 3), its sections made from this window's own rows (O.Entries) - the
      window itself stays the window, never taken into the page;
    * every switch calls the SAME function its slash command does (O.Set*), so the two can never disagree.

  NO MINIMAP BUTTON. BiS Guild never had one; the doors are `/bisg` (the terminal), `/bisg options` and the BiS> page.
]]
local ADDON, ns = ...

local O = {}
ns.Opt = O

O.NAME = "BiSGuildOptions"

local function Lib() return _G.LibBiSComm end

--------------------------------------------------------------------
-- the setters: one road for the slash command and the switch
--------------------------------------------------------------------

--- "X just logged in - invite?" and the punctuality kept at raid time (Core/Logins.lua) - one switch, as it was.
function O.SetLogins(on)
    ns.DB().logins = on and true or false
    local L = ns.Login
    if L and not on then
        L.waiting = {}                       -- whoever was waiting goes with the window
        if L.Paint then L.Paint() end
    end
    return ns.DB().logins
end

--- "N guildmates run a newer BiS Guild" in chat (Core/Copies.lua).
function O.SetNote(on)
    ns.DB().versionNote = on and true or false
    if on and ns.Copy and ns.Copy.Judge then ns.Copy.Judge() end
    return ns.DB().versionNote
end

--- The shared BiS channel, as `/biscomm on|off` does it - and remembered now, not only at logout.
function O.SetComm(on)
    local lib = Lib()
    if not lib then return nil end
    lib:SetEnabled(on and true or false)
    if on and lib.Hi then pcall(lib.Hi, lib) end
    ns.DB().comm = lib:Enabled()
    return ns.DB().comm
end

--- The BiS tab in the game's guild window (Core/GuildTab.lua) - on unless turned off.
function O.SetGuildTab(on)
    if ns.GT then return ns.GT.SetOn(on) end
    ns.DB().guildTab = on and true or false
    return ns.DB().guildTab
end

--- That window grows to the terminal's full 860 x 601 while the tab is open - off unless turned on (Arn, 3 Dec:
--- "defualt to A toggle option for C").
function O.SetTabGrow(on)
    if ns.GT then return ns.GT.SetGrow(on) end
    ns.DB().tabGrow = on and true or false
    return ns.DB().tabGrow
end

--- Loot council's SIMS tab in the terminal (Core/Sims.lua) - off unless turned on.
function O.SetSims(on)
    if ns.Sims then return ns.Sims.SetOn(on) end
    ns.DB().sims = on and true or false
    return ns.DB().sims
end

--- The Shift box on RCLootCouncil's voting frame (Core/Council.lua) - on for officers until switched.
function O.SetCouncil(on)
    if ns.Council then return ns.Council.SetOn(on) end
    ns.DB().council = on and true or false
    return ns.DB().council
end

local function CommOn() local lib = Lib() return lib and lib:Enabled() or false end

--- One consume's points, a stepper (each officer's own, saved on this PC).
local function consStep(key, label, help)
    return { key = "cons_" .. key, kind = "step", label = label, help = help, min = 0, max = 100, step = 10,
             get = function() return ns.Sims and ns.Sims.ConsW()[key] or 0 end,
             set = function(_, v) if ns.Sims then ns.Sims.SetConsW(key, v) end end,
             show = function() return tostring(ns.Sims and ns.Sims.ConsW()[key] or 0) end }
end

--------------------------------------------------------------------
-- the window
--------------------------------------------------------------------

local function toggle(key, label, help, get, set)
    return { key = key, kind = "toggle", label = label, help = help,
             get = function() return get() and true or false end, set = function(_, v) set(v) end }
end

--- The rows. A function, so `get` is asked every time the window paints.
function O.Sections()
    local secs = {
        { title = "on your screen", options = {
            toggle("logins", "login pop-up", "Raid night, with a roster pasted and you leading: a small window when "
                .. "someone on it logs in, to invite them. Off: no window, and nobody's lateness is written down.",
                function() return ns.Login and ns.Login.On() end, O.SetLogins),
            toggle("guildTab", "BiS tab in the guild window", "A BiS tab under the guild window's own (J): the "
                .. "terminal inside the game's window, at that window's size. Off: the tab goes away.",
                function() return not ns.GT or ns.GT.On() end, O.SetGuildTab),
            toggle("tabGrow", "guild window grows", "While the BiS tab is open, the guild window grows to the "
                .. "terminal's full size (out of a fight), and back when you leave the tab. Off: it keeps its size.",
                function() return ns.GT and ns.GT.GrowOn() end, O.SetTabGrow),
            toggle("sims", "SIMS tab", "Loot council's tab in the terminal: every raider ranked for an item - sim gain, "
                .. "attendance, consumes, gear gap - and, while it shows, the top raiders on item tooltips. Test numbers "
                .. "until the nightly sims arrive.",
                function() return ns.Sims and ns.Sims.On() end, O.SetSims),
            toggle("versionNote", "newer-version note", "One line in chat when a guildmate runs a newer BiS Guild. "
                .. "/biscomm ver lists every version either way.",
                function() return ns.Copy and ns.Copy.NoteOn() end, O.SetNote),
        } },
        { title = "loot council", options = {
            toggle("council", "Shift box on RCLC", "Hold Shift over a candidate in RCLootCouncil's voting frame: our "
                .. "breakdown for that raider - sim gain, attendance, consumes, enchants, gear gap. Council only. It "
                .. "explains, the council decides. On for officers until switched.",
                function() return ns.Council and ns.Council.On() end, O.SetCouncil),
            consStep("flask", "flask points", "What a flask on every night is worth in the consumes part. Yours only."),
            consStep("elixir", "elixir points", "Elixirs on every night (when there was no flask). Yours only."),
            consStep("pot", "potion points", "Potions in boss fights on every night, on top. Yours only."),
        } },
        { title = "the shared channel", options = {
            toggle("comm", "BiS channel", "The hidden addon channel every BiS addon shares - how the raid record "
                .. "reaches your guild. Off: you hear nothing and send nothing (/biscomm off).",
                CommOn, O.SetComm),
        } },
    }
    -- (the "share my spot" row went 7 Dec 2026: LibBiSComm minor 22 stopped the sharing it switched)
    table.insert(secs[3].options, { key = "terminal", kind = "button", label = "the terminal", button = "open",
        help = "The raider terminal: raiders, bosses, roster (/bisg).",
        action = function() if ns.K and ns.K.Show then ns.K.Show() end end })
    return secs
end

--- Every row, flat - what a suite reads back.
function O.Rows()
    local out = {}
    for _, sec in ipairs(O.Sections()) do
        for _, opt in ipairs(sec.options) do out[#out + 1] = opt end
    end
    return out
end

function O.Build()
    if O.frame then return O.frame end
    local T = _G.BiSTheme
    if not (T and T.Options) then
        ns.Print("Libs\\BiSTheme\\Options.lua did not load - reinstall the addon")
        return nil
    end
    local f = T.Options(O.NAME, T.OPTIONS and T.OPTIONS.W or 230, "Guild")
    O.frame = f
    if f.Recenter then f:Recenter(60) end
    for _, sec in ipairs(O.Sections()) do
        f:Section(sec.title)
        for _, opt in ipairs(sec.options) do f:Row(opt, ns.DB()) end
    end
    f:Fit()
    return f
end

function O.Toggle()
    local f = O.Build()
    if not f then return nil end
    f:Toggle()
    if f:IsShown() then f:Paint() end
    return f:IsShown()
end

--------------------------------------------------------------------
-- the BiS> page (Libs\BiSTheme\Settings.lua)
--------------------------------------------------------------------

--- What is on, in a few words - the BiS> front page shows it.
function O.Status()
    local function w(on) return on and "on" or "off" end
    return ("logins %s  -  note %s"):format(w(ns.Login and ns.Login.On()), w(ns.Copy and ns.Copy.NoteOn()))
end

--- The BiS> page's sections (BiSTheme's dashboard, Settings minor 3 - the family rule). Built from the options
--- window's OWN rows (O.Rows), never a second copy: a section's switch is its row's get/set, so it runs the same
--- O.Set* as the window and the slash command.
function O.Entries()
    local db = ns.DB()
    local by = {}
    for _, opt in ipairs(O.Rows()) do by[opt.key] = opt end
    local function switch(opt)
        return { get = function() return opt.get(db) end, set = function(on) opt.set(db, on) end }
    end
    return {
        { key = "terminal", title = "the terminal", db = db, options = {},
          desc = "The guild's raid record in one window: raiders, bosses, the roster and recruits. "
              .. "It is always on.",
          open = { label = "open the terminal", func = by.terminal.action }, usage = "/bisg" },
        { key = "guildTab", title = "guild window tab", db = db, options = { by.tabGrow }, switch = switch(by.guildTab),
          desc = "The terminal as a tab of the game's own guild window (J), under its Chat, Roster and Info tabs. The "
              .. "grow switch opens that window out to the terminal's full size while the tab is open.",
          usage = "/bisg tab on | off  -  /bisg grow on | off" },
        { key = "sims", title = "SIMS tab", db = db, options = {}, switch = switch(by.sims),
          desc = "Loot council's tab in the terminal: every raider ranked for one item by sim gain, attendance, consumes "
              .. "and gear gap. While it shows, item tooltips list the top raiders and the most raid DPS. The score "
              .. "explains, it never picks. Test numbers until the nightly sims arrive.",
          usage = "/bisg sims on | off  -  /bisg sims" },
        { key = "council", title = "RCLC Shift box", db = db, switch = switch(by.council),
          options = { by.cons_flask, by.cons_elixir, by.cons_pot },
          desc = "Hold Shift over a candidate in RCLootCouncil's voting frame: our breakdown for that raider - sim gain "
              .. "for the item, attendance, consumes, enchants, gear gap, and the best candidate. Council only; on for "
              .. "officers. The consume points are yours alone: a flask counts most, elixirs less, potions in fights on top.",
          usage = "/bisg council on | off  -  /bisg council flask|elixir|pot 0-100" },
        { key = "logins", title = "login pop-up", db = db, options = {}, switch = switch(by.logins),
          desc = "On raid night, with a roster pasted and you leading: a small window when someone on it logs in, so "
              .. "you can invite them. Off: no window, and nobody's lateness is written down.",
          usage = "/bisg logins on | off" },
        { key = "comm", title = "the BiS channel", db = db, options = {}, switch = switch(by.comm),
          desc = "The hidden addon channel every BiS addon shares - how the raid record reaches your guild. Off: you "
              .. "hear nothing and send nothing.",
          usage = "/biscomm on | off" },
        { key = "note", title = "version note", db = db, options = {}, switch = switch(by.versionNote),
          desc = "One line in chat when a guildmate runs a newer BiS Guild, so you know to update.",
          usage = "/bisg note on | off  -  /biscomm ver lists every version either way" },
    }
end

--- What the page draws with: the sections, and the options window repainted when the page changes something.
function O.Model()
    return {
        entries = O.Entries,
        list = "SECTIONS",
        onChange = function() if O.frame and O.frame:IsShown() then O.frame:Paint() end end,
    }
end

function O.Register()
    local T = _G.BiSTheme
    if not (T and T.SettingsPage) then return nil end
    O.page = T.SettingsPage(ADDON, {
        title = "Guild",
        about = "The guild's raid record, read from the combat log: who came, consumables, deaths, bosses. "
            .. "The terminal (/bisg) is the main window; the switches below are the extras.",
        status = O.Status,
        build = function(body) O.dash = T.Dashboard(body, O.Model()) end,
        refresh = function() if O.dash then O.dash:Paint() end end,
        open = { label = "the terminal", func = function() if ns.K and ns.K.Show then ns.K.Show() end end },
        api = { name = "BiSGuildAPI", about = "the guild's raid record, read-only - nights, raiders, bosses - and "
            .. "opening the terminal" },
    })
    return O.page
end

--- `/bisg options`: the options window on its own, as it always opened (Arn, 7 Nov live: "i liked these old option
--- windows that opened without opening the game option window"). The BiS> page is Esc > Options > AddOns.
function O.Open()
    local f = O.Build()
    if f then f:Toggle(true) f:Paint() end
    return f and "window" or nil
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function() O.Register() end)
