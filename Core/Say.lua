--[[
  BiSGuild :: Core/Say.lua - reading the record back.

  A number nobody can check is a number nobody should act on, so every line here can be opened up:
  the percentage, then the nights behind it, then the kills behind those. The first argument a
  council has will be somebody saying "that is not right" - and they will be right often enough
  that the addon has to be able to show its working.
]]
local ADDON, ns = ...





function ns.Say(cmd, rest)
    -- THE WINDOW IS THE FRONT DOOR (5 Oct 2026). Arn: "give me a bis themed window for bis guild so
    -- i can copy and paste and not have to write out commands". A bare `/bisg` opens it; everything
    -- that was a command still is one, for anybody who prefers them.
    --
    -- THE TERMINAL IS THE FRONT DOOR NOW (16 Oct 2026, the raider terminal). The script window is
    -- still one key away (F3 LOG) and still `/bisg window`.
    if cmd == "" and ns.K and ns.K.Toggle then
        ns.K.Toggle()
        return
    end
    -- `/bisg logins on|off`: "X just logged in - invite?" (Core/Logins.lua)
    -- `/bisg note on|off`: "a guildmate runs a newer version" in chat (Core/Copies.lua)
    -- each one through the SAME setter as its switch in the options window (Core/Options.lua)
    if cmd == "logins" and ns.Login then
        local r = rest:lower()
        if r == "on" or r == "off" then ns.Opt.SetLogins(r == "on") end
        ns.Print("login pop-up for the pasted roster: %s%s. %s", ns.Login.On() and ns.T.text("good", "on")
            or ns.T.text("warn", "off"), ns.Login.Armed() and " (armed now)" or "",
            ns.T.text("muted", "/bisg logins on | off"))
        return
    end
    if cmd == "note" and ns.Copy then
        local r = rest:lower()
        if r == "on" or r == "off" then ns.Opt.SetNote(r == "on") end
        ns.Print("newer-version note in chat: %s. %s", ns.Copy.NoteOn() and ns.T.text("good", "on")
            or ns.T.text("warn", "off"), ns.T.text("muted", "/bisg note on | off  -  /biscomm ver lists them all"))
        return
    end
    -- `/bisg tab on|off`: the BiS tab in the game's guild window (Core/GuildTab.lua)
    -- `/bisg grow on|off`: that window grows to the terminal's full size while the tab is open
    if (cmd == "tab" or cmd == "grow") and ns.GT then
        local r = rest:lower()
        if cmd == "tab" then
            if r == "on" or r == "off" then ns.Opt.SetGuildTab(r == "on") end
            ns.Print("BiS tab in the guild window (J): %s. %s", ns.GT.On() and ns.T.text("good", "on")
                or ns.T.text("warn", "off"), ns.T.text("muted", "/bisg tab on | off"))
        else
            if r == "on" or r == "off" then ns.Opt.SetTabGrow(r == "on") end
            ns.Print("the guild window grows to the terminal's size on the BiS tab: %s. %s", ns.GT.GrowOn()
                and ns.T.text("good", "on") or ns.T.text("warn", "off"), ns.T.text("muted", "/bisg grow on | off"))
        end
        return
    end
    -- `/bisg raids`: what the guild bot's raid pages gave this book (Core/Raids.lua)
    if cmd == "raids" and ns.Raids then
        ns.Print("%s", ns.Raids.Status())
        return
    end
    -- `/bisg night [2026-12-15]`: the RAIDS tab, at that night (Core/RaidsTab.lua)
    if cmd == "night" and ns.K and ns.K.Show then
        ns.K.Show(rest:match("%d%d%d%d%-%d%d%-%d%d") and ("night " .. rest:match("%d%d%d%d%-%d%d%-%d%d")) or "raids")
        return
    end
    -- `/bisg sims [on|off]`: loot council's SIMS tab in the terminal (Core/Sims.lua) - off unless switched on;
    -- bare `/bisg sims` with it on opens the page
    if cmd == "sims" and ns.Sims then
        local r = rest:lower()
        if r == "on" or r == "off" then ns.Opt.SetSims(r == "on") end
        if r == "" and ns.Sims.On() then ns.K.Show("sims") return end
        ns.Print("SIMS tab in the terminal: %s. %s", ns.Sims.On() and ns.T.text("good", "on")
            or ns.T.text("warn", "off"), ns.T.text("muted", "/bisg sims on | off  -  /bisg sims opens it"))
        return
    end
    -- `/bisg council [on|off|flask|elixir|pot <0-100>]`: the Shift box on RCLootCouncil's voting frame (Core/Council.lua)
    -- and this officer's own consume points
    -- `/bisg link <Discord nickname> = <character>`: a ROSTER sign-up that names nobody, linked by hand and kept
    -- (Core/Invite.lua, I.Links). `/bisg link` lists them; `/bisg link <nickname> =` forgets one.
    if cmd == "link" and ns.Inv then
        local I = ns.Inv
        local nick, to = rest:match("^(.-)%s*=%s*(.-)%s*$")
        if not nick then
            local n = 0
            for k, v in pairs(I.Links()) do n = n + 1 ns.Print("  %s = %s", k, ns.T.text("accent", v)) end
            ns.Print(n == 0 and "No links yet. %s" or "%s", ns.T.text("muted", "/bisg link <discord name> = <character>"))
            return
        end
        if nick == "" then return ns.Print("Which nickname? %s", ns.T.text("muted", "/bisg link <discord name> = <character>")) end
        if to == "" then
            I.Links()[I.squash(nick)] = nil
            ns.Print("%s is not linked any more.", nick)
        else
            local m = ns.K.Member(to)
            if not m then return ns.Print("%s is not in the guild - nothing linked.", ns.T.text("warn", to)) end
            I.Links()[I.squash(nick)] = m.name
            ns.Print("%s on the ROSTER is %s from now on.", nick, ns.T.text("accent", m.name))
        end
        if ns.K.frame and ns.K.page == "roster" and ns.K.Paint then ns.K.Paint() end
        return
    end
    if cmd == "council" and ns.Council then
        local r = rest:lower()
        -- `/bisg council why`: each thing the box waits for, yes or no (Arn, 13 Dec: "when i hold shift there is not
        -- giving me a list") - run it with the voting frame open
        if r == "why" then
            for _, l in ipairs(ns.Council.Why()) do
                ns.Print("  %s %s", l[2] and ns.T.text("good", "yes") or ns.T.text("warn", "NO "), l[1])
            end
            return
        end
        local key, v = r:match("^(%a+)%s+(%d+)$")
        if r == "on" or r == "off" then ns.Opt.SetCouncil(r == "on") end
        if key == "pots" then key = "pot" end
        if key and ns.Sims.CONS_W[key] then ns.Sims.SetConsW(key, tonumber(v)) end
        local w = ns.Sims.ConsW()
        ns.Print("Shift box on RCLootCouncil: %s. Consumes: flask %d, elixir %d, pots %d. %s",
            ns.Council.On() and ns.T.text("good", "on") or ns.T.text("warn", "off"), w.flask, w.elixir, w.pot,
            ns.T.text("muted", "/bisg council on | off  -  /bisg council flask|elixir|pot 0-100"))
        return
    end
    -- `/bisg options`: the BiS> page in the game's options (or the window on its own)
    if cmd == "options" or cmd == "config" or cmd == "settings" then
        if ns.Opt then ns.Opt.Open() end
        return
    end
    -- `/bisg paste`: the notebook's text in, no PowerShell (Core/Window.lua U.ShowPaste, 17 Oct)
    if cmd == "paste" or cmd == "import" then
        if ns.U and ns.U.ShowPaste then ns.U.ShowPaste() end
        return
    end
    if cmd == "terminal" or cmd == "t" then
        if ns.K then ns.K.Show(rest ~= "" and rest or nil) end
        return
    end
    if cmd == "window" or cmd == "show" then
        if ns.U and ns.U.Show then ns.U.Show() end
        return
    end
    -- `/bisg logs <path>` - told once, remembered. `/bisg script` prints the command.
    if cmd == "logs" then
        local P, T = ns.P, ns.T
        if rest == "" then
            local have = P.Logs()
            ns.Print("logs folder: %s", have and T.text("good", have) or T.text("warn", "not set"))
            ns.Print("  %s", T.text("muted", "/bisg logs <paste the path to your Logs folder>."
                .. " In WoW's own folder, beside WTF and Interface. Ends in \\Logs."))
            return
        end
        local ok, why = P.SetLogs(rest)
        if not ok then
            ns.Print("%s", why == "not a logs folder"
                and "that does not end in \\Logs - I want the Logs folder itself."
                or "paste the path after the command.")
            return
        end
        ns.Print("logs folder remembered: %s", T.text("good", ok))
        ns.Print("  %s", T.text("muted", "Now |cffb980ff/bisg script|r for the line to run."))
        return
    end

    if cmd == "script" then
        local P, T = ns.P, ns.T
        local line = P.Command()
        if not line then
            -- TWO DIFFERENT PROBLEMS, TWO DIFFERENT SENTENCES (5 Oct 2026). Arn set a folder, was
            -- told it was remembered, and then got "tell me where your logs are first" - which is
            -- the addon calling him a liar about something it had just confirmed. If a folder IS
            -- known and the command still cannot be built, say THAT.
            if P.Logs() then
                ns.Print("I have %s but cannot work out where WoW is from it.", T.text("accent", P.Logs()))
                ns.Print("  %s", T.text("muted", "It should be the Logs folder inside a client"
                    .. " folder - the one with Interface and WTF beside it."))
            else
                ns.Print("tell me where your logs are first: %s", T.text("accent", "/bisg logs <path>"))
            end
            return
        end
        -- OURS ALONE since 18 Oct (Core/Report.lua): one line of caution, no fingerprint
        ns.Print("%s", T.text("warn", "This runs a PowerShell script - only from a copy you got from CurseForge"
            .. " or GitHub yourself. Raiders: use the notebook instead (/bisg paste)."))
        ns.Print("after a raid, this - and /reload:")
        ns.Print("%s", line)
        ns.Print("  %s", T.text("muted", "It reads only the NEWEST log, not all of them, and writes"
            .. " the numbers straight into the addon. Nothing is pasted back in here."))
        return
    end

    if cmd == "report" or cmd == "log" then
        local P, T = ns.P, ns.T
        local r = P.Report()
        if not r then
            ns.Print("no log report loaded.")
            ns.Print("  %s", T.text("muted", "To read a raid: |cffb980ff/bisg paste|r - the notebook's link"
                .. " is in there. |cffb980ff/bisg help|r for the rest."))
            return
        end
        ns.Print("from the combat log: %s (%d kill(s))", r.zones or "?", r.kills or 0)
        for _, row in ipairs(P.Rows()) do
            local a, c = row.attend or 0, row.consumes or 0
            ns.Print("  %-14s %s  %s", row.name,
                T.text(a >= 75 and "good" or a >= 50 and "gold" or "warn", a .. "%"),
                T.text(c >= 90 and "good" or c >= 60 and "gold" or "warn", "consumes " .. c .. "%"))
        end
        return
    end
    if cmd == "help" then
        ns.Print("version %s", ns.VERSION)
        ns.Print("  %s  the raider terminal: type a raider or a boss", ns.T.text("accent", "/bisg"))
        ns.Print("  %s  straight to one raider or boss", ns.T.text("accent", "/bisg <name>"))
        -- the PowerShell road (window, logs, script, report) still works and is not listed: it is
        -- the officers' own since 18 Oct (Core/Report.lua)
        ns.Print("  %s  read a raid: the notebook's link, and its text in", ns.T.text("accent", "/bisg paste"))
        ns.Print("  %s  the RAIDS tab, at one night (no date = the newest)", ns.T.text("accent", "/bisg night 2026-12-15"))
        ns.Print("  %s  every switch, in one window (also Esc > Options > AddOns > BiS>)", ns.T.text("accent", "/bisg options"))
        ns.Print("  %s  the BiS tab in the guild window (J)", ns.T.text("accent", "/bisg tab on | off"))
        ns.Print("  %s  the guild window grows to full size on the BiS tab", ns.T.text("accent", "/bisg grow on | off"))
        ns.Print("  %s  loot council's SIMS tab in the terminal (test numbers for now)", ns.T.text("accent", "/bisg sims on | off"))
        ns.Print("  %s  hold Shift on an RCLootCouncil candidate: our breakdown", ns.T.text("accent", "/bisg council on | off"))
        ns.Print("  %s  'X just logged in - invite?' for the pasted roster", ns.T.text("accent", "/bisg logins on | off"))
        ns.Print("  %s  a line in chat when a guildmate runs a newer version", ns.T.text("accent", "/bisg note on | off"))
        return
    end
    -- ANYTHING ELSE IS THE REPORT. There used to be an `all()` here reading the addon's own
    -- attendance; the addon does not keep any now, so the report IS the answer to "how is everyone
    -- doing" and there is nothing else it could have meant.
    --
    -- Unless it is a name on the record (16 Oct): `/bisg kumlust` opens his card in the terminal.
    if ns.K and ns.S then
        local name = (rest ~= "" and (cmd .. " " .. rest)) or cmd
        local kind = ns.K.Parse(name, ns.K.People(ns.S.Cards()), ns.S.Bosses())
        if kind == "raider" or kind == "boss" then
            ns.K.Show(name)
            return
        end
    end
    return ns.Say("report")
end
