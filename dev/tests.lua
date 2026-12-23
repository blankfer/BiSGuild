-- BiSGuild headless suite (made by _bisdev/new-addon.sh). Run from the addon root:
--   lua5.1 dev/tests.lua        or, from the AddOns folder: _bisdev/check.sh BiSGuild
local HERE = (arg and arg[0] or ""):match("^(.*)[/\\]") or "."
local H = dofile(HERE .. "/kit.lua")   -- Nebbinator's strict harness (dev/harness.lua), verbatim
-- A LINE, as the client draws one (8 Nov 2026, the radar tracks; the kit stays verbatim, so it is added here): a texture
-- with two ends and a thickness, strict about its arguments as BiS Tools' mock is. Every frame the kit makes gets it.
do
    local kitCreate = _G.CreateFrame
    _G.CreateFrame = function(...)
        local fr = kitCreate(...)
        if fr and not rawget(fr, "CreateLine") then   -- the kit answers ANY unknown method with a quiet nil
            function fr:CreateLine(_, layer)
                local l = self:CreateTexture(nil, layer)
                l._isLine = true
                function l:SetThickness(w) if type(w) ~= "number" then error("SetThickness wants a number", 2) end self._thick = w end
                function l:SetStartPoint(p, rel, x, y)
                    if type(p) ~= "string" or type(x) ~= "number" or type(y) ~= "number" then error("SetStartPoint(point, rel, x, y)", 2) end
                    self._from = { x, y }
                end
                function l:SetEndPoint(p, rel, x, y)
                    if type(p) ~= "string" or type(x) ~= "number" or type(y) ~= "number" then error("SetEndPoint(point, rel, x, y)", 2) end
                    self._to = { x, y }
                end
                return l
            end
        end
        return fr
    end
end
-- THE GUILD WINDOW'S WAYS (3 Dec 2026, Core/GuildTab.lua: the terminal as a tab of the game's own guild window). The
-- kit stays verbatim; these are taught here, as the client does them, before the tab's tests were written:
--   * HookScript ADDS a hook and the script still runs, then every hook in order (the kit kept one, and never ran it);
--   * Show / Hide run OnShow / OnHide when the frame really changes (the kit only flipped a flag);
--   * GetPoint(i) answers the i-th anchor it was given (the kit answered "CENTER" for any frame - a tab placed by
--     copying its neighbour's step had nothing to copy);
--   * a CheckButton keeps its tick, and a click flips it before OnClick runs;
--   * a frame lists its children (GetChildren) and its textures and labels (GetRegions), and says what it is
--     (GetObjectType) - the kit answered nothing to all three, so "walk the window's own tabs" walked nothing.
do
    local kitCreate = _G.CreateFrame
    _G.CreateFrame = function(ftype, name, parent, ...)
        local fr = kitCreate(ftype, name, parent, ...)
        fr._kids = {}
        if type(parent) == "table" then
            parent._kids = rawget(parent, "_kids") or {}
            table.insert(parent._kids, fr)
        end
        function fr:GetChildren() return unpack(self._kids or {}) end
        function fr:GetRegions() return unpack(self._regions or {}) end
        function fr:GetObjectType() return ftype end
        -- the wheel: a frame takes it only when told to, and the client hands it to the top frame that does
        function fr:EnableMouseWheel(v) self._wheel = v and true or false end
        function fr:IsMouseWheelEnabled() return self._wheel or false end
        local kitTex = fr.CreateTexture
        function fr:CreateTexture(...)
            local t = kitTex(self, ...)
            function t:GetObjectType() return "Texture" end
            function t:SetTexCoord(...) self._coord = { ... } end
            return t
        end
        -- THE LAYER (strata), as the client does it (probe "white mark #3", 3 Dec): a frame with none of its own is on
        -- its parent's, and setting a frame's layer moves its children with it. Blizzard's chat scrollbar sits on HIGH
        -- inside the MEDIUM guild window - the kit kept a flag per frame and answered MEDIUM for every child.
        function fr:GetFrameStrata()
            if self._strata then return self._strata end
            local p = rawget(self, "_parent") or (self.GetParent and self:GetParent())
            if type(p) == "table" and p.GetFrameStrata then return p:GetFrameStrata() end
            return "MEDIUM"
        end
        local function layer(f, s)
            f._strata = s
            for _, k in ipairs(rawget(f, "_kids") or {}) do layer(k, s) end
        end
        function fr:SetFrameStrata(s) layer(self, s) end
        -- THE LEVEL, the same way: a new child starts one above its parent, and moving a frame's level moves its
        -- children by as much (the probe: our panel at 1513, the terminal inside it 1514, built before the raise)
        if type(parent) == "table" and parent.GetFrameLevel then fr._level = parent:GetFrameLevel() + 1 end
        local function shift(f, d)
            for _, k in ipairs(rawget(f, "_kids") or {}) do k._level = (k._level or 1) + d shift(k, d) end
        end
        function fr:SetFrameLevel(n)
            local d = n - (self._level or 1)
            self._level = n
            shift(self, d)
        end
        function fr:SetParent(p)
            local old = self._parent
            if type(old) == "table" and rawget(old, "_kids") then
                for i, k in ipairs(old._kids) do if k == self then table.remove(old._kids, i) break end end
            end
            self._parent = p
            if type(p) == "table" then p._kids = rawget(p, "_kids") or {} table.insert(p._kids, self) end
        end
        function fr:HookScript(k, fn)
            self._hooks = self._hooks or {}
            self._hooks[k] = self._hooks[k] or {}
            table.insert(self._hooks[k], fn)
        end
        function fr:Fire(script, ...)
            local fn, r = self._scripts[script], nil
            if fn then r = fn(self, ...) end
            for _, h in ipairs(self._hooks and self._hooks[script] or {}) do h(self, ...) end
            return r
        end
        function fr:Show()
            local was = self._shown
            self._shown = true
            if not was then self:Fire("OnShow") end
        end
        function fr:Hide()
            local was = self._shown
            self._shown = false
            if was then self:Fire("OnHide") end
        end
        function fr:GetPoint(i)
            local p = (self._points or {})[i or 1]
            if not p then return "CENTER", nil, "CENTER", 0, 0 end
            return p.point, p.rel, p.relPoint, p.x, p.y
        end
        if ftype == "CheckButton" then
            function fr:SetChecked(v) self._checked = v and true or false end
            function fr:GetChecked() return self._checked or false end
            function fr:Click(button)
                self._checked = not self._checked
                return self:Fire("OnClick", button or "LeftButton")
            end
        end
        return fr
    end
end
-- NO REALM ON FOREVER (1.60.1 Live Update 2, 21 Nov 2026: "APIs that return realm names or IDs now instead
-- return an empty string or zero in-place of those values ... GetRealmName, GetRealmID, and C_BattleNet APIs").
-- The kit stays verbatim, so the client's new shape is taught here: every realm answer is "" or 0.
_G.GetRealmName = function() return "" end
_G.GetNormalizedRealmName = function() return "" end
_G.GetRealmID = function() return 0 end
do
    local kitInfo = _G.GetPlayerInfoByGUID
    _G.GetPlayerInfoByGUID = function(...)
        local a, b, c, d, e, f = kitInfo(...)
        return a, b, c, d, e, f, ""
    end
end
local ROOT = os.getenv("BISGUILD") or (HERE .. "/..")
local FILES = H.TOC(ROOT, "BiSGuild.toc")

-- every global this addon may create; anything else is a leak and a red test
local ALLOWED = {
    BiSGuildDB = true, SLASH_BISGUILD1 = true,
    HARNESS = true, print = true, BiSTheme = true, LibBiSComm = true, SLASH_BISCOMM1 = true,
    -- the third-party map libs (Libs/THIRD-PARTY.txt): LibStub's one global, the pins' show flags
    LibStub = true, HBD_PINS_WORLDMAP_SHOW_PARENT = true, HBD_PINS_WORLDMAP_SHOW_CONTINENT = true,
    HBD_PINS_WORLDMAP_SHOW_WORLD = true,
    BiSGuildAPI = true,    -- API.lua, for other addons (16 Oct; _bisdev playbook 5a)
    -- the loot ledger, folded in from BiS Loot (Core/Loot.lua): its API, its library, its slash words
    BiSLootAPI = true, LibBiSLedger = true, SLASH_BISLOOT1 = true, SLASH_BISLOOT2 = true, SLASH_BISLOOT3 = true,
    BiSGuildCouncilTip = true,   -- Core/Council.lua's own tooltip: a named frame is a global in the client
}
local function Load()
    local before = {}
    for k in pairs(_G) do before[k] = true end
    local NS = {}
    for _, rel in ipairs(FILES) do
        local chunk, err = loadfile(ROOT .. "/" .. rel)
        if not chunk then error("load " .. rel .. ": " .. tostring(err), 0) end
        chunk("BiSGuild", NS)
    end
    H.leaked = {}
    for k in pairs(_G) do
        if not before[k] and not ALLOWED[k] then H.leaked[#H.leaked + 1] = tostring(k) end
    end
    table.sort(H.leaked)
    return NS
end
local TOC_VERSION
do
    local fh = assert(io.open(ROOT .. "/BiSGuild.toc", "r"))
    for line in fh:lines() do TOC_VERSION = TOC_VERSION or line:match("^## Version:%s*(%S+)") end
    fh:close()
end
_G.GetAddOnMetadata = function(_, key) return key == "Version" and TOC_VERSION or nil end
local function fire(event, ...)
    for _, fr in ipairs(H.frames) do
        if fr._events[event] and fr._scripts.OnEvent then fr._scripts.OnEvent(fr, event, ...) end
    end
end
local function bytes(p) local fh = io.open(p, "rb") if not fh then return nil end local s = fh:read("*a") fh:close() return s end
local function strip(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local said = {}
_G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) said[#said + 1] = strip(m) end }

--------------------------------------------------------------------
H.section("load")
local NS = Load()
H.eq(#H.leaked, 0, "no accidental globals", table.concat(H.leaked, ", "))
H.eq(NS.VERSION, TOC_VERSION, "version is the TOC's")
fire("ADDON_LOADED", "BiSGuild")
H.ok(type(_G.BiSGuildDB) == "table" and _G.BiSGuildDB.comm == true, "SavedVariables shaped with defaults on first load")

H.section("embedded libs are canon (drift fences)")
H.eq(_G.LibBiSComm.MINOR, 22, "LibBiSComm minor 22")
local function listed(rel) for _, f in ipairs(FILES) do if f == rel then return true end end return false end
H.ok(listed("Libs/BiSTheme/Console.lua"), "TOC lists the Console embed")
-- LibStub is BiS Tools' copy byte for byte, so the family carries one version (the map libs left with the
-- world-map dots, 7 Dec 2026)
H.ok(not listed("Libs/HereBeDragons/HereBeDragons-Pins-2.0.lua") and not listed("Libs/CallbackHandler-1.0/CallbackHandler-1.0.lua"),
     "no map libraries: the world-map dots are retired")
for _, rel in ipairs({ "Libs/LibStub/LibStub.lua" }) do
    H.ok(listed(rel), "TOC lists " .. rel)
    local theirs = bytes((os.getenv("BISTOOLS") or (ROOT .. "/../BiSTools")) .. "/" .. rel)
    if theirs then H.ok(bytes(ROOT .. "/" .. rel) == theirs, rel .. " byte-identical to BiS Tools'")
    else H.say("  (note) no BiSTools beside the checkout - " .. rel .. " fence skipped") end
end
H.ok(listed("Libs/LibBiSComm-1.0/LibBiSComm-1.0.lua"), "TOC lists the comm embed")
do
    local canon = bytes((os.getenv("BISTHEME") or (ROOT .. "/../BiSTheme")) .. "/Console.lua")
    if canon then H.ok(bytes(ROOT .. "/Libs/BiSTheme/Console.lua") == canon, "Console.lua byte-identical to canon")
    else H.say("  (note) no canon BiSTheme beside the checkout - bytes fence skipped") end
    -- the options window's kit (Forever 1.0) and the one BiS> home: canon bytes too, Options right after Console
    local at = {}
    for i, f in ipairs(FILES) do at[f] = i end
    H.ok(at["Libs/BiSTheme/Options.lua"] and at["Libs/BiSTheme/Options.lua"] == at["Libs/BiSTheme/Console.lua"] + 1,
         "TOC lists the Options embed, right after Console")
    H.ok(listed("Libs/BiSTheme/Settings.lua"), "TOC lists the Settings embed")
    for _, name in ipairs({ "Options.lua", "Settings.lua", "Motion.lua" }) do
        local c = bytes((os.getenv("BISTHEME") or (ROOT .. "/../BiSTheme")) .. "/" .. name)
        if c then H.ok(bytes(ROOT .. "/Libs/BiSTheme/" .. name) == c, name .. " byte-identical to canon")
        else H.say("  (note) no canon BiSTheme beside the checkout - " .. name .. " fence skipped") end
    end
    local lib = bytes((os.getenv("BISDEV") or (ROOT .. "/../_bisdev")) .. "/LibBiSComm-1.0/LibBiSComm-1.0.lua")
    if lib then H.ok(bytes(ROOT .. "/Libs/LibBiSComm-1.0/LibBiSComm-1.0.lua") == lib, "LibBiSComm byte-identical to _bisdev")
    else H.say("  (note) no _bisdev beside the checkout - lib bytes fence skipped") end
end

H.section("the shared BiS channel")
local lib = _G.LibBiSComm
H.ok(lib._booted and lib:Enabled(), "comm booted and on")
H.eq(lib.addons.BiSGuild, TOC_VERSION, "registered with the TOC version")

H.section("/bisg")
H.ok(type(_G.SlashCmdList.BISGUILD) == "function", "slash registered")
H.eq(_G.SLASH_BISGUILD1, "/bisg", "as /bisg")
_G.SlashCmdList.BISGUILD("help")
H.ok(said[1] and said[1]:find(TOC_VERSION, 1, true) ~= nil, "help says the version", said[1])

H.section("the off switch survives a logout")
lib:SetEnabled(false)
fire("PLAYER_LOGOUT")
H.eq(_G.BiSGuildDB.comm, false, "off is saved")
lib:SetEnabled(true)
fire("PLAYER_LOGOUT")
H.eq(_G.BiSGuildDB.comm, true, "on is saved")

--=============================================================================
-- FOREVER 1.0: A NEW INSTALL STARTS QUIET, AN EXISTING ONE KEEPS WHAT IT HAD (Arn, 7 Nov: "every new user ...
-- every module turned off ... BUT all the main functionalities start on" and "everybody that already has the
-- addons installed, I don't wanna change default settings that they have on"). The terminal and the record are
-- the core and have no switch. The extras were read as `x ~= false` - nil meant ON - so an existing save must be
-- FROZEN at what it showed before the stamp is written, or flipping the default would silently switch it off.
--=============================================================================
H.section("Forever 1.0: quiet for a new install, frozen for an existing one")
do
    local keep = _G.BiSGuildDB
    local L, C = NS.Login, NS.Copy
    -- (a) the suite's own first load above was a fresh install: no saved table before ADDON_LOADED
    H.ok(keep.forever10 == true, "the first load stamped the save")
    H.ok(keep.logins == false and keep.versionNote == false,
         "a NEW install: login pop-up and the newer-version note start OFF")
    H.ok(not L.On(), "and the module reads it as off")
    H.ok(keep.comm == true, "the shared channel stays on (it is how the record is shared - core)")

    -- a table made by our own db() BEFORE the client handed the saved variables in is still a new install
    -- (the client keeps the global we made when there is no saved file)
    _G.BiSGuildDB = nil
    NS.DB()
    NS.Settle()
    H.ok(_G.BiSGuildDB.forever10 and _G.BiSGuildDB.logins == false, "our own early table is not mistaken for a save")

    -- (b) an EXISTING save from 0.5.x: the extras never written (nil = on), a few things set
    _G.BiSGuildDB = { comm = true, logs = "C:\\WoW\\Logs", guilds = { ["R|G"] = { roster = "x" } } }
    NS.Settle()
    local d = _G.BiSGuildDB
    H.ok(d.forever10 == true, "an existing save is stamped")
    H.ok(d.logins == true and d.versionNote == true,
         "and FROZEN: every nil-read extra written as the on it was showing", tostring(d.logins) .. tostring(d.versionNote))
    H.ok(L.On(), "so the login pop-up is still on for them")
    H.eq(d.logs, "C:\\WoW\\Logs", "nothing else touched")

    -- an existing save that had switched one OFF keeps it off
    _G.BiSGuildDB = { comm = false, logins = false }
    NS.Settle()
    H.ok(_G.BiSGuildDB.logins == false and _G.BiSGuildDB.versionNote == true and _G.BiSGuildDB.comm == false,
         "an existing 'off' stays off; the others freeze on")

    -- (c) the second load changes nothing, in either direction
    _G.BiSGuildDB.versionNote = false        -- the player switches the note off after the 1.0 load
    _G.BiSGuildDB.logins = nil               -- and something leaves a key unwritten
    NS.Settle()
    H.ok(_G.BiSGuildDB.versionNote == false and _G.BiSGuildDB.logins == nil, "a second load never runs the freeze again")
    local fresh = { forever10 = true, logins = false, versionNote = false }
    _G.BiSGuildDB = fresh
    _G.BiSGuildDB.versionNote = true         -- a new player switched the note on
    NS.Settle()
    H.ok(_G.BiSGuildDB.versionNote == true and _G.BiSGuildDB.logins == false, "nor the quiet start")
    _G.BiSGuildDB = keep
end

--=============================================================================
--=============================================================================
-- The collector is gone (5 Oct 2026). Arn: "we can get rid of the attendence and consume check
-- lets do logs for that". The addon counted boss kills and who was standing there, which was a
-- SECOND source of truth against the combat log - and when two disagree, the one people believe is
-- the one on the website. Everything below tests the log report and the window instead.
--=============================================================================
local clock = 1000000
_G.GetServerTime = function() return clock end
_G.date = _G.date or os.date
local P = NS.P

H.section("nothing is collected in game any more")
do
    -- The addon used to count boss kills and who was there. It does not now, and the point of
    -- deleting it is that nothing is left half-wired: a watcher still registered for BOSS_KILL
    -- would be a second source of truth quietly disagreeing with the website.
    H.eq(NS.G, nil, "no night keeper")
    H.eq(NS.R, nil, "no roster reader")
    H.eq(NS.W, nil, "and nothing watching for a boss to die")

    -- the shared lib's raid loot recorder (minor 21) listens for ENCOUNTER_END to name the boss
    -- a drop came from; that is the lib's, not this addon keeping nights again
    local lootFrame = _G.LibBiSComm and _G.LibBiSComm._lootFrame
    H.ok(lootFrame ~= nil, "the lib's loot recorder frame is known (so it is the only one let off)")
    for _, fr in ipairs(H.frames) do
        H.ok(fr == lootFrame or not (fr._events and (fr._events.BOSS_KILL or fr._events.ENCOUNTER_END
                                  or fr._events.ENCOUNTER_START)),
             "no frame is still listening for an encounter")
    end

    -- and the record it used to keep is dropped rather than left to rot in saved variables where
    -- nothing can read it any more
    _G.BiSGuildDB.nights = { { kills = {} } }
    _G.BiSGuildDB.taught = { [1] = "flask" }
    fire("ADDON_LOADED", "BiSGuild")
    H.eq(_G.BiSGuildDB.nights, nil, "an old nights table is cleared on load")
    H.eq(_G.BiSGuildDB.taught, nil, "and the old consumables list with it")
end

H.section("no report is not an empty report")
do
    _G.BiSGuildReport = nil
    H.eq(P.Report(), nil, "with no file written there is no report")
    H.eq(P.Of("Kumlust"), nil, "and nobody has numbers from it")
    H.eq(#P.Rows(), 0, "and the list is empty rather than erroring")

    -- THE FILE IS NAMED IN THE TOC AND IS NOT IN GIT. A fresh install has none, and deploy.sh
    -- wipes the game folder before copying, so a deploy removes it too. Looking broken at that
    -- moment is the easy mistake; saying what to do is the fix. And a typo lands here too (anything
    -- unknown is the report), so it points at the NOTEBOOK - the PowerShell road is the officers'
    -- own since 18 Oct and a raider must never be sent down it
    for _, logs in ipairs({ false, true }) do
        _G.BiSGuildDB.logs = nil
        if logs then P.SetLogs("C:\\Program Files (x86)\\World of Warcraft\\_anniversary_\\Logs") end
        local before = #said
        _G.SlashCmdList.BISGUILD("report")
        local out = table.concat(said, "\n", before + 1, #said)
        H.ok(out:find("/bisg paste", 1, true) ~= nil and out:find("/bisg script", 1, true) == nil,
             ("no report (%s logs folder): it points at the notebook, never the script"):format(logs and "a" or "no"), out)
    end
    _G.BiSGuildDB.logs = nil
end

--=============================================================================
-- THE WINDOW. Arn: "give me a bis themed window for bis guild so i can copy and paste and not have
-- to write out commands, also the warning can get lost easy in the chat, better to make them a pop
-- up in the window where they can confirm with a button".
--
-- THE OFFICERS' OWN SINCE 18 OCT 2026 (Arn: "a secret powershell feature just for us"). Raiders
-- read their logs in the notebook; the warning screen and the hash check went with the fingerprint.
--=============================================================================
H.section("the officers' window: the command, at once")
do
    local U = NS.U
    H.ok(U ~= nil, "there is a window")
    P.SetLogs("C:\\Program Files (x86)\\World of Warcraft\\_anniversary_\\Logs")

    local f = U.Build()
    H.ok(f ~= nil, "it builds")
    U.Refresh()
    H.ok(f.warn == nil and f.hashLine == nil and f.back == nil, "no warning screen and no hash check any more")
    H.ok(f.cmd:GetText():find("logreport.ps1", 1, true) ~= nil, "the command is there at once", f.cmd:GetText())
    H.ok(f.cmd:GetText():find("_anniversary_\\Logs", 1, true) ~= nil,
         "with the paths already filled in - nothing to type")
    -- THE PROMPT IS A LABEL, NOT PART OF THE TEXT (5 Oct 2026): pasted with the command, PowerShell
    -- answers "The term 'PS>' is not recognized"
    H.ok(f.cmd:GetText():find("PS>", 1, true) == nil,
         "and no prompt in the copyable text", f.cmd:GetText())
    H.eq(f.prompt:GetText(), "PS>", "the prompt beside it is a label")

    -- THE CLIPBOARD IS PROTECTED, AND BEING IN THE CENSUS DID NOT MEAN WE COULD USE IT (5 Oct
    -- 2026). CopyToClipboard is on both baselines, the fence passed, and the client answered:
    --
    --   [ADDON_ACTION_FORBIDDEN] AddOn 'BiSGuild' tried to call the protected function 'UNKNOWN()'
    --
    -- The fence proves a NAME exists. It says nothing about permission.
    --
    -- And the guard written for this could not work: a pcall around a forbidden call returns CLEAN.
    -- The refusal arrives later as an event, so the window said "copied" while nothing had been,
    -- and the player got a red error on top. Measured on 3 Oct, written down, not applied.
    do
        -- a client that HAS the call must still not be called: the suite fails if anything reaches
        -- for it, which is the only way this stays out
        local reached = false
        local realCopy = _G.CopyToClipboard
        _G.CopyToClipboard = function() reached = true end

        f.cmd._scripts.OnMouseUp(f.cmd)
        H.eq(reached, false, "clicking the command NEVER calls the protected clipboard function")
        H.ok(f.flash:GetText():find("Ctrl+C", 1, true) ~= nil,
             "it says which key to press instead", f.flash:GetText())
        H.ok(f.flash:GetText():find("copied", 1, true) == nil,
             "and never claims it copied, because it did not")

        _G.CopyToClipboard = realCopy
    end

    -- IT SHOULD LOOK LIKE A SHELL (5 Oct 2026). Arn: "the more we make it look like a powershell
    -- window the better blinking _ and everything". Not only taste: the box holding a command you
    -- are about to run on your own computer should NOT look like the rest of the addon, because it
    -- is not part of it.
    H.ok(f.prompt ~= nil and f.prompt:GetText() == "PS>", "there is a prompt, not a label")
    H.ok(f.caret ~= nil and f.caret:GetText() == "_", "and a cursor")
    H.ok(f.cmdWrap ~= nil and f.cmdWrap._scripts.OnUpdate ~= nil, "which is driven by a ticker")

    -- the blink: half a second lit, half dark, at the rate the house console uses so two BiS
    -- windows open together do not blink against each other
    local tick = f.cmdWrap._scripts.OnUpdate
    f.cmdWrap.t = 0
    tick(f.cmdWrap, 0.1)
    local lit = f.caret:GetAlpha()
    tick(f.cmdWrap, 0.5)
    local dark = f.caret:GetAlpha()
    H.ok(lit == 1 and dark == 0, "the cursor blinks",
         tostring(lit) .. "/" .. tostring(dark))
    tick(f.cmdWrap, 0.5)
    H.eq(f.caret:GetAlpha(), 1, "and comes back - it is a blink, not a fade-out")

    -- ESCAPE CLOSES IT (5 Oct 2026, Arn: "esc does not close this window")
    H.ok(f._scripts.OnKeyDown ~= nil, "the window handles keys itself")
    U.Show()
    f._scripts.OnKeyDown(f, "ESCAPE")
    H.eq(f:IsShown(), false, "escape closes it")
    U.Show()
    f._scripts.OnKeyDown(f, "A")
    H.eq(f:IsShown(), true, "and any other key is left alone, so typing still reaches chat")

    -- no logs folder: the window says so rather than offering an empty command
    _G.BiSGuildDB.logs = nil
    U.Refresh()
    H.eq(f.cmd:GetText(), "", "with no logs folder there is no command to copy")
    P.SetLogs("C:\\Program Files (x86)\\World of Warcraft\\_anniversary_\\Logs")
    U.Hide()
end

H.section("/bisg script: the officers' line, and the fingerprint gone")
do
    -- THE FINGERPRINT IS GONE (18 Oct 2026). Arn: "can we get rid of the fingerprint thing and just do
    -- a secret powershell feature just for us". It guarded the script raiders ran (4-18 Oct); raiders
    -- run the notebook now. Gone everywhere it lived, so nothing half-remembers it.
    for _, rel in ipairs({ "Core/Build.lua", "Tools/manifest.txt", "Tools/stamp.ps1", "Tools/fingerprint.ps1" }) do
        H.eq(bytes(ROOT .. "/" .. rel), nil, rel .. " is gone")
    end
    H.ok(NS.BUILD == nil and NS.parts == nil and NS.broken == nil and NS.TellBroken == nil,
         "and so are the build list, the per-file stamps and the not-whole switch-off")
    H.eq(bytes(ROOT .. "/BiSGuild.toc"):find("Build.lua", 1, true), nil, "the TOC no longer loads a build file")
    for _, rel in ipairs(FILES) do
        if not rel:find("^Libs/") then
            local body = bytes(ROOT .. "/" .. rel) or ""
            H.ok(not body:find("ns%.parts%["), rel .. " carries no version stamp")
        end
    end
    local ps = bytes(ROOT .. "/Tools/logreport.ps1") or ""
    H.ok(not ps:find("Test-BiSGuildCopy", 1, true) and not ps:find("fingerprint.ps1", 1, true),
         "the script no longer refuses a copy - there is no list to check it against")

    -- THE NOTEBOOK'S LINK, AND THE PAGE'S: one link, so the page can be the check (Arn, 18 Oct: "the
    -- link should also go into the curseforge description so people can double check")
    local cf = bytes(ROOT .. "/dev/cf-desc.md") or ""
    local page = cf:match("\n%-%-%-\n(.*)$") or ""
    H.ok(page:find("(" .. NS.U.NOTEBOOK .. ")", 1, true) ~= nil, "the CurseForge page carries the window's link, exactly")
    H.ok(not page:lower():find("fingerprint", 1, true) and not page:find("Get-FileHash", 1, true),
         "and no fingerprint or check line any more")

    P.SetLogs("C:\\Program Files (x86)\\World of Warcraft\\_anniversary_\\Logs")
    local before = #said
    _G.SlashCmdList.BISGUILD("script")
    local out = table.concat(said, "\n", before + 1, #said)
    H.ok(out:find("PowerShell", 1, true) ~= nil, "/bisg script still says the word PowerShell")
    H.ok(out:find("/bisg paste", 1, true) ~= nil, "and sends raiders to the notebook instead")
    H.ok(not out:lower():find("fingerprint", 1, true) and not out:find("Get-FileHash", 1, true),
         "no fingerprint, no hash check", out)

    -- OFF THE HELP: the notebook is listed, the PowerShell road is not (it still works)
    before = #said
    _G.SlashCmdList.BISGUILD("help")
    local help = table.concat(said, "\n", before + 1, #said)
    H.ok(help:find("/bisg paste", 1, true) and not help:find("/bisg script", 1, true)
         and not help:find("/bisg window", 1, true) and not help:find("/bisg logs", 1, true),
         "/bisg help lists the notebook, not the PowerShell road", help)

    -- THE WARNING MUST COME FIRST. A caution printed under the command is one people scroll past
    -- having already copied the line.
    local warnAt = out:find("PowerShell", 1, true)
    local cmdAt = out:find("%-ExecutionPolicy")
    H.ok(warnAt and cmdAt and warnAt < cmdAt, "and all of it comes BEFORE the command itself")

    -- the file it tells you to hash must be the file the command runs
    local script = P.ScriptPath()
    H.ok(script and out:find(script, 1, true) ~= nil,
         "the file to check is the same path the command runs", tostring(script))
    _G.BiSGuildDB.logs = nil
end

H.section("told where the logs are, once")
do
    _G.BiSGuildDB.logs = nil
    H.eq(P.Logs(), nil, "nothing known to start with")
    H.eq(P.Command(), nil, "and no command can be built")

    H.eq(P.SetLogs("C:\\Program Files (x86)\\World of Warcraft\\_anniversary_"), nil,
         "the WoW folder is refused - it is the Logs folder we want")
    H.eq(P.SetLogs(""), nil, "and so is nothing")

    local set = P.SetLogs("C:\\Program Files (x86)\\World of Warcraft\\_anniversary_\\Logs")
    H.ok(set ~= nil, "the Logs folder is taken")

    -- A TRAILING SLASH WOULD MOVE THE WOW FOLDER UP A LEVEL, and the command would point at a
    -- folder with no addon in it. Pasted paths carry one often.
    P.SetLogs("C:\\Program Files (x86)\\World of Warcraft\\_anniversary_\\Logs\\")
    H.eq(P.Logs(), "C:\\Program Files (x86)\\World of Warcraft\\_anniversary_\\Logs",
         "a trailing slash is trimmed")
    -- and so are the quotes Windows adds when you copy a path
    P.SetLogs('"C:\\Program Files (x86)\\World of Warcraft\\_anniversary_\\Logs"')
    H.eq(P.Logs(), "C:\\Program Files (x86)\\World of Warcraft\\_anniversary_\\Logs",
         "and the quotes Windows wraps a copied path in")

    local cmd = P.Command()
    H.ok(cmd:find("logreport.ps1", 1, true) ~= nil, "the command names the script", cmd)
    H.ok(cmd:find("AddOns\\BiSGuild\\Tools", 1, true) ~= nil,
         "and finds the addon from the logs path alone - one answer reaches everything")
    H.ok(cmd:find("_anniversary_\\Logs", 1, true) ~= nil, "and passes the logs folder to it")
    H.ok(cmd:find("_anniversary_\\Interface", 1, true) ~= nil,
         "the script sits beside Logs in the SAME client folder, not a level up")

    -- A SHALLOW PATH STILL WORKS (5 Oct 2026). Arn set `x:\logs`, was told "logs folder
    -- remembered", and then /bisg script said "tell me where your logs are first" - the derivation
    -- went up TWO levels and re-appended the flavour, so anything shallower matched nothing and the
    -- addon denied knowing a folder it had just confirmed. Logs and Interface are siblings; one
    -- level is the whole answer.
    P.SetLogs("x:\\logs")
    H.eq(P.Logs(), "x:\\logs", "a short path is remembered")
    local short = P.ScriptPath()
    H.ok(short ~= nil, "and the script path still resolves from it", tostring(short))
    H.eq(short, "x:\\Interface\\AddOns\\BiSGuild\\Tools\\logreport.ps1",
         "one level up, then Interface", tostring(short))
    H.ok(P.Command() ~= nil, "so the command can be built")

    -- and when it genuinely cannot be worked out, it must not say "tell me where your logs are" at
    -- somebody who just told it
    _G.BiSGuildDB.logs = "Logs"
    local before2 = #said
    _G.SlashCmdList.BISGUILD("script")
    local out2 = table.concat(said, "\n", before2 + 1, #said)
    H.ok(out2:find("cannot work out where WoW is", 1, true) ~= nil,
         "a folder it cannot use is said to BE a folder it cannot use", out2)
    H.ok(out2:find("tell me where your logs are first", 1, true) == nil,
         "and not called missing when it was given")

    P.SetLogs("C:\\Program Files (x86)\\World of Warcraft\\_anniversary_\\Logs")

    _G.SlashCmdList.BISGUILD("script")
    H.ok(said[#said - 1]:find("powershell", 1, true) ~= nil
         or said[#said - 2]:find("powershell", 1, true) ~= nil, "/bisg script prints it")

    _G.BiSGuildDB.logs = nil
    _G.SlashCmdList.BISGUILD("script")
    H.ok(said[#said]:find("/bisg logs", 1, true) ~= nil,
         "and asks for the folder first when it does not know", said[#said])
end

H.section("a report that was written")
do
    -- exactly the shape logreport.py writes
    _G.BiSGuildReport = {
        written = 1791182045, kills = 2, nights = 7, zones = "Illidan Stormrage",
        rows = {
            { name = "Belbearr", attend = 100, consumes = 0 },
            { name = "Kumlust", attend = 100, consumes = 100 },
            { name = "Interrup", attend = 50, consumes = 100 },
        },
    }
    H.ok(P.Report() ~= nil, "the report is read")
    H.eq(P.Of("Kumlust").consumes, 100, "one person's numbers come back")
    H.eq(P.Of("NotInRaid"), nil, "somebody not in it has none")

    local rows = P.Rows()
    H.eq(rows[1].name, "Kumlust", "best attendance first")
    H.eq(rows[2].name, "Belbearr", "a tie on attendance breaks on consumes, best first")
    H.eq(rows[3].name, "Interrup", "then lower attendance, however good their consumes")

    local before = #said
    _G.SlashCmdList.BISGUILD("report")
    local printed = table.concat(said, "\n", before + 1, #said)
    H.ok(printed:find("Kumlust", 1, true) ~= nil, "/bisg report prints the people in it")
    H.ok(printed:find("Illidan Stormrage", 1, true) ~= nil, "and says which bosses it came from")

    -- A PERCENTAGE NEEDS ITS DENOMINATOR ON SCREEN (5 Oct 2026). Arn asked how anyone keeps track
    -- of attendance over time - and the answer only means something if the window says how many
    -- nights it is over. 100% of one night is not a record, and somebody will argue with it.
    NS.U.Show()
    local shown = NS.U.frame.report:GetText()
    H.ok(shown:find("7 raid night", 1, true) ~= nil,
         "the window says how many nights the numbers are over", shown)
    NS.U.Hide()
    H.ok(printed:find("100%", 1, true) ~= nil, "with the percentages")

    -- a half-written or hand-mangled file must not take the addon down with it
    _G.BiSGuildReport = { written = 1, kills = 1 }
    H.eq(P.Report(), nil, "a report with no rows is no report")
    _G.BiSGuildReport = "not a table"
    H.eq(P.Report(), nil, "and neither is something that is not a table")
    _G.BiSGuildReport = nil
end

--=============================================================================
-- DOES EVERY LABEL FIT ITS WINDOW (6 Oct 2026, ported from BiSTools). Arn found labels running out
-- of a BiSTools window with that suite green, and asked for "a check for cut offs or overflows that
-- happens often". Every shown label inside the window is measured where it actually STARTS -
-- following what it is pinned to: the window's edge, a frame, another label - and must end inside.
--
-- WIDTH, CALIBRATED ON THE CLIENT, NOT GUESSED: capitals and digits 0.75 px per point, lowercase
-- 0.55, spaces and punctuation 0.3 (BiSTools, from Arn's screenshots). Inline |T..:w:h|t textures
-- take their width, colour escapes none. The mock's own GetStringWidth (0.6 flat) stays as it is:
-- BiSTheme's T.Fit trims by it, and changing it changes what the addon draws.
--=============================================================================
local function lineWidth(t, size)
    local tex = 0
    t = t:gsub("|T[^|]-:(%d+):%d+[^|]*|t", function(w) tex = tex + tonumber(w) return "" end)
    t = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    local px = 0
    for ch in t:gmatch(".") do
        if ch:match("[%u%d]") then px = px + 0.75 elseif ch:match("%l") then px = px + 0.55 else px = px + 0.3 end
    end
    return px * size + tex
end
-- A "\n" is a new line, not a character: the widest LINE is the label's width. (BiSTools has no
-- multi-line labels; this window's warning is one.)
local function widest(text, size)
    local best, bestLine = 0, ""
    for line in (tostring(text or "") .. "\n"):gmatch("(.-)\n") do
        local w = lineWidth(line, size)
        if w > best then best, bestLine = w, line end
    end
    return best, bestLine
end
local function hasL(p) return p:find("LEFT") ~= nil end
local function hasR(p) return p:find("RIGHT") ~= nil end

-- left edge and width of any region, in px from the window's left; nil when it cannot be followed.
-- FRAMES ARE FOLLOWED, not assumed to span the window: the warning hangs off two corners, a button
-- off one corner and its own size. A frame with no anchor at all spans the window, as in BiSTools.
local box
local function edgeX(rel, relPoint, root, depth)
    local l, w = box(rel, root, depth + 1)
    if not l then return nil end
    if hasL(relPoint) then return l elseif hasR(relPoint) then return l + w end
    return l + w / 2
end
box = function(r, root, depth)
    depth = depth or 0
    if r == root then return 0, root._w end
    if r == nil or r == _G.UIParent or depth > 10 then return nil end
    if r._all then return box(r._parent, root, depth + 1) end
    local pts = r._points
    if not pts or #pts == 0 then
        if r._isLabel or r._isTexture then return nil end
        return 0, root._w
    end
    local lp, rp, mid
    for _, p in ipairs(pts) do
        if hasL(p.point) then lp = lp or p elseif hasR(p.point) then rp = rp or p else mid = mid or p end
    end
    local L, R
    if lp then L = edgeX(lp.rel or r._parent, lp.relPoint, root, depth) if not L then return nil end L = L + lp.x end
    if rp then R = edgeX(rp.rel or r._parent, rp.relPoint, root, depth) if not R then return nil end R = R + rp.x end
    -- ANCHORED BOTH SIDES = BOUNDED: the anchors set the width, not the text
    if L and R then return L, R - L end
    local w = r._w
    if r._isLabel and not w then w = (widest(r._text, r._size or 9)) end
    w = w or 0
    if L then return L, w end
    if R then return R - w, w end
    local c = edgeX(mid.rel or r._parent, mid.relPoint, root, depth)
    if not c then return nil end
    return c + mid.x - w / 2, w
end
local function insideShown(r, root)
    if r._shown == false then return false end
    local p = r._parent
    while p do
        if p._shown == false then return false end
        if p == root then return true end
        p = p._parent
    end
    return false
end
local function plain(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
-- the font a button's own label draws in: UIPanelButtonTemplate's NormalFont is GameFontNormal
local BUTTON_SIZE = { UIPanelButtonTemplate = H.FONT_SIZE.GameFontNormal }

local function fitsIn(root, what)
    local width, bad, measured = root._w, {}, 0
    for _, fs in ipairs(H.labels) do
        if fs._text ~= "" and insideShown(fs, root) then
            local l, span = box(fs, root)
            if l then
                measured = measured + 1
                local need, line = widest(fs._text, fs._size or 9)
                -- A LABEL PINNED LEFT AND RIGHT (or given a width) is bounded by its span. The code
                -- breaks those lines itself with "\n" and never asks for word wrap, so a line wider
                -- than the span is one the client wraps or clips where nobody planned it: measured.
                local pl, pr = false, false
                for _, p in ipairs(fs._points or {}) do
                    if hasL(p.point) then pl = true elseif hasR(p.point) then pr = true end
                end
                local bounded = fs._w ~= nil or (pl and pr)
                if bounded and need > span + 1 then
                    bad[#bad + 1] = ("%q needs %d px, its span is %d"):format(plain(line), need, span)
                elseif l < -1 or l + span > width + 1 then
                    bad[#bad + 1] = ("%q needs %d px from %d, the window is %d"):format(plain(line), need, l, width)
                end
            end
        end
    end
    -- A BUTTON'S WORDS are a label too: centred on the button, and must fit the button
    for _, b in ipairs(H.frames) do
        local size = BUTTON_SIZE[b._template]
        if size and b._text ~= "" and insideShown(b, root) then
            local l, bw = box(b, root)
            if l then
                measured = measured + 1
                local need = lineWidth(b._text, size)
                if need > bw + 1 then
                    bad[#bad + 1] = ("button %q needs %d px, the button is %d"):format(plain(b._text), need, bw)
                elseif l < -1 or l + bw > width + 1 then
                    bad[#bad + 1] = ("button %q sits %d..%d, the window is %d"):format(plain(b._text), l, l + bw, width)
                end
            end
        end
    end
    H.ok(measured > 0, what .. ": the fit check measured something (a check that sees nothing proves nothing)")
    H.ok(#bad == 0, what .. ": every label fits - " .. table.concat(bad, "; "))
    H.say(("  (fit) %s: %d label(s) measured"):format(what, measured))
    return measured
end

H.section("every label fits the window")
do
    local U = NS.U
    local f = U.Build()
    local tick = f.cmdWrap._scripts.OnUpdate
    local function show()
        U.Show()
        -- the console fades its words in on the ticker, by the CLOCK: run a second of it, as the
        -- client would before anybody reads the window
        for _ = 1, 4 do H.clock = H.clock + 0.3 tick(f.cmdWrap, 0.3) end
    end
    P.SetLogs("C:\\Program Files (x86)\\World of Warcraft\\_anniversary_\\Logs")
    _G.BiSGuildReport = nil

    -- the command, no report yet, and the "press Ctrl+C" notice from clicking it
    show()
    f.cmd._scripts.OnMouseUp(f.cmd)
    fitsIn(f, "the command, no report yet")

    -- no logs folder: the header note asks for it
    _G.BiSGuildDB.logs = nil
    show()
    fitsIn(f, "the command, no logs folder")
    P.SetLogs("C:\\Program Files (x86)\\World of Warcraft\\_anniversary_\\Logs")

    -- POPULATED, WITH THE LONGEST REAL THINGS IT WILL SHOW. A full Black Temple night is nine
    -- encounters, and logreport writes them all into `zones` (ENCOUNTER_START's names, sorted).
    -- Forever names carry a surname ("Name Surname"); a first name may be 12 letters.
    _G.BiSGuildReport = {
        written = 1791182045, kills = 9, nights = 12,
        zones = "Gurtogg Bloodboil, High Warlord Naj'entus, Illidan Stormrage, Mother Shahraz, "
             .. "Reliquary of Souls, Shade of Akama, Supremus, Teron Gorefiend, The Illidari Council",
        rows = {},
    }
    local names = { "Kumlustrande Stormwhisper", "Belbearr Ironhide", "Interrup Moonfallow",
                    "Hrsalinge Duskbringer", "Overlordwyn Blackthorne", "Kurki Saltmarsh",
                    "Thundermaul Highcrest", "Feathermoon Wildmantle", "Ashenvalea Grimstone",
                    "Dreamscythe Vandermolen" }
    for i, n in ipairs(names) do
        _G.BiSGuildReport.rows[i] = { name = n, attend = 100 - i * 7, consumes = 100 - i * 9 }
    end
    show()
    fitsIn(f, "the report, a full Black Temple night, long Forever names")

    -- the bosses did not vanish: they moved off the line and into the hover
    H.ok(f.lastHit:IsShown(), "with a report, the header lines can be hovered")
    do
        local tip, real = {}, _G.GameTooltip
        _G.GameTooltip = setmetatable({
            SetText = function(_, t) tip[#tip + 1] = t end,
            AddLine = function(_, t) tip[#tip + 1] = t end,
        }, { __index = real })
        f.lastHit._scripts.OnEnter(f.lastHit)
        _G.GameTooltip = real
        local all = table.concat(tip, "\n")
        H.eq(#tip, 10, "the hover says the kills, then one line per boss", all)
        H.ok(all:find("High Warlord Naj'entus", 1, true) and all:find("The Illidari Council", 1, true),
             "every boss is named there", all)
    end
    _G.BiSGuildReport = nil
    show()
    H.ok(not f.lastHit:IsShown(), "and with no report there is nothing to hover")

    U.Hide()
    _G.BiSGuildReport = nil
end

--=============================================================================
-- THE GUILD'S RECORD (16 Oct 2026). Arn: "All this data we are getting is from my computer, how are
-- other people going to get all this info, so if I miss one raid night what stops the addon from
-- updating". Every member keeps the nights; officers share them over the guild channel.
--=============================================================================
local function deq(a, b, skip)
    if type(a) ~= type(b) then return false end
    if type(a) ~= "table" then return a == b end
    for k, v in pairs(a) do if not (skip and skip[k]) and not deq(v, b[k]) then return false end end
    for k in pairs(b) do if not (skip and skip[k]) and a[k] == nil then return false end end
    return true
end
local function raider(present, pulls, deaths)
    return { present = present, ready = present, pulls = pulls, flask = pulls, elixir = 0, food = pulls,
             weapon = 0, weaponSeen = pulls, pots = 1, deaths = deaths or 0 }
end
local function bigNight()
    local n = { kills = 8, raiders = {}, bosses = {} }
    local names = {}
    for i = 1, 25 do
        local name = ("Raider%02d"):format(i)
        names[#names + 1] = name
        n.raiders[name] = raider(8, 11, i % 3)
    end
    for b = 1, 8 do
        n.bosses[("Boss Number %d"):format(b)] = { pulls = 2, kills = 1, best = 180000 + b, killers = names }
    end
    return n
end
local S, X = NS.S, NS.X

H.section("the record: a report folds in, the fuller copy of a date wins")
do
    NS.Books().record = nil
    local gear = {}
    for i = 1, 19 do gear[i] = { 1000 + i, 30, i == 5 and 0 or 7, 0, {} } end
    local report = {
        rows = {},
        nightly = {
            ["2026-10-09"] = { kills = 3, raiders = { Alice = raider(3, 4), Bob = raider(1, 2, 1) }, bosses = {} },
            ["2026-10-16"] = { kills = 2, raiders = { Alice = raider(2, 3) },
                               bosses = { ["Boss One"] = { pulls = 3, kills = 2, best = 245000, killers = { "Alice" } } } },
        },
        cards = { Alice = { gear = gear, gearDate = "2026-10-16" } },
    }
    local n, g = S.Import(report)
    H.eq(n, 2, "both nights taken in")
    H.eq(g, 1, "and Alice's gear")
    H.eq(S.Record().nights["2026-10-16"].by, "Kumlust", "a night says who imported it")
    H.eq(select(1, S.Import(report)), 0, "the same report twice changes nothing")

    -- Bob was there for 1 of 3 kills on the 9th: not half, so not his night
    local cards = S.Cards()
    H.ok(deq(cards.Alice.attended, { "2026-10-09", "2026-10-16" }), "Alice earned both nights")
    H.ok(deq(cards.Bob.attended, {}), "Bob, at one kill of three, earned neither")
    H.eq(cards.Alice.last.date, "2026-10-16", "her latest night's numbers")
    H.eq(cards.Bob.deaths, 1, "deaths add up over the record")
    H.eq(#cards.Alice.issues, 1, "her unenchanted chest is the one red flag")
    H.eq(cards.Alice.issues[1].slot, "chest", "on the chest")
    H.eq(S.Bosses()["Boss One"].best, 245000, "the boss page has its fastest kill")

    -- a thinner copy of the 16th (somebody's log started late) does not replace a fuller one
    H.ok(not S.Put("2026-10-16", { kills = 1, raiders = { Alice = raider(1, 1) }, bosses = {} }, "Late"),
         "a thinner copy is refused")
    H.ok(S.Put("2026-10-16", { kills = 2, raiders = { Alice = raider(2, 3), Cara = raider(2, 3) }, bosses = {} }, "Full"),
         "a fuller copy wins")
    H.ok(not S.Put("2026-10-16", { kills = 2, raiders = { Alice = raider(2, 3), Dan = raider(2, 3) }, bosses = {} }, "Tie"),
         "an equal copy does not flip it back and forth")
    H.ok(not S.Put("16 Oct", { kills = 1, raiders = {} }), "a date that is not a date is refused")

    H.ok(not S.PutGear("Alice", "2026-10-09", gear), "older gear does not replace newer")

    -- Init clears the old collector's `nights` on every load; the record is under another name
    fire("ADDON_LOADED", "BiSGuild")
    H.eq(#S.Dates(), 2, "a reload keeps the record")
end

-- A NIGHT IS ONE RAID, MERGED KILL BY KILL (dev/NIGHTS.md; Arn, 17 Oct: "all the officers run the power
-- shell and their logs are slightly different ... will BiS Guild be able to determine all these
-- happened at the same time and even though they're slightly different, reconcile")
H.section("a night is one raid; two officers' copies merge kill by kill")
do
    local keepRecord = NS.Books().record          -- the sharing tests below read the nights above
    NS.Books().record = nil
    local F = S.F
    local function pull(t, e, b, k, who, extra)
        local r = {}
        for _, w in ipairs(who or {}) do r[w] = F.READY + F.FLASK + F.FOOD + F.SEEN end
        local p = { t = t, e = e, b = b, k = k, ms = 60000 + e, r = k == 1 and r or {}, d = {}, p = {} }
        for key, v in pairs(extra or {}) do p[key] = v end
        return p
    end
    local function raid(pulls, zone)
        local n = { v = 2, i = 409, zone = zone or "Molten Core", start = pulls[1].t, pulls = pulls }
        n.kills, n.raiders, n.bosses = S.Derive(pulls)
        return n
    end
    local T0 = 1792202400
    -- officer A logged from the start but missed Magmadar (disconnected); officer B logged late
    local A = raid({ pull(T0, 663, "Lucifron", 1, { "Ann", "Bo", "Cid" }),
                     pull(T0 + 3600, 665, "Gehennas", 1, { "Ann", "Bo" }) })
    local B = raid({ pull(T0 + 1800 + 40, 664, "Magmadar", 1, { "Ann", "Bo", "Cid" }),
                     -- the same Gehennas kill, B's PC clock 25 s off, and B saw Cid there too
                     pull(T0 + 3600 + 25, 665, "Gehennas", 1, { "Ann", "Bo", "Cid" }, { d = { Bo = 1 } }) })
    H.ok(S.Put("2026-10-16 409", A, "Officer A"), "officer A's raid filed")
    H.ok(S.SameRaid(A, B), "B's copy is the same raid: same instance, a pull in common within 3 minutes")
    H.ok(S.Put("2026-10-16 409", B, "Officer B"), "officer B's copy merges in")
    local n = S.Record().nights["2026-10-16 409"]
    H.eq(#n.pulls, 3, "three bosses: Lucifron (A), Magmadar (B only), Gehennas (both, once)")
    H.eq(n.kills, 3, "three kills")
    H.eq(n.raiders.Cid.present, 3, "Cid at all three - B saw him at Gehennas where A did not")
    H.eq(n.raiders.Bo.deaths, 1, "Bo's death at Gehennas, from B's copy of it")
    H.eq(n.by, "Officer A", "the raid keeps who filed it first")
    H.ok(not S.Put("2026-10-16 409", B, "Officer B"), "the same copy again changes nothing")
    H.ok(not S.Put("2026-10-16 409", A, "Officer A"), "nor does A's own again")
    H.eq(#S.Dates(), 1, "still one night")

    -- ANOTHER TIME ZONE: officer C is in New York; her log dated the raid the next day. Same UTC
    -- seconds, so it is the same raid, filed under the key already there
    local C = raid({ pull(T0 + 10, 663, "Lucifron", 1, { "Ann", "Bo", "Cid", "Dee" }) })
    S.Put("2026-10-17 409", C, "Officer C")
    H.eq(#S.Dates(), 1, "a key from another time zone joins the raid already on record")
    H.eq(S.Record().nights["2026-10-16 409"].raiders.Dee.present, 1, "and Dee, seen only by C, is in it")

    -- TWO RAIDS THE SAME EVENING: Onyxia after MC, one instance each - two nights; Dee came to Onyxia
    -- only and keeps her night (the bug: the two were added, and she lost it)
    local ony = { v = 2, i = 249, zone = "Onyxia's Lair", start = T0 + 9000,
                  pulls = { pull(T0 + 9000, 1084, "Onyxia", 1, { "Ann", "Dee" }) } }
    H.ok(S.Put("2026-10-16 249", ony, "Officer A"), "Onyxia the same evening is its own night")
    H.eq(#S.Dates(), 2, "two nights that date")
    local cards = S.Cards()
    H.ok(deq(cards.Dee.attended, { "2026-10-16 249" }), "Dee keeps the Onyxia night")
    H.eq(S.Label("2026-10-16 249"), "2026-10-16 Onyxia's Lair", "a raid is shown by its date and name")

    -- ANOTHER TEAM, SAME INSTANCE, SAME DATE, no pull in common: a second raid, not a merge
    local other = raid({ pull(T0 + 20000, 663, "Lucifron", 1, { "Zed", "Yan" }) })
    H.ok(S.Put("2026-10-16 409", other, "Team Two"), "another team's MC that evening is filed")
    H.ok(S.Record().nights["2026-10-16 409-2"] ~= nil, "under its own key, -2")
    H.eq(S.Label("2026-10-16 409-2"), "2026-10-16 Molten Core (2)", "and shown as the second")

    -- A WHOLE-DATE NIGHT (before 17 Oct, or from a copy not yet updated) never sits beside raids
    H.ok(not S.Put("2026-10-16", { kills = 9, raiders = { Ann = raider(9, 9) }, bosses = {} }, "Old copy"),
         "a whole-date night for a date with raids is refused - it would count the evening twice")
    NS.Books().record = nil
    S.Put("2026-10-20", { kills = 2, raiders = { Ann = raider(2, 2) }, bosses = {} }, "Old")
    H.ok(S.Record().nights["2026-10-20"] ~= nil, "on a date without raids it is kept, as before")
    S.Put("2026-10-20 409", raid({ pull(T0 + 4 * 86400, 663, "Lucifron", 1, { "Ann" }) }), "New")
    H.ok(S.Record().nights["2026-10-20"] == nil and S.Record().nights["2026-10-20 409"] ~= nil,
         "and a raid of that date replaces it: the whole-date night was every raid of it added")
    H.ok(not S.Put("2026-10-20 409x", raid({ pull(T0, 1, "X", 1, { "A" }) })), "a key that is not a key is refused")
    NS.Books().record = keepRecord
end

H.section("each guild its own books (Arn, 16 Oct: 'some people have alts in other guilds')")
do
    local main = NS.Books()
    main.roster = "Bob, Kio"
    local realGI = _G.GetGuildInfo
    _G.GetGuildInfo = function() return "Some Other Guild" end
    local alt = NS.Books()
    H.ok(alt ~= main, "an alt in another guild has other books")
    H.eq(alt.roster, nil, "and does not see the main guild's pasted roster")
    H.eq(#S.Dates(), 0, "nor its raid nights - so it can never share them with its own guild")
    _G.GetGuildInfo = function() return nil end
    H.ok(NS.Books() == NS.unfiled and next(NS.unfiled) == nil, "before the client names the guild: an empty stand-in, never a guess")
    _G.GetGuildInfo = realGI
    H.ok(NS.Books() == main and main.roster == "Bob, Kio", "back on the main: its own books, as they were")
    main.roster = nil

    -- the report from this computer is filed only where its raiders are
    local keepRep = _G.BiSGuildReport
    _G.BiSGuildReport = { rows = {}, nightly = { ["2026-10-20"] = { kills = 1, raiders = {
        Kumlust = { present = 1 }, Stranger1 = { present = 1 }, Stranger2 = { present = 1 } }, bosses = {} } } }
    S.imported = {}
    _G.GetGuildInfo = function() return "Some Other Guild" end
    local realInfo = _G.GetGuildRosterInfo
    _G.GetGuildRosterInfo = function() return "Nobodyhere" end
    NS.K._guildDirty = true
    H.ok(not S.ImportWhenReady(), "an alt's guild with none of the report's raiders: not filed there")
    H.eq(NS.Books().record and NS.Books().record.nights["2026-10-20"], nil, "nothing in its books")
    _G.GetGuildInfo, _G.GetGuildRosterInfo = realGI, realInfo
    NS.K._guildDirty = true
    S.imported = {}
    H.ok(S.ImportWhenReady(), "the main's guild, where Kumlust is: filed")
    H.ok(S.Record().nights["2026-10-20"] ~= nil, "the night is in the main guild's books")
    S.Record().nights["2026-10-20"] = nil

    -- FOREVER'S ROSTER IS WHOLE NAMES (11 Dec 2026): "Haden Gorefury" on the roster, "Haden" in the
    -- report (the reader keeps the first name). Filed by whole name since 16 Oct, the roster never
    -- matched a first name, and every Forever report was refused without a word.
    _G.BiSGuildReport = { rows = {}, nightly = { ["2026-10-21"] = { kills = 1, raiders = {
        Haden = { present = 1 }, Yuzu = { present = 1 }, Stranger1 = { present = 1 } }, bosses = {} } } }
    local WHOLE = { "Haden Gorefury", "Yuzu Hime", "Tri Aric" }
    local realNum0 = _G.GetNumGuildMembers
    _G.GetNumGuildMembers = function() return #WHOLE end
    _G.GetGuildRosterInfo = function(i) return WHOLE[i], "Member", 1 end
    NS.K._guildDirty = true
    S.imported = {}
    H.ok(S.ImportWhenReady(), "a Forever roster of whole names takes a report of first names")
    H.ok(S.Record().nights["2026-10-21"] ~= nil, "and the night is on record")
    S.Record().nights["2026-10-21"] = nil
    _G.GetNumGuildMembers, _G.GetGuildRosterInfo = realNum0, realInfo
    NS.K._guildDirty = true
    _G.BiSGuildReport = keepRep

    -- the books kept account-wide before the change go to the first guild seen after it - once
    local d = _G.BiSGuildDB
    local keepGuilds, keepFiled = d.guilds, d.filedTo
    d.guilds, d.filedTo = nil, nil
    d.record, d.roster = { nights = { ["2026-09-29"] = { kills = 1, raiders = {} } }, gear = {} }, "old paste"
    local b = NS.Books()
    H.ok(b.record and b.record.nights["2026-09-29"] and b.roster == "old paste", "the old books move into this guild's")
    H.ok(d.record == nil and d.roster == nil and d.filedTo ~= nil, "and are not left account-wide")
    _G.GetGuildInfo = function() return "Some Other Guild" end
    H.eq(NS.Books().record, nil, "a second guild does not get them too")
    _G.GetGuildInfo = realGI
    d.guilds, d.filedTo = keepGuilds, keepFiled
end

-- NO REALM ON FOREVER (1.60.1 Live Update 2, 21 Nov 2026). The books were keyed "<realm>|<guild>"; the client
-- now names the realm "", so every book came up as "|<guild>" - empty - beside the real one. The books are
-- keyed by the guild name alone now (guildless: "-|<whole name>"), and every old book of that guild, from any
-- realm and the stray "|<guild>", is FOLDED into it at the first login - then kept aside, never deleted.
H.section("no realm on Forever: one book per guild, old realm books folded in at login")
do
    local F = S.F
    local function pull(t, e, b, who)
        local r = {}
        for _, w in ipairs(who) do r[w] = F.READY + F.FLASK + F.FOOD + F.SEEN end
        return { t = t, e = e, b = b, k = 1, ms = 60000 + e, r = r, d = {}, p = {} }
    end
    local function raid(pulls)
        local n = { v = 2, i = 409, zone = "Molten Core", start = pulls[1].t, pulls = pulls }
        n.kills, n.raiders, n.bosses = S.Derive(pulls)
        return n
    end
    local function count(t) local n = 0 for _ in pairs(type(t) == "table" and t or {}) do n = n + 1 end return n end
    local T0 = 1793000000
    local keep = { db = _G.BiSGuildDB, GUN = _G.GetUnitName, GI = _G.GetGuildInfo, IG = _G.IsInGuild,
                   rep = _G.BiSGuildReport, imported = S.imported, ledgers = NS.Loot.ledgers }
    _G.BiSGuildReport = nil
    -- Forever's names: UnitName the first name ("Kumlust"), GetUnitName(unit, false) the whole one
    _G.GetUnitName = function(u) if u == "player" then return "Kumlust Stoneward" end return nil end
    -- A FAKE LOGIN: the saved variables come in, the client names the guild. No click, no window, nothing typed.
    local function login(db)
        _G.BiSGuildDB = db
        NS.folded, S.imported, NS.Loot.ledgers = {}, {}, {}
        fire("ADDON_LOADED", "BiSGuild")
        fire("PLAYER_GUILD_UPDATE")
        return _G.BiSGuildDB
    end

    H.eq(GetRealmName(), "", "the stand-in names the realm as the client does now: empty")
    H.eq(GetRealmID(), 0, "and its id: zero")
    H.eq(NS.GuildKey(), "The Heathens", "a guild's books are keyed by the guild name alone")
    _G.IsInGuild = function() return false end
    H.eq(NS.GuildKey(), "-|Kumlust Stoneward", "guildless: by the WHOLE name (UnitName is the first name only)")
    _G.IsInGuild = keep.IG

    -- (a) Arn's save on 21 Nov: the real book under the realm, a near-empty stray "|guild" beside it, another
    -- guild's book, and the guildless books of this character (first name) and of another one
    local MC = raid({ pull(T0, 663, "Lucifron", { "Ann", "Bo" }), pull(T0 + 3600, 665, "Gehennas", { "Ann", "Bo" }) })
    local realBook = {
        roster = "Ann, Bo",
        record = { nights = { ["2026-11-10 409"] = MC,
                              ["2026-10-01"] = { kills = 1, raiders = { Ann = raider(1, 1) }, bosses = {} } },
                   gear = { Ann = { date = "2026-11-10", gear = { { id = 1 } } } }, archived = {}, restored = {} },
        punctual = { ann = { [T0] = { d = 30, late = true } } },
        copies = { ["Gnarly Gnar"] = { v = "0.5.2", t = 100 } },
        loot = { lines = { "L1", "L2" }, meta = { [7] = { w = 2 } }, bad = {} },
    }
    local d = login({
        comm = true, forever10 = true, filedTo = "CAMWOW US1 Realm 2 PvP|The Heathens",
        guilds = {
            ["CAMWOW US1 Realm 2 PvP|The Heathens"] = realBook,
            ["|The Heathens"] = { record = { nights = {}, gear = {}, archived = {}, restored = {} }, punctual = {},
                                  loot = { lines = {}, meta = {}, bad = {} } },
            ["CAMWOW US1 Realm 2 PvP|Some Other Guild"] = { roster = "Zed" },
            ["-|CAMWOW US1 Realm 2 PvP|Kumlust"] = { loot = { lines = { "G1" }, meta = {}, bad = {} } },
            ["-||Kumlust"] = {},
            ["-|CAMWOW US1 Realm 6 PvP|Pakune"] = { loot = { lines = { "P1" } } },
        },
    })
    -- read RAW first: live in the saved table itself, not only once something asks for the books
    local g = d.guilds["The Heathens"]
    H.ok(type(g) == "table", "after a login with no user action, the guild's book is under its name")
    H.eq(g and g.roster, "Ann, Bo", "the pasted roster is live")
    H.ok(g and g.record and g.record.nights["2026-11-10 409"] ~= nil and g.record.nights["2026-10-01"] ~= nil,
         "both nights are live (a raid and a whole-date night)")
    H.ok(g and g.punctual and g.punctual.ann and g.punctual.ann[T0] and g.punctual.ann[T0].late == true,
         "the punctuality is live")
    H.ok(g and g.copies and g.copies["Gnarly Gnar"] ~= nil, "the guildmates' versions are live")
    H.ok(g and g.loot and #g.loot.lines == 2 and g.loot.meta[7] and g.loot.meta[7].w == 2, "the loot ledger is live")
    H.eq(d.guilds["CAMWOW US1 Realm 2 PvP|The Heathens"], nil, "the old realm book is out of the books")
    H.eq(d.guilds["|The Heathens"], nil, "and so is the stray one the bug made")
    H.ok(type(d.oldRealmBooks) == "table" and d.oldRealmBooks["CAMWOW US1 Realm 2 PvP|The Heathens"] == realBook
         and d.oldRealmBooks["|The Heathens"] ~= nil, "both kept aside under oldRealmBooks, untouched")
    H.ok(realBook.record.nights["2026-11-10 409"] ~= g.record.nights["2026-11-10 409"],
         "the live book holds copies, so the one kept aside never changes with it")
    -- and the addon reads it
    H.eq(NS.Books(), g, "ns.Books() answers that book")
    H.eq(#S.Dates(), 2, "the record shows both nights")
    H.eq(NS.Login.Book().ann[T0].d, 30, "the punctuality reads back")
    -- (fence) another guild's book is not folded in, nor touched
    H.eq(d.guilds["CAMWOW US1 Realm 2 PvP|Some Other Guild"] and d.guilds["CAMWOW US1 Realm 2 PvP|Some Other Guild"].roster,
         "Zed", "another guild's realm book stays as it was until one of ITS members logs in")
    _G.GetGuildInfo = function() return "Some Other Guild" end
    H.eq(NS.Books().roster, "Zed", "an alt in that guild: its own book, folded under its own name")
    H.eq(d.guilds["Some Other Guild"] and d.guilds["Some Other Guild"].roster, "Zed", "filed as 'Some Other Guild'")
    H.eq(#S.Dates(), 0, "and it never sees The Heathens' nights")
    _G.GetGuildInfo = keep.GI
    H.eq(NS.Books().roster, "Ann, Bo", "back on the main: its own book, as it was")
    -- guildless: the first-name books of THIS character fold into its whole name; another character's stay
    _G.IsInGuild = function() return false end
    fire("PLAYER_GUILD_UPDATE")
    local solo = d.guilds["-|Kumlust Stoneward"]
    H.ok(type(solo) == "table" and solo.loot and solo.loot.lines[1] == "G1", "guildless: folded into the whole name at once")
    H.ok(d.guilds["-|CAMWOW US1 Realm 2 PvP|Kumlust"] == nil and d.guilds["-||Kumlust"] == nil
         and d.oldRealmBooks["-|CAMWOW US1 Realm 2 PvP|Kumlust"] ~= nil and d.oldRealmBooks["-||Kumlust"] ~= nil,
         "its old books kept aside")
    H.ok(d.guilds["-|CAMWOW US1 Realm 6 PvP|Pakune"] ~= nil, "another character's guildless book is not taken")
    _G.IsInGuild = keep.IG

    -- (b) the next login: nothing moves, nothing doubles
    local aside = count(d.oldRealmBooks)
    d = login(d)
    g = d.guilds["The Heathens"]
    H.eq(count(d.oldRealmBooks), aside, "a second login moves nothing (the fold is once)")
    H.ok(count(g.record.nights) == 2 and count(g.punctual.ann) == 1 and #g.loot.lines == 2, "and doubles nothing")
    -- a stray made again (an older BiS Guild run once) folds in too, kept aside beside the first
    d.guilds["|The Heathens"] = { roster = "stale paste", copies = { Newbie = { v = "1.1.1", t = 300 } } }
    d = login(d)
    g = d.guilds["The Heathens"]
    H.ok(d.guilds["|The Heathens"] == nil and d.oldRealmBooks["|The Heathens (2)"] ~= nil, "a second stray: kept aside as (2)")
    H.ok(g.roster == "Ann, Bo" and g.copies.Newbie ~= nil, "the live roster stays; what is new is added")

    -- (c) TWO REALMS, ONE GUILD NAME: one book, merged field by field
    local A = raid({ pull(T0, 663, "Lucifron", { "Ann", "Bo" }) })
    local B = raid({ pull(T0 + 20, 663, "Lucifron", { "Ann", "Bo", "Cid" }),        -- the same kill, a clock 20 s off
                     pull(T0 + 1800, 664, "Magmadar", { "Ann", "Bo", "Cid" }) })
    local X1 = raid({ pull(T0 - 5 * 86400, 663, "Lucifron", { "Ann" }) })
    local X2 = raid({ pull(T0 - 5 * 86400 + 10, 663, "Lucifron", { "Ann" }) })
    d = login({ forever10 = true, filedTo = "Realm 2|The Heathens", guilds = {
        ["Realm 2|The Heathens"] = {
            record = { nights = { ["2026-11-12 409"] = A, ["2026-11-07 409"] = X1 },
                       gear = { Ann = { date = "2026-11-01", gear = { { id = 1 } } } }, archived = {}, restored = {} },
            punctual = { ann = { [T0] = { d = 10 }, [T0 - 7 * 86400] = { d = 5 } } },
            copies = { Gnar = { v = "1.0.0", t = 200 } },
            loot = { lines = { "L1", "L2" }, meta = { [7] = { w = 1 } }, bad = { "x" } },
        },
        ["Realm 4|The Heathens"] = {
            roster = "Cid",
            record = { nights = { ["2026-11-12 409"] = B },
                       gear = { Ann = { date = "2026-11-08", gear = { { id = 2 } } } },
                       archived = { ["2026-11-07 409"] = { night = X2, t = 500, by = "Off" } }, restored = {} },
            punctual = { ann = { [T0] = { d = 99 } }, bo = { [T0] = { d = 0 } } },
            copies = { Gnar = { v = "0.5.2", t = 100 } },
            loot = { lines = { "L2", "L3" }, meta = { [7] = { w = 3, direct = true } }, bad = { "y" }, importedFromBiSLoot = true },
        },
    } })
    g = d.guilds["The Heathens"]
    local rec = g.record
    H.eq(count(rec.nights), 1, "the same raid seen on two realms is ONE night (merged kill by kill)")
    local mc = rec.nights["2026-11-12 409"]
    H.ok(mc and #mc.pulls == 2 and mc.raiders.Cid ~= nil, "with every pull either copy saw, and who was in it")
    H.ok(rec.archived["2026-11-07 409"] ~= nil and rec.nights["2026-11-07 409"] == nil,
         "a raid archived on one realm's book stays archived, the other realm's copy does not bring it back")
    H.eq(rec.gear.Ann.date, "2026-11-08", "gear: the newer set wins")
    H.eq(count(g.punctual.ann), 2, "punctuality: one verdict per raid start, never counted twice")
    H.eq(g.punctual.ann[T0].d, 10, "and the first verdict stands (as L.Mark)")
    H.ok(g.punctual.bo and g.punctual.bo[T0], "a raider only one book knew is added")
    H.eq(g.copies.Gnar.v, "1.0.0", "versions: the newest heard wins")
    H.eq(#g.loot.lines, 3, "loot lines: every line once")
    H.ok(g.loot.meta[7].w == 3 and g.loot.meta[7].direct == true and #g.loot.bad == 2 and g.loot.importedFromBiSLoot == true,
         "loot meta: the most witnesses, direct if either said so; bad lines kept; the import stamp kept")
    H.eq(g.roster, "Cid", "the roster: the only one there")
    H.eq(count(d.oldRealmBooks), 2, "both realm books kept aside")

    -- (d) a save the bug never touched: just the realm book - folded the same way
    d = login({ forever10 = true, guilds = { ["Dreamscythe|The Heathens"] = { roster = "Old, Paste" } } })
    H.eq(d.guilds["The Heathens"] and d.guilds["The Heathens"].roster, "Old, Paste", "an untouched save: folded at login")
    H.ok(d.guilds["Dreamscythe|The Heathens"] == nil and d.oldRealmBooks["Dreamscythe|The Heathens"] ~= nil, "and kept aside")

    -- (e) a fresh install: one empty book under the guild's name, nothing kept aside
    d = login(nil)
    H.ok(type(d.guilds) == "table" and type(d.guilds["The Heathens"]) == "table", "a fresh install: the guild's book")
    H.eq(d.oldRealmBooks, nil, "and no oldRealmBooks table at all")
    H.eq(count(d.guilds), 1, "one book")

    _G.BiSGuildDB, _G.GetUnitName, _G.GetGuildInfo, _G.IsInGuild = keep.db, keep.GUN, keep.GI, keep.IG
    _G.BiSGuildReport, S.imported, NS.Loot.ledgers = keep.rep, keep.imported, keep.ledgers
    NS.folded = {}
end

H.section("a night on the wire: small, and the same night after")
do
    local night = bigNight()
    local text = X.EncodeNight(night)
    local parts = math.ceil(#text / X.CHUNK)
    H.say(("   a 25-raider, 8-boss night: %d characters, %d parts"):format(#text, parts))
    H.ok(parts <= 12, "a full raid night is a dozen parts at most: " .. parts)
    H.ok(deq(X.DecodeNight(text), night), "and decodes to the same night")
    H.eq(X.DecodeNight("garbage"), nil, "garbage decodes to nothing")
    H.eq(X.DecodeNight("1#Bob:1.2#"), nil, "a raider short of numbers is refused")

    local gear = {}
    for i = 1, 19 do gear[i] = i == 18 and { 0, 0, 0, 0, {} } or { 30000 + i, 66, 2500 + i, i == 16 and 2623 or 0, i == 1 and { 4001, 4002 } or {} } end
    local gtext = X.EncodeGear(gear)
    H.ok(#gtext <= 2 * X.CHUNK, "a raider's gear is two parts at most: " .. #gtext)
    H.ok(deq(X.DecodeGear(gtext), gear), "and decodes to the same gear")
end

H.section("sharing: officers answer, members are not believed")
do
    local ROSTER = { { "Kumlust-Dreamscythe", 1 }, { "Bigboss", 0 }, { "Memberguy", 4 } }
    local realNum, realInfo = _G.GetNumGuildMembers, _G.GetGuildRosterInfo
    _G.GetNumGuildMembers = function() return #ROSTER end
    _G.GetGuildRosterInfo = function(i) local r = ROSTER[i] return r[1], "rank", r[2] end
    lib._guildDirty = true
    X._ranksDirty = true

    H.ok(X.IsOfficer("Kumlust") and X.IsOfficer("Bigboss"), "ranks 0 and 1 are officers")
    H.ok(not X.IsOfficer("Memberguy") and not X.IsOfficer("Stranger"), "a member and a stranger are not")
    -- THE GUILD INFORMATION TEXT IS NEVER READ (Arn's BugGrabber, 19 Oct: GetGuildInfoText is protected
    -- on Forever - an addon calling it is blocked). The mock is the client: calling it is the block.
    local asked = 0
    _G.GetGuildInfoText = function() asked = asked + 1 error("ADDON_ACTION_BLOCKED: GetGuildInfoText", 0) end
    H.eq(X.OfficerRank(), 1, "the guild master and the rank under")
    X.Announce()
    H.eq(asked, 0, "and the protected Guild Information text is never asked")
    NS.DB().officerRank = 4
    H.ok(X.IsOfficer("Memberguy"), "the saved officerRank still moves it, on this client (testing)")
    NS.DB().officerRank = nil
    _G.GetGuildInfoText = nil

    local function drain()
        for _ = 1, 40 do H.clock = H.clock + 2 H.RunTimers() end
    end
    local function ours(cmd)
        local out = {}
        for _, w in ipairs(H.wire) do
            if w.channel == "GUILD" and w.msg:find("|GLOG|" .. cmd .. "|", 1, true) then out[#out + 1] = w end
        end
        return out
    end
    local function hear(sender, w) lib:OnMessage("BiS", w.msg, "GUILD", sender) end

    drain()
    H.wire = {}
    -- an officer with nights says so; the line fits one message
    H.ok(X.Announce(), "an officer announces what they hold")
    drain()
    local have = ours("HAVE")
    H.eq(#have, 1, "in one line")
    H.ok(have[1] and have[1].msg:find("261016.2.2", 1, true), "newest first, with raiders and kills", have[1] and have[1].msg)

    -- somebody missing the 16th hears it and asks - once
    local mine = S.Record()
    NS.Books().record = { nights = {}, gear = {} }
    H.wire = {}
    hear("Memberguy", have[1])
    drain()
    H.eq(#ours("WANT"), 0, "a member's HAVE is not worth asking about")
    hear("Bigboss", have[1])
    drain()
    local want = ours("WANT")
    H.eq(#want, 1, "an officer's HAVE: the missing night is asked for, once")
    H.ok(want[1] and want[1].msg:find("2026-10-16", 1, true), "the newest missing date first")

    -- the officer answers: a part every two seconds, every part under the client's limit
    NS.Books().record = mine
    H.wire = {}
    X.handlers.WANT("Memberguy", "2026-10-16")
    drain()
    local parts = ours("NIGHT")
    H.ok(#parts >= 1, "the officer answers the WANT: " .. #parts .. " part(s)")
    local long = 0
    for _, w in ipairs(parts) do long = math.max(long, #w.msg) end
    H.ok(long <= 250, "every part fits the 255-byte limit: " .. long)

    -- the parts, heard by a member with nothing: the same night arrives
    local sent = mine.nights["2026-10-16"]
    NS.Books().record = { nights = {}, gear = {} }
    for _, w in ipairs(parts) do hear("Memberguy", w) end
    H.eq(S.Record().nights["2026-10-16"], nil, "from a member it is not taken in")
    for _, w in ipairs(parts) do hear("Bigboss", w) end
    H.ok(deq(S.Record().nights["2026-10-16"], sent, { by = true }), "from an officer it arrives whole")
    H.eq(S.Record().nights["2026-10-16"].by, "Bigboss", "and says who sent it")

    -- ONE ANSWER, NOT TEN: an officer who hears another officer's first part stands down
    NS.Books().record = mine
    H.wire = {}
    X.handlers.WANT("Memberguy", "2026-10-16")
    hear("Bigboss", parts[1])
    drain()
    H.eq(#ours("NIGHT"), 0, "another officer already answering: we stay quiet")

    -- a member never answers, even holding the night
    ROSTER[1][2] = 4
    X._ranksDirty = true
    H.wire = {}
    X.handlers.WANT("Bigboss", "2026-10-16")
    drain()
    H.eq(#ours("NIGHT"), 0, "a member holding the night does not answer")
    H.ok(not X.Announce(), "nor announce")
    ROSTER[1][2] = 1
    X._ranksDirty = true

    -- RAIDS ON THE WIRE (dev/NIGHTS.md, 17 Oct): HAVE2 / WANT2 / NIGHT2, every pull, merged on arrival
    do
        local F, T0 = S.F, 1792202400
        local function pull(t, e, b, k, who, deaths)
            local r = {}
            for _, w in ipairs(who) do r[w] = F.READY + F.FLASK + F.FOOD end
            return { t = t, e = e, b = b, k = k, ms = 90000, r = k == 1 and r or {}, d = deaths or {}, p = { Ann = 1 } }
        end
        local names25 = {}
        for i = 1, 25 do names25[i] = ("Raider%02d"):format(i) end
        local pulls = {}
        for b = 1, 10 do
            pulls[#pulls + 1] = pull(T0 + b * 900 - 300, 600 + b, "Boss " .. b, 0, {}, { Raider03 = 1 })      -- a wipe
            pulls[#pulls + 1] = pull(T0 + b * 900, 600 + b, "Boss " .. b, 1, names25)
        end
        local big = { v = 2, i = 409, zone = "Molten Core", start = T0, pulls = pulls }
        local text = X.EncodeRaid(big)
        local nparts = math.ceil(#text / X.CHUNK)
        H.say(("   a 25-raider raid, 10 kills and 10 wipes: %d characters, %d parts"):format(#text, nparts))
        H.ok(nparts <= X.MAX_PARTS, "a big raid fits the parts limit: " .. nparts)
        local back = X.DecodeRaid(text)
        H.ok(back and #back.pulls == 20 and back.pulls[2].r.Raider25 == F.READY + F.FLASK + F.FOOD
             and back.pulls[1].d.Raider03 == 1 and back.zone == "Molten Core",
             "and decodes to the same pulls, flags, deaths and raid name")
        H.eq(X.DecodeRaid("2#409#1#Ann#X#1.1.1.1.9:::#Z"), nil, "a pull pointing at a boss that is not there is refused")
        H.eq(X.DecodeRaid("garbage"), nil, "garbage decodes to nothing")
        -- the check number ignores times: two officers' clocks never agree to the second
        local shifted = { v = 2, i = 409, pulls = {} }
        for i, p in ipairs(pulls) do local q = {} for k2, v2 in pairs(p) do q[k2] = v2 end q.t = p.t + 40 shifted.pulls[i] = q end
        H.ok(select(2, X.Check(big)) == select(2, X.Check(shifted)), "the same raid on a clock 40 s off: the same check number")
        H.eq(X.Day("2026-10-17 409"), 20743, "a key's date as a day number")

        local mine = NS.Books().record
        NS.Books().record = { nights = {}, gear = {} }
        S.Put("2026-10-16 409", big, "Kumlust")
        local raidRecord = NS.Books().record
        H.wire = {}
        X.Announce()
        drain()
        local have2 = ours("HAVE2")
        H.ok(have2[1] and have2[1].msg:find("261016-409.20.", 1, true) and #have2[1].msg <= 250,
             "an officer announces its raids: key, pulls, check", have2[1] and have2[1].msg)
        -- a member with nothing hears it and asks with WANT2
        NS.Books().record = { nights = {}, gear = {} }
        X.wanted = {}
        H.wire = {}
        hear("Bigboss", have2[1])
        drain()
        local want2 = ours("WANT2")
        H.ok(want2[1] and want2[1].msg:find("2026-10-16 409", 1, true), "the missing raid is asked for by its key")
        -- the officer answers with NIGHT2; the member takes it in whole
        NS.Books().record = raidRecord
        H.wire = {}
        X.handlers.WANT2("Memberguy", "2026-10-16 409")
        drain()
        local p2 = ours("NIGHT2")
        H.ok(#p2 >= 1 and #p2 <= X.MAX_PARTS, "the officer answers in parts: " .. #p2)
        local longest = 0
        for _, w in ipairs(p2) do longest = math.max(longest, #w.msg) end
        H.ok(longest <= 250, "every part fits: " .. longest)
        -- the member's own copy came from another officer whose log missed the first two bosses: the
        -- answer MERGES into it, it does not replace it
        local partial = { v = 2, i = 409, zone = "Molten Core", start = T0 + 2400, pulls = {} }
        for i = 5, #pulls do partial.pulls[#partial.pulls + 1] = pulls[i] end
        NS.Books().record = { nights = {}, gear = {} }
        S.Put("2026-10-16 409", partial, "Otherofficer")
        for _, w in ipairs(p2) do hear("Bigboss", w) end
        local got = S.Record().nights["2026-10-16 409"]
        H.ok(got and #got.pulls == 20 and got.kills == 10, "merged: all 20 pulls, all 10 kills", got and #got.pulls)
        H.eq(got and got.by, "Otherofficer", "under the copy that was already there")
        -- and now it holds the same raid: the next HAVE2 asks for nothing
        X.wanted = {}
        H.wire = {}
        hear("Bigboss", have2[1])
        drain()
        H.eq(#ours("WANT2"), 0, "holding the same raid: nothing asked")
        -- an officer in another time zone filed it a day later: still the same raid, not asked for
        NS.Books().record = { nights = {}, gear = {} }
        S.Put("2026-10-17 409", big, "Eastcoast")
        X.wanted = {}
        H.wire = {}
        hear("Bigboss", have2[1])
        drain()
        H.eq(#ours("WANT2"), 0, "the same raid under the next date: recognised, nothing asked")
        -- a member's NIGHT2 is not taken in
        NS.Books().record = { nights = {}, gear = {} }
        for _, w in ipairs(p2) do hear("Memberguy", w) end
        H.eq(S.Record().nights["2026-10-16 409"], nil, "a member's raid is not believed")
        NS.Books().record = mine
        X.wanted = {}
    end

    -- PUNCTUALITY, SHARED (Arn, 16 Oct: "share the punctuality with the other officers too")
    local Lg = NS.Login
    local S0 = 1793840400
    NS.Books().punctual = {
        kio = { [S0] = { late = false, d = -600 } }, bob = { [S0] = { late = true, d = 720 } }, zed = { [S0] = { noshow = true } },
    }
    local ptext = X.EncodePunct(S0)
    H.eq(ptext, "bob:l720;kio:o-600;zed:n", "a raid's record on the wire: short, sorted")
    local back = X.DecodePunct(ptext)
    H.ok(back.kio.d == -600 and back.kio.late == false and back.bob.late and back.zed.noshow, "and back")
    H.eq(X.DecodePunct("kio:x1"), nil, "garbage is refused")
    H.wire = {}
    X.Announce()
    drain()
    local ph = ours("PHAVE")
    H.ok(ph[1] and ph[1].msg:find(S0 .. ".3", 1, true), "an officer announces its punctuality: this raid, 3 people", ph[1] and ph[1].msg)
    -- an officer who saw fewer people asks, and gets the record merged into its own
    local keepBook = NS.Books().punctual
    NS.Books().punctual = { bob = { [S0] = { late = false, d = -60 } } }   -- this officer saw Bob online at the start
    X.punctWanted = {}
    H.wire = {}
    hear("Memberguy", ph[1])
    drain()
    H.eq(#ours("PWANT"), 0, "a member's PHAVE is not asked about")
    hear("Bigboss", ph[1])
    drain()
    H.eq(#ours("PWANT"), 1, "an officer's PHAVE with more people: asked for")
    local mineNow = NS.Books().punctual
    NS.Books().punctual = keepBook
    H.wire = {}
    X.handlers.PWANT("Memberguy", tostring(S0))
    drain()
    local pp = ours("PUNC")
    H.ok(#pp >= 1, "the officer answers with the record")
    NS.Books().punctual = mineNow
    for _, w in ipairs(pp) do hear("Bigboss", w) end
    local mb = NS.Books().punctual
    H.ok(mb.kio and mb.kio[S0].d == -600, "Kio's on-time arrives")
    H.ok(mb.zed and mb.zed[S0].noshow, "Zed's no-show arrives")
    H.ok(mb.bob[S0].late == false and mb.bob[S0].d == -60,
         "Bob stays on time: one officer saw him online at the start - the other's 'late' was a relog")
    -- the merge's order: on time, then late (the smaller), then no-show
    H.ok(Lg.Merge("zed", S0, { late = true, d = 300 }) and mb.zed[S0].late, "late beats no-show - he came")
    H.ok(Lg.Merge("zed", S0, { late = true, d = 120 }) and mb.zed[S0].d == 120, "of two lates, the smaller stands")
    H.ok(not Lg.Merge("zed", S0, { noshow = true }), "and a no-show cannot undo either")
    NS.Books().punctual = nil
    H.wire = {}

    -- gear: asked for by name, answered only when ours is newer
    H.wire = {}
    X.handlers.GWANT("Memberguy", "Alice", "2026-10-16")
    drain()
    H.eq(#ours("GEAR"), 0, "nothing newer than what they have: no answer")
    X.handlers.GWANT("Memberguy", "Alice", "")
    drain()
    local gparts = ours("GEAR")
    H.ok(#gparts >= 1 and #gparts <= 2, "their gear goes out in one or two parts: " .. #gparts)
    local had = mine.gear.Alice
    NS.Books().record = { nights = {}, gear = {} }
    for _, w in ipairs(gparts) do hear("Bigboss", w) end
    H.ok(S.Record().gear.Alice and deq(S.Record().gear.Alice.gear, had.gear), "and arrives whole")

    NS.Books().record = mine
    _G.GetNumGuildMembers, _G.GetGuildRosterInfo = realNum, realInfo
    lib._guildDirty = true
    X._ranksDirty = true
    H.wire = {}
end

--=============================================================================
-- THE RAIDER TERMINAL (16 Oct 2026). Arn: "type in a raider name, show all the gear they have ...
-- what their attendance is, how much they consume" and "we type in a boss name, it's like its own
-- company ticker".
--=============================================================================
H.section("the terminal: what a typed line asks for")
do
    local K = NS.K
    local cards = { Kumlust = {}, Kumlance = {}, Margo = {}, Alice = {} }
    local bosses = { ["Ragnaros"] = {}, ["Magmadar"] = {} }
    local function p(line) return { K.Parse(line, cards, bosses) } end
    H.ok(deq(p("kumlust"), { "raider", "Kumlust" }), "a bare name, any case")
    H.ok(deq(p("KUMLUST <RAIDER> GO"), { "raider", "Kumlust" }), "the Bloomberg way works too")
    H.ok(deq(p("RAGNAROS <BOSS> GO"), { "boss", "Ragnaros" }), "and for a boss")
    H.ok(deq(p("rag"), { "boss", "Ragnaros" }), "the start of a name, when only one starts so")
    H.ok(deq(p("margo"), { "raider", "Margo" }), "a name ending in 'go' is not a GO")
    H.ok(deq(p("bosses"), { "bosses" }) and deq(p("<raider> go"), { "raiders" }), "the lists by word")
    local kind, offer = K.Parse("kum", cards, bosses)
    H.eq(kind, nil, "two raiders start with kum: not a guess")
    H.ok(deq(offer, { "Kumlance", "Kumlust" }), "but both are offered", offer and table.concat(offer, ","))
    H.eq(K.Parse("ma <boss>", cards, bosses), "boss", "<boss> narrows to bosses: Magmadar, not Margo")
    H.eq(K.Clock(245000), "4:05", "a kill time reads m:ss")
    H.eq(K.Clock(0), "-", "no kill, no time")
    H.ok(math.abs(K.W / K.H - 1.43) < 0.01, "the window is the family's 1.43:1")
end

H.section("the terminal: the raider card and the boss ticker")
do
    local K = NS.K
    local saved = NS.Books().record
    local gear = {}
    for i = 1, 19 do gear[i] = { 1000 + i, 30, (i == 5) and 0 or 9, 0, {} } end
    gear[18] = { 0, 0, 0, 0, {} }
    NS.Books().record = {
        nights = {
            ["2026-10-09"] = { kills = 2, raiders = { Alice = raider(2, 3), Bob = raider(2, 3, 2) },
                               bosses = { ["Boss One"] = { pulls = 3, kills = 1, best = 250000, killers = { "Alice", "Bob" } } } },
            ["2026-10-16"] = { kills = 2, raiders = { Alice = raider(2, 2) },
                               bosses = { ["Boss One"] = { pulls = 1, kills = 1, best = 245000, killers = { "Alice" } } } },
        },
        gear = { Alice = { date = "2026-10-16", gear = gear } },
    }
    _G.GetItemInfo = function(id) if id == 1001 then return "Helm of Testing", nil, 4 end return nil end

    -- empty first: the window says what to do instead of showing blank tables
    local rec = NS.Books().record
    NS.Books().record = { nights = {}, gear = {} }
    K.page = nil
    local f = K.Show()
    H.ok(f and f:IsShown(), "the terminal opens")
    H.eq(K.page, "raiders", "it opens on the raiders")
    -- the guild is listed (Kumlust, no raids): the long hint would print THROUGH his row (Arn, 5 Nov
    -- screenshot) - so the panel keeps its rows and the status line says where nights come from
    H.ok(f.pages.raiders.grid.rows[2]:IsShown(), "the guild is listed with no nights")
    -- THE ROW POPS UNDER THE MOUSE (Arn, 6 Nov, the family rule): a stronger tint and a bright bar on the left - both
    -- on the HIGHLIGHT layer, which the client draws over the text, so the tint stays a tint (16 Oct: 0.8 washed the
    -- words out) and the bar does the popping
    do
        local row = f.pages.raiders.grid.rows[1]
        local tint, bar
        for _, t in ipairs(row._regions or {}) do
            if t._layer == "HIGHLIGHT" and t._color then
                if t._w == 2 then bar = t elseif t._all then tint = t end
            end
        end
        H.ok(tint and tint._color[4] >= 0.25 and tint._color[4] <= 0.35, "a row's hover tint: clear, still a tint",
             tint and tint._color[4])
        H.ok(bar and bar._color[4] == 1, "and a bright bar on its left edge")
    end
    H.ok(not f.pages.raiders.panel.hint:IsShown(), "so no hint over the rows")
    H.ok(f.pages.raiders.panel.hint:GetText():find("LOG", 1, true), "the hint, for an empty list, says where the nights come from")
    f.keys.raiders:Click()
    H.ok(f.status:GetText():find("IMPORT LOG", 1, true), "the status line says it instead", f.status:GetText())
    -- Arn, 16 Oct: clicking BOSSES on a fresh install did "nothing" - it must open its own page
    -- (inside the RAIDS tab since 23 Dec 2026: two words at the end of the BiS> line)
    f.keys.raids:Click()
    H.ok(f.subs[1]:IsShown() and f.subs[1].fs:GetText() == "NIGHTS" and f.subs[2].fs:GetText() == "BOSSES", "RAIDS holds NIGHTS and BOSSES")
    f.subs[2]:Click()
    H.eq(K.page, "bosses", "the BOSSES word opens the bosses, even empty")
    H.ok(f.pages.bosses:IsShown() and not f.pages.raiders:IsShown(), "and the page changes")
    H.ok(f.pages.bosses.panel.hint:IsShown(), "with its own why")
    NS.Books().record = rec

    f.keys.raiders:Click()
    H.eq(K.page, "raiders", "the RAIDERS tab")
    H.ok(not f.pages.raiders.panel.hint:IsShown(), "with nights, no hint")
    -- EVERY GUILD MEMBER IS LISTED (Arn, 18 Oct): the test guild is Kumlust alone, with no raids - so
    -- he heads the list, greyed, above Alice and Bob, who are pugs here
    local rows = f.pages.raiders.grid.rows
    -- the log's own columns (Core/Team.lua TM.MODES.own): star name rank raids last flask fe potion deaths gear loot
    local kum = rows[2]
    H.ok(rows[1].cells[2]:GetText():find("NO RAIDS YET", 1, true) and rows[1].key == nil, "a heading says who follows")
    H.eq(kum.key, "Kumlust", "a guild member with no raids is listed, above the pugs")
    H.eq(kum.cells[4]:GetText(), "-", "with nothing to count")
    H.ok(rows[3].cells[2]:GetText():find("NOT IN THE GUILD", 1, true), "then the pugs' heading")
    local row1 = rows[4]
    H.eq(row1.key, "Alice", "then Alice")
    H.eq(row1.cells[4]:GetText(), "2/2", "Alice made both nights")
    H.eq(rows[5].cells[4]:GetText(), "1/2", "Bob one of two")
    H.eq(row1.cells[6]:GetText(), "100%", "a flask on every night she came")
    H.ok(not rows[6]:IsShown(), "and no empty rows show")
    H.eq(row1.cells[10]:GetText(), "1 issue", "Alice's gear: one flag")
    H.eq(rows[5].cells[10]:GetText(), "-", "Bob has no gear on record: not 'ok' - nobody saw it")

    -- a member with no raids opens a page that says so (Arn: "just a generic message that this player
    -- has no raids logged with us")
    rows[2]:Click()
    H.eq(K.page, "raider", "clicking a member with no raids opens their page")
    H.eq(K.key, "Kumlust", "theirs")
    H.eq(f.pages.raider.attLine:GetText(), "no raids logged with us yet", "and it says they have no raids with us")
    f.keys.raiders:Click()

    H.wire = {}
    row1:Click()
    H.eq(K.page, "raider", "clicking a row opens the card")
    H.eq(K.key, "Alice", "Alice's")
    local rc = f.pages.raider
    H.eq(rc.gear.rows[1].cells[2]:GetText(), "Helm of Testing", "the armory names the item")
    H.eq(rc.gear.rows[2].cells[2]:GetText(), "item 1002", "or says its number until the client knows it")
    H.eq(rc.gear.rows[5].cells[4]:GetText(), "no enchant", "the unenchanted chest is flagged")
    H.eq(rc.gear.rows[18].cells[2]:GetText(), "-", "an empty slot is a dash")

    -- HOVER FOR THE ITEM, ENCHANT INCLUDED (Arn: "the tooltip come out, ideally with the enchant")
    local tipped
    _G.GameTooltip = { SetOwner = function() end, Show = function() end, Hide = function() tipped = "hidden" end,
                       SetHyperlink = function(_, l) tipped = l end }
    rc.gear.rows[2]:Fire("OnEnter")
    H.eq(tipped, "item:1002:9", "hovering the neck: the game's tooltip, with her enchant in it")
    rc.gear.rows[2]:Fire("OnLeave")
    H.eq(tipped, "hidden", "and it goes away")
    tipped = nil
    rc.gear.rows[18]:Fire("OnEnter")
    H.eq(tipped, nil, "an empty slot has no tooltip")
    local linked
    _G.ChatEdit_InsertLink = function(l) linked = l end
    _G.GetItemInfo = function(id)
        if id == 1001 then return "Helm of Testing", nil, 4 end
        if id == "item:1002:9" then return "Neck", "|cff1eff00|Hitem:1002:9|h[Neck]|h|r", 2 end
    end
    _G.IsShiftKeyDown = function() return false end
    rc.gear.rows[2]:Click()
    H.eq(linked, nil, "a plain click links nothing")
    _G.IsShiftKeyDown = function() return true end
    rc.gear.rows[2]:Click()
    H.ok(linked and linked:find("item:1002:9", 1, true), "shift-click puts the link in chat", linked)
    _G.GameTooltip, _G.ChatEdit_InsertLink, _G.IsShiftKeyDown = nil, nil, nil
    _G.GetItemInfo = function(id) if id == 1001 then return "Helm of Testing", nil, 4 end return nil end
    H.ok(rc.attLine:GetText():find("2 of 2 nights", 1, true), "attendance in words", rc.attLine:GetText())
    H.ok(rc.consLines[1]:GetText():find("2 of 2 pulls", 1, true), "her flask on the latest night", rc.consLines[1]:GetText())
    H.eq(rc.lootLines[1]:GetText(), "nothing awarded yet", "an empty ledger: says so (BiS Guild keeps it now)")
    for _ = 1, 3 do H.clock = H.clock + 2 H.RunTimers() end
    local asked = false
    for _, w in ipairs(H.wire) do if w.msg:find("|GLOG|GWANT|Alice|", 1, true) then asked = true end end
    H.ok(asked, "opening a card asks officers for newer gear")

    -- loot won, straight from BiS Loot's ledger
    -- the ledger is BiS Guild's own now (Core/Loot.lua, LibBiSLedger): two awards, one hers
    local LG = NS.Loot.Ledger()
    LG:Add("Kumlust", { kind = "award", who = "Alice", item = "1001", resp = "MS", raid = "MC", boss = "Boss One", t = 1700000000 })
    LG:Add("Kumlust", { kind = "award", who = "Bob", item = "1003", resp = "MS", raid = "MC", boss = "Boss One", t = 1700000100 })
    K.Go("alice")
    H.ok(rc.lootLines[1]:GetText():find("Helm of Testing", 1, true), "her loot from the ledger", rc.lootLines[1]:GetText())
    H.eq(rc.lootLines[2]:GetText(), "", "and only hers")
    LG:Reset()

    -- the boss ticker
    K.Go("BOSS ONE <BOSS> GO")
    H.eq(K.page, "boss", "a boss name opens its page")
    local bp = f.pages.boss
    H.ok(bp.statLines[1]:GetText():find("2", 1, true), "two kills", bp.statLines[1]:GetText())
    H.ok(bp.statLines[4]:GetText():find("4:05", 1, true), "the fastest", bp.statLines[4]:GetText())
    H.eq(bp.statLines[5]:GetText(), "first kill   2026-10-09", "the first kill")
    H.eq(bp.grid.rows[1].key, "Alice", "most kills first")
    H.eq(bp.grid.rows[1].cells[2]:GetText(), "2", "Alice was there for both")
    H.ok(f.tick:GetText():find("BOSS ONE DOWN 4:05", 1, true), "the ticker carries the newest night", f.tick:GetText())

    -- a miss says what it could have meant
    K.Go("bo")
    H.ok(f.status:GetText():find("did you mean", 1, true), "a near miss offers names", f.status:GetText())

    -- THE LISTS SCROLL (Arn's first real report: 34 raiders, 27 rows, everyone after Rollsy gone)
    local keep = NS.Books().record.nights["2026-10-09"].raiders
    for i = 1, 40 do keep[("Zed%02d"):format(i)] = raider(1, 1) end
    f.keys.raiders:Click()
    local grid, panel = f.pages.raiders.grid, f.pages.raiders.panel
    H.ok(panel.right:GetText():find("rows 1-25 of 45", 1, true), "the corner says which rows show", panel.right:GetText())
    panel = f.pages.raiders.tables.own                     -- the table takes the wheel
    panel:Fire("OnMouseWheel", -1)
    H.eq(grid.offset, 3, "the wheel moves three rows")
    for _ = 1, 20 do panel:Fire("OnMouseWheel", -1) end
    H.eq(grid.offset, 20, "and stops at the last row")
    H.eq(grid.rows[25].cells[2]:GetText(), "Zed40", "the last raider is reachable")
    for _ = 1, 20 do panel:Fire("OnMouseWheel", 1) end
    H.eq(grid.offset, 0, "and back to the top")
    for i = 1, 40 do keep[("Zed%02d"):format(i)] = nil end
    K.Paint()
    H.eq(f.pages.raiders.panel.right:GetText(), "0 raiders, 1 no raids, 2 pugs, 2 nights", "a list that fits says nothing about rows")

    -- STILL IN THE GUILD? (Arn: "the sheet had a check ... group the people that are pugs all the
    -- way in the bottom ... by class, all shaman alphabetical")
    do
        local nights = NS.Books().record.nights["2026-10-09"].raiders
        nights.Cara, nights.Dax, nights.Eve = raider(2, 3), raider(2, 3), raider(2, 3)
        local ROSTER = {
            { "Eve Surname", "Raider", "MAGE" }, { "Bob-Dreamscythe", "Officer", "WARRIOR" },
            { "Alice", "Raider", "MAGE" }, { "Dax", "Initiate", "SHAMAN" },
        }
        local realNum, realInfo, realColours = _G.GetNumGuildMembers, _G.GetGuildRosterInfo, _G.RAID_CLASS_COLORS
        _G.GetNumGuildMembers = function() return #ROSTER end
        _G.GetGuildRosterInfo = function(i)
            local r = ROSTER[i]
            if not r then return nil end
            return r[1], r[2], ({ Officer = 1, Raider = 2, Initiate = 3 })[r[2]] or 0, 60, r[3], "", "", "", false, 0, r[3]
        end
        _G.RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.78, b = 0.92 } }
        K._guildDirty = true
        local TM = NS.Team
        local function press(by) for _, b in ipairs(f.pages.raiders.sorts) do if b.by == by then b:Click() end end end
        --- the names on show, top to bottom, headings left out
        local function names()
            local o = {}
            for _, r in ipairs(f.pages.raiders.grid.rows) do if r:IsShown() and r.key then o[#o + 1] = r.key end end
            return table.concat(o, ",")
        end
        local function cell(who, col)
            for _, r in ipairs(f.pages.raiders.grid.rows) do if r.key == who then return r.cells[col]:GetText() end end
        end
        f.keys.raiders:Click()
        press("class")
        H.eq(names(), "Bob,Dax,Alice,Eve,Cara", "by class (warrior, shaman, mage), alphabetical inside, the pug last")
        H.eq(cell("Bob", 3), "Officer", "the guild rank, matched across a realm suffix")
        H.eq(cell("Eve", 3), "Raider", "and across a Forever surname")
        H.eq(cell("Cara", 3), "pug", "somebody not on the roster is a pug")
        H.ok(f.pages.raiders.panel.right:GetText():find("4 raiders, 1 pugs", 1, true), "the corner counts them",
             f.pages.raiders.panel.right:GetText())
        -- RAIDS sorts by attendance - the pug still at the bottom
        f.pages.raiders.grid.headButtons[4]:Click()
        H.eq(TM.by, "attend", "clicking RAIDS sorts by attendance")
        H.eq(names(), "Alice,Bob,Dax,Eve,Cara", "the most raids first, the pug stays last")
        -- RANK (Arn, 11 Dec): the guild's own rank order, the pug last
        f.pages.raiders.grid.headButtons[3]:Click()
        H.eq(TM.by, "rank", "clicking RANK sorts by the guild's ranks")
        H.eq(names(), "Bob,Alice,Eve,Dax,Cara", "officer, then the raiders, the initiate, the pug last")
        -- A STAR goes first in its group, is kept in the guild's book, and a second press takes it off
        for _, r in ipairs(f.pages.raiders.grid.rows) do if r.key == "Dax" then r.star:Click() break end end
        H.eq(names(), "Dax,Bob,Alice,Eve,Cara", "a starred raider leads the group")
        H.ok(NS.Books().stars.Dax == true, "and stays starred after a reload")
        for _, r in ipairs(f.pages.raiders.grid.rows) do if r.key == "Dax" then r.star:Click() break end end
        H.ok(NS.Books().stars.Dax == nil and names() == "Bob,Alice,Eve,Dax,Cara", "the star comes off again")
        -- "2+ raids": only whoever came that often
        f.pages.raiders.more:Click()
        f.pages.raiders.more:Click()
        H.eq(f.pages.raiders.minText:GetText(), "2+ raids", "the raids filter says what it does")
        H.eq(names(), "Alice", "only Alice came twice")
        f.pages.raiders.less:Click()
        f.pages.raiders.less:Click()
        f.pages.raiders.less:Click()
        H.eq(TM.minN, 0, "and back to everybody, no further")

        -- A ROSTER THAT IS NOT WHOLE CALLS NOBODY A PUG: they may only be offline
        _G.GetNumGuildMembers = function() return #ROSTER + 10 end
        K._guildDirty = true
        K.Paint()
        H.eq(cell("Cara", 3), "?", "missing from half a roster reads ?, not pug")
        TM.by = "attend"

        -- RUN REPORT (Arn, 19 Oct: "what our raid team looks like at the moment ... Druid: raiders by name
        -- and how many ... by looking at the last 2-4 logs who has been consistently raiding")
        _G.GetNumGuildMembers = function() return #ROSTER end
        ROSTER[#ROSTER + 1] = { "Zara Leafsong", "Initiate", "DRUID" }
        K._guildDirty = true
        local rep = K.Report(4)
        local byClass = {}
        for _, b in ipairs(rep.classes) do byClass[b.class] = b end
        H.eq(#rep.raids, math.min(4, #NS.S.Dates()), "the last raids on record, at most four")
        H.ok(byClass.SHAMAN and byClass.SHAMAN.raiding[1] and byClass.SHAMAN.raiding[1].name == "Dax",
             "Dax raided: under shaman")
        H.ok(byClass.DRUID and #byClass.DRUID.raiding == 0 and byClass.DRUID.roster[1].name == "Zara"
             and byClass.DRUID.roster[1].level == 60, "Zara has no raids: on the druid roster side, with her level")
        local cara
        for _, b in ipairs(rep.classes) do for _, x in ipairs(b.raiding) do if x.name == "Cara" then cara = { b.class, x.pug } end end end
        H.ok(cara and cara[1] == "?" and cara[2], "Cara is not in the guild: a pug, class unknown", cara and cara[1])
        local order = {}
        for _, b in ipairs(rep.classes) do order[#order + 1] = b.class end
        H.eq(order[1], "WARRIOR", "classes in the RAIDERS list's order, warrior first")
        H.eq(order[#order], "?", "and the unknown last")
        -- no raids yet (Arn: "right now nobody will come out since there are no raids out yet"): the
        -- roster is the whole team
        local none = K.Report(0)
        H.ok(#none.raids == 0 and none.raiding == 0 and none.roster == #ROSTER, "no raids: the roster is the team",
             none.roster)
        local rr = K.ReportRows(rep)
        H.ok(rr[#rr].total and rr[#rr].n == rep.raiding, "a total line closes it")
        -- the button
        f.pages.raiders.report:Click()
        H.eq(K.page, "report", "RUN REPORT opens the report")
        H.ok(f.pages.report.panel.right:GetText():find("the last", 1, true), "titled by the raids it read",
             f.pages.report.panel.right:GetText())
        K.Go("raiders")
        table.remove(ROSTER)

        nights.Cara, nights.Dax, nights.Eve = nil, nil, nil
        _G.GetNumGuildMembers, _G.GetGuildRosterInfo, _G.RAID_CLASS_COLORS = realNum, realInfo, realColours
        K._guildDirty = true
        K.Paint()
    end

    -- THE LOG TAB OPENS THE NOTEBOOK'S WINDOW, IN FRONT (Arn, 18 Oct: "in the logs we give them the
    -- link to go to the google code thing"; 16 Oct: "this windows kinda get overlapping")
    local pf = NS.U.BuildPaste()
    local raised = false
    pf.Raise = function() raised = true end
    pf:Hide()
    H.ok(f.keys.log == nil and f.keys.loot ~= nil, "no LOG tab since 11 Dec: LOOT took its place")
    f.pages.raiders.importLog:Click()
    H.ok(pf:IsShown() and raised, "RAIDERS' IMPORT LOG opens the paste window, raised over the terminal")
    H.ok(not (NS.U.frame and NS.U.frame:IsShown()), "not the PowerShell window - that one is the officers'")
    H.eq(pf.link:GetText(), NS.U.NOTEBOOK, "with the notebook's link in it")
    H.ok(NS.U.NOTEBOOK:find("^https://colab%.research%.google%.com/github/blankfer/BiSGuild/blob/main/") ~= nil,
         "on Google's Colab, from our GitHub, on main", NS.U.NOTEBOOK)
    -- a click selects it for Ctrl+C; a stray key cannot change it
    pf.link._scripts.OnMouseUp(pf.link)
    pf.link:SetText("oops")
    pf.link._scripts.OnTextChanged(pf.link, true)
    H.eq(pf.link:GetText(), NS.U.NOTEBOOK, "typing into the link box puts the link straight back")
    pf:Hide()
    pf.Raise = nil

    -- NO FUNCTION KEYS (Arn: "i have stuff keybound to those keys")
    local before = K.page
    f.cmd:Fire("OnKeyDown", "F2")
    H.eq(K.page, before, "F2 does nothing here - it is the raider's keybind")
    f.keys.raids:Click()
    H.eq(K.page, "raids", "the tab does it")
    f.cmd:SetText("alice")
    f.cmd:Fire("OnEnterPressed")
    H.eq(K.key, "Alice", "typing a name and Enter")
    H.eq(f.cmd:GetText(), "", "and the line clears for the next one")

    -- ESC: the line gives up the keyboard first, then each press walks back the way you came, and
    -- only a list closes the window (Arn: "so someone can spam esc to get back fast and close too")
    H.ok(f.cmd:HasFocus(), "the command line has the keyboard while open")
    f.cmd:Fire("OnEscapePressed")
    H.ok(not f.cmd:HasFocus(), "the first ESC hands the keyboard back")
    K.Go("bosses")
    f.pages.bosses.cards[1]:Click()                        -- BOSSES -> Boss One
    f.pages.boss.grid.rows[1]:Click()                      -- -> Alice, who killed it
    H.eq(K.key, "Alice", "boss page to a killer's card")
    H.ok(f.status:GetText():find("esc: back", 1, true), "a card says esc goes back")
    local function esc() f:Fire("OnKeyDown", "ESCAPE") end
    esc()
    H.ok(f:IsShown() and K.page == "boss" and K.key == "Boss One", "ESC: back to the boss she came from")
    esc()
    H.ok(f:IsShown() and K.page == "bosses", "ESC: back to the bosses list")
    esc()
    H.ok(not f:IsShown(), "ESC on a list closes the window")
    K.Show("alice")
    H.eq(K.page, "raider", "a card opened straight from /bisg alice")
    esc()
    H.ok(f:IsShown() and K.page == "raiders", "with nothing behind it, ESC goes to its list")
    esc()
    H.ok(not f:IsShown(), "and then closes")

    -- /bisg opens it; /bisg <name> opens a card
    _G.SlashCmdList.BISGUILD("")
    H.ok(f:IsShown(), "a bare /bisg opens the terminal")
    _G.SlashCmdList.BISGUILD("")
    H.ok(not f:IsShown(), "and closes it")
    _G.SlashCmdList.BISGUILD("bob")
    H.ok(f:IsShown() and K.key == "Bob", "/bisg bob opens Bob's card")
    K.Hide()

    _G.GetItemInfo = nil
    NS.Books().record = saved
end

H.section("ESC closes the logins window too (6 Nov: the family audit found it had none)")
do
    local lf = NS.Login and NS.Login.Build and NS.Login.Build()
    H.ok(lf and lf:GetScript("OnKeyDown") ~= nil, "BiSGuildLogins listens for Escape (ns.EscKeys, combat-safe)")
end

H.section("ESC in combat (Arn, 16 Oct: ADDON_ACTION_BLOCKED opening the terminal mid-fight)")
do
    local fighting = true
    _G.InCombatLockdown = function() return fighting end
    local f = CreateFrame("Frame")
    local escaped = 0
    local ok, err = pcall(NS.EscKeys, f, function() escaped = escaped + 1 end)
    H.ok(ok, "a window built in combat does not touch the protected call", err)
    H.ok(not f._keyboard, "and leaves the keyboard alone until the fight is over")
    ok, err = pcall(f._scripts.OnKeyDown, f, "ESCAPE")
    H.ok(ok and escaped == 1, "ESC in combat still steps back or closes", err)
    ok = pcall(f._scripts.OnKeyDown, f, "W")
    H.ok(ok, "any other key in combat: no protected call")
    fighting = false
    fire("PLAYER_REGEN_ENABLED")
    H.ok(f._keyboard and f._propagate, "out of combat: keyboard on, every key passing through to the game")
    f._scripts.OnKeyDown(f, "ESCAPE")
    H.eq(f._propagate, false, "ESC out of combat is kept from the game menu")
    H.RunTimers()
    H.eq(f._propagate, true, "and a moment later keys pass through again - the next one never vanishes")

    -- the real windows, opened mid-fight
    fighting = true
    local K = NS.K
    K.frame = nil
    ok, err = pcall(K.Show, "raiders")
    H.ok(ok and K.frame and K.frame:IsShown(), "the terminal opens mid-fight without a blocked action", err)
    ok, err = pcall(K.frame._scripts.OnKeyDown, K.frame, "ESCAPE")
    H.ok(ok and not K.frame:IsShown(), "and ESC closes it mid-fight", err)
    NS.U.frame = nil
    ok, err = pcall(NS.U.Show)
    H.ok(ok, "the log window too", err)
    NS.U.Hide()
    fighting = false
    fire("PLAYER_REGEN_ENABLED")
    _G.InCombatLockdown = nil
end

--=============================================================================
-- INVITES (16 Oct 2026). Arn: "it'll plug into or use its own invite to raid module like BiS Tools",
-- "someone can import a code to build a roster and one click invites them", and then: "I like
-- OpenMap, that opens its stuff via API ... if installed it can API-call it", "bisg can do its own
-- thing if no BiS Tools".
--=============================================================================
H.section("invites: a pasted roster, BiS Tools' API when it is here, our own when not")
do
    local I, K = NS.Inv, NS.K
    local ROSTER = {
        { "Bob", "Raider", "WARRIOR", true }, { "Kio Alpha", "Raider", "MAGE", true },
        { "Cara", "Raider", "MAGE", false }, { "Kumlust", "Officer", "SHAMAN", true },
    }
    local realNum, realInfo = _G.GetNumGuildMembers, _G.GetGuildRosterInfo
    _G.GetNumGuildMembers = function() return #ROSTER end
    _G.GetGuildRosterInfo = function(i)
        local r = ROSTER[i]
        if r then return r[1], r[2], 1, 30, r[3], "Orgrimmar", "", "", r[4], 0, r[3] end
    end
    K._guildDirty = true

    -- A DISCORD ROSTER IN ANY SHAPE: headers, roles, classes, numbering, a whole Forever name
    local pasted = "Molten Core - Tuesday 8pm\nTanks: Bob (Warrior)\nHealers: kio alpha, Cara\nDPS\n1. Darthsidiouz - Mage\n"
    local rows = I.Read(pasted)
    local byName = {}
    for _, r in ipairs(rows) do byName[r.typed] = r end
    H.ok(byName.Bob and byName.Bob.member, "Bob found in the guild, his class word ignored")
    H.ok(byName["Kio Alpha"] and byName["Kio Alpha"].member, "'kio alpha' finds Forever's whole name, any case")
    H.ok(byName.Cara and byName.Cara.member, "Cara on a comma line")
    H.ok(byName.Darthsidiouz and not byName.Darthsidiouz.member, "Darthsidiouz is not in the guild - listed, not guessed")
    H.ok(not byName.Tanks and not byName.Healers and not byName.DPS and not byName.Mage, "role and class words are not people")
    local here = I.Here()
    H.eq(I.Status(byName.Cara, here), "offline", "Cara is offline")
    H.eq(I.Status(byName.Darthsidiouz, here), "not in guild", "and the stranger says so")

    -- the ROSTER page: paste, READ IT, the list and its button
    local f = K.Show("roster")
    local rp = f.pages.roster
    H.eq(K.page, "roster", "the ROSTER tab")
    -- a click anywhere in the dark paste area gives the box the keyboard (Arn: "I can't paste")
    rp.box:ClearFocus()
    rp.scroll:Fire("OnMouseDown", "LeftButton")
    H.ok(rp.box:HasFocus(), "clicking the paste area puts the cursor in the box")
    H.eq(rp.scroll._child, rp.box, "and the box scrolls inside it")
    -- PASTE: the cursor in an empty box, and a paste reads itself (Arn: "a get-from-clipboard button")
    rp.box:SetText("old stuff")
    rp.box:ClearFocus()
    rp.pasteBtn:Click()
    H.ok(rp.box:HasFocus() and rp.box:GetText() == "", "PASTE empties the box and gives it the cursor")
    H.ok(f.status:GetText():find("Ctrl+V", 1, true), "and says to press Ctrl+V")
    rp.box._text = pasted
    rp.box:Fire("OnTextChanged", true)
    H.RunTimers()
    H.eq(NS.Books().roster, pasted, "a paste reads itself - no READ IT needed")
    rp.box:ClearFocus()
    rp.box:SetText(pasted)
    rp.read:Click()
    H.eq(NS.Books().roster, pasted, "READ IT keeps the paste across a reload")
    H.eq(rp.send.fs:GetText(), "INVITE 2 ONLINE", "two of them online and not you")

    -- THE GREYED HINT (Arn: "a greyed out button <needs BiS Tools> ... only if it makes sense")
    _G.BiSToolsAPI = nil
    K.Paint()
    H.ok(rp.toolsHint:IsShown() and rp.toolsHint.fs:GetText():find("needs BiS Tools", 1, true),
         "no BiS Tools, a roster to review: the dim 'confirm list - needs BiS Tools' beside INVITE")
    local tiplines = {}
    _G.GameTooltip = { SetOwner = function() end, Show = function() end, Hide = function() end,
                       AddLine = function(_, s) tiplines[#tiplines + 1] = s end }
    rp.toolsHint:Fire("OnEnter")
    H.ok(tiplines[2] and tiplines[2]:find("work without it", 1, true), "its tooltip says what BiS Tools adds - and that ours works without it")
    _G.GameTooltip = nil
    _G.BiSToolsAPI = { major = 1, version = 1, PartyReady = function() return true end }
    K.Paint()
    H.ok(not rp.toolsHint:IsShown(), "BiS Tools here: no hint")
    _G.BiSToolsAPI = nil
    K.Paint()

    -- WITHOUT BiS Tools: the second click sends, one invite at a time, whole names
    local invited = {}
    local keepPI = _G.C_PartyInfo
    _G.C_PartyInfo = { InviteUnit = function(n) invited[#invited + 1] = n end, ConvertToRaid = function() end }
    _G.BiSToolsAPI = nil
    rp.send:Click()
    H.eq(#invited, 0, "the first click only asks")
    H.ok(f.status:GetText():find("click again", 1, true), "and says how to send", f.status:GetText())
    rp.send:Click()
    for _ = 1, 5 do H.RunTimers() end
    table.sort(invited)
    H.ok(deq(invited, { "Bob", "Kio Alpha" }), "the second click invites who is online - never the stranger, never Cara",
         table.concat(invited, ","))
    H.clock = H.clock + 60
    invited = {}
    rp.send:Click()
    H.eq(#invited, 0, "minutes later, a click asks again")
    H.clock = H.clock + 60
    I.armed = nil

    -- WITH BiS Tools: its API takes the list (its confirm list, its show, its refusals in red)
    local got
    _G.BiSToolsAPI = { major = 1, version = 1, PartyReady = function() return true end,
                       InviteList = function(label, people) got = { label = label, people = people } return #people end,
                       InviteOne = function(n) got = { one = n } return 1 end }
    rp.send:Click()
    H.ok(got and got.label == "on the pasted roster" and #got.people == 2, "BiS Tools installed: its API gets the list")
    H.eq(got and got.people[1].classFile ~= nil and true, true, "with each class, for its sort")
    H.eq(#invited, 0, "and BiS Guild sends nothing itself")
    _G.BiSToolsAPI.PartyReady = function() return false end
    rp.send:Click()
    H.ok(f.status:GetText():find("click again", 1, true), "its party tool off: BiS Guild does its own thing")
    I.armed = nil

    -- a raider's card: INVITE, at once, by the whole name
    _G.BiSToolsAPI = nil
    invited = {}
    NS.Books().record.nights["2026-10-09"].raiders.Kio = raider(2, 3)
    K.Go("kio <raider>")
    f.pages.raider.invite:Click()
    H.ok(deq(invited, { "Kio Alpha" }), "INVITE on Kio's card invites 'Kio Alpha' - the name an invite needs",
         table.concat(invited, ","))

    -- RAIDERS: INVITE ONLINE is everyone on the record who is online
    local online = {}
    for _, m in ipairs(I.OnlineRaiders()) do online[#online + 1] = m.name end
    H.ok(deq(online, { "Bob", "Kio Alpha" }), "raiders on the record and online: Bob, Kio", table.concat(online, ","))

    -- INVITE ONLINE SAYS WHO IT LEFT OUT (Arn: "it only invited Shwed, it ignored Ari and Mare")
    NS.Books().record.nights["2026-10-09"].raiders.Cara = raider(2, 3)
    invited = {}
    I.InviteOnline()
    I.InviteOnline()
    for _ = 1, 5 do H.RunTimers() end
    H.ok(f.status:GetText():find("offline, not invited: Cara", 1, true), "Cara, offline, is named - not silently skipped",
         f.status:GetText())
    NS.Books().record.nights["2026-10-09"].raiders.Cara = nil
    H.clock = H.clock + 60
    I.armed = nil

    -- RAID-HELPER'S EXPORT (Arn: "raid helper only does json"; two real exports pasted 16 Oct):
    -- sign-ups only, Discord nicknames, absences, one person signed for several specs
    local json = '{"date":"06-10-2026","signUps":['
        .. '{"cClassName":"Absence","className":"Absence","name":"Cara","id":1,"position":8,"status":"primary"},'
        .. '{"cClassName":"Mage","className":"Mage","specName":"Arcane","name":"Bloodbow/Kio","roleName":"Ranged","position":2},'
        .. '{"className":"Melee","specName":"Fury","name":"bob09","roleName":"Dps","position":3,"note":"Don\\u2019t know yet"},'
        .. '{"className":"Healer","specName":"Holy","name":"bob09","roleName":"Healers","position":4},'
        .. '{"className":"Tentative","specName":"Holy","name":"Figs","position":5}'
        .. '],"classes":[{"specs":[{"cName":"Protection","name":"Protection","roleName":"Tanks"}],"name":"Tank"}],'
        .. '"displayTitle":"Illidan did nothing wrong","time":"20:00","channelName":"tuesday-raid-sign-up"}'
    local hr = I.Read(json)
    local by = {}
    for _, r in ipairs(hr) do by[r.typed] = r end
    H.eq(#hr, 4, "four people: the class tables after the sign-ups are not people")
    H.ok(by["Kio Alpha"] and by["Kio Alpha"].member, "'Bloodbow/Kio' - a Discord main/alt - finds Kio Alpha")
    H.ok(by.Bob and by.Bob.signed == "Fury, Holy", "'bob09' is Bob, both his sign-ups on one row", by.Bob and by.Bob.signed)
    H.eq(I.Status(by.Cara, I.Here()), "absent", "Cara signed Absence: absent, never invited")
    H.ok(by.Figs and not by.Figs.member and by.Figs.standing == "tentative", "Figs: tentative, not in the guild")
    H.eq(I.event and I.event.title, "Illidan did nothing wrong", "the event's title for the header")
    local rp2 = f.pages.roster
    K.Go("roster")
    rp2.box:SetText(json)
    rp2.read:Click()
    H.ok(rp2.paste.right:GetText():find("Illidan did nothing wrong", 1, true), "shown over the paste")
    H.eq(rp2.send.fs:GetText(), "INVITE 2 ONLINE", "Kio and Bob online; Cara absent; Figs a stranger")
    local order = {}
    for i = 1, 4 do order[i] = rp2.grid.rows[i].cells[4]:GetText() end
    H.ok(deq(order, { "online", "online", "absent", "not in guild" }),
         "who can be invited first, the absent next, strangers last", table.concat(order, ","))
    NS.Books().roster = nil

    -- NICKNAMES NEARLY THE NAME (Arn, 15 Dec: "the discord names got imported instead of the in game name")
    ROSTER[#ROSTER + 1] = { "Forge Hammer", "Raider", "PALADIN", true }
    ROSTER[#ROSTER + 1] = { "Kiiz Cristo", "Raider", "WARLOCK", true }
    ROSTER[#ROSTER + 1] = { "Marenar Vl", "Raider", "PALADIN", true }
    ROSTER[#ROSTER + 1] = { "Babe Dole", "Raider", "MAGE", true }
    ROSTER[#ROSTER + 1] = { "Mor Gan", "Raider", "MAGE", true }
    ROSTER[#ROSTER + 1] = { "Morr Gan", "Raider", "MAGE", true }
    K._guildDirty = true
    local nick = '{"signUps":['
        .. '{"className":"Paladin","specName":"Holy","name":"forgehammer","position":1},'
        .. '{"className":"Warlock","specName":"Affliction","name":"Kiiiiiiz","position":2},'
        .. '{"className":"Paladin","specName":"Retribution","name":"Marenarr","position":3},'
        .. '{"className":"Mage","specName":"Arcane","name":"Bobdole","position":4},'
        .. '{"className":"Mage","specName":"Fire","name":"morgann","position":5},'
        .. '{"className":"Mage","specName":"Frost","name":"Mistwarden","position":6}],"displayTitle":"Nick night"}'
    local function typedOf(rows) local t = {} for _, r in ipairs(rows) do t[#t + 1] = r.typed .. (r.member and "" or "?") end
        return table.concat(t, ",") end
    local got = typedOf(I.Read(nick))
    H.eq(got, "Forge Hammer,Kiiz Cristo,Marenar Vl,Bobdole?,morgann?,Mistwarden?",
         "forgehammer, Kiiiiiiz, Marenarr found; Bobdole a stranger; morgann folds to TWO members: no guess")
    _G.SlashCmdList.BISGUILD("link Bobdole = Babe Dole")
    _G.SlashCmdList.BISGUILD("link Mistwarden = Nobody Here")
    I._readText = nil
    got = typedOf(I.Read(nick))
    H.ok(got:find("Babe Dole,", 1, true) and got:find("Mistwarden?", 1, true),
         "/bisg link Bobdole = Babe Dole: kept in the guild's book; a link to a non-member refused", got)
    H.eq(NS.Books().links.bobdole, "Babe Dole", "the link is the guild's, by the folded nickname")
    _G.SlashCmdList.BISGUILD("link bobdole =")
    I._readText = nil
    H.ok(typedOf(I.Read(nick)):find("Bobdole?", 1, true), "/bisg link bobdole = forgets it")

    -- RIGHT-CLICK TO LINK (Arn, 15 Dec: "let me right click the roster and I can click someone in the guild")
    local made
    local function Node(label)
        local n = { label = label, kids = {} }
        function n:CreateTitle(t) self.title = t end
        function n:CreateDivider() end
        function n:CreateButton(t, fn) local k = Node(t) k.fn = fn self.kids[#self.kids + 1] = k return k end
        return n
    end
    _G.MenuUtil = { CreateContextMenu = function(owner, gen) made = Node("root") gen(owner, made) return {} end }
    NS.Books().roster = nick
    I._readText = nil
    K.Go("roster")
    local rgrid = f.pages.roster.grid
    local function rowOf(text)
        for _, row in ipairs(rgrid.rows) do if row.cells[1]:GetText() == text then return row end end
    end
    local brow = rowOf("Bobdole")
    H.ok(brow and brow.menu, "a nickname's row has the link menu")
    H.ok(f.pages.roster.list.right:GetText():find("right-click to link", 1, true), "the header says so")
    brow:GetScript("OnClick")(brow, "RightButton")
    H.ok(made and made.title == "Bobdole is..." and made.kids[1].label == "Mage",
         "the menu: the guild by class, the class Bobdole signed up as (Mage) first", made and made.kids[1].label)
    local pick
    for _, k in ipairs(made.kids[1].kids) do if k.label == "Babe Dole" then pick = k end end
    H.ok(pick, "Babe Dole is under Mage")
    pick.fn()
    H.eq(NS.Books().links.bobdole, "Babe Dole", "one click links Bobdole to Babe Dole, kept")
    H.ok(rowOf("Babe Dole") and not rowOf("Bobdole"), "and the ROSTER repaints with Babe Dole")
    local drow = rowOf("Babe Dole")
    drow:GetScript("OnClick")(drow, "RightButton")
    H.ok(made.title == "Bobdole = Babe Dole" and made.kids[1].label == "Player menu" and made.kids[2].label == "Not linked",
         "a linked row: the player menu, and 'Not linked'", made.title)
    made.kids[2].fn()
    H.ok(NS.Books().links.bobdole == nil and rowOf("Bobdole"), "'Not linked' undoes it")
    _G.MenuUtil = nil
    brow = rowOf("Bobdole")
    H.ok(I.LinkMenu(brow, { nick = "Bobdole" }) == false, "no MenuUtil: the /bisg link line instead, nothing breaks")
    NS.Books().roster = nil
    for _ = 1, 6 do table.remove(ROSTER) end
    K._guildDirty = true
    I._readText = nil

    -- the same JSON pasted into the BiS> line (where the cursor sits when the terminal opens)
    f.cmd:SetText(json)
    f.cmd:Fire("OnEnterPressed")
    H.ok(K.page == "roster" and NS.Books().roster == json, "a roster in the BiS> line goes to ROSTER, not 'no raider called {'")
    NS.Books().roster = nil

    -- RIGHT-CLICK A RAIDER: the game's player menu (Arn: "can we right click and pull up the blizz menu?")
    local menu
    _G.UnitPopup_OpenMenu = function(which, ctx) menu = { which = which, name = ctx.name, chat = ctx.chatTarget } end
    NS.Books().record.nights["2026-10-09"].raiders.Kio = raider(2, 3)
    K.Go("raiders")
    local kioRow
    for _, row in ipairs(f.pages.raiders.grid.rows) do if row.key == "Kio" then kioRow = row end end
    kioRow:Click("RightButton")
    H.ok(menu and menu.which == "FRIEND" and menu.name == "Kio Alpha" and menu.chat == "Kio Alpha",
         "the player menu, by Forever's whole name - never the guild menu", menu and (menu.which .. " " .. menu.name))
    H.eq(K.page, "raiders", "and the right-click does not open the card")
    kioRow:Click("LeftButton")
    H.eq(K.key, "Kio", "a left-click still does")

    -- INSIDE AN INSTANCE THE GAME'S MENU BREAKS (7 Nov sweep): opened from our code it measures frames whose
    -- rects are secret there (FrameUtil), and the game's own menu stops working. So only where IsInInstance()
    -- reads a plain false; anywhere else (true, secret, or the call failing) one line says why, and nothing opens.
    -- The client answers IsInInstance with a SECRET boolean in places - the mock does too.
    local keepII, keepSV, keepFF = _G.IsInInstance, rawget(_G, "issecretvalue"), rawget(_G, "FriendsFrame_ShowDropdown")
    local SECRET = setmetatable({}, { __eq = function() error("attempt to compare a secret boolean value", 2) end })
    _G.issecretvalue = function(v) return rawequal(v, SECRET) end
    local ffOpened
    _G.FriendsFrame_ShowDropdown = function() ffOpened = true end
    for _, case in ipairs({ { "in a dungeon", function() return true, "party" end },
                            { "a secret answer", function() return SECRET, "party" end },
                            { "the call failing", function() error("no") end } }) do
        menu, ffOpened = nil, nil
        _G.IsInInstance = case[2]
        local before = #said
        kioRow:Click("RightButton")
        H.ok(menu == nil and ffOpened == nil, case[1] .. ": the game's player menu is NOT opened")
        local line = table.concat(said, "\n", before + 1, #said)
        H.ok(#said == before + 1 and line:find("instance", 1, true), case[1] .. ": one line says why", line)
    end
    _G.IsInInstance = function() return false, "none" end
    menu = nil
    kioRow:Click("RightButton")
    H.ok(menu and menu.name == "Kio Alpha", "out in the world (a plain false): the menu opens as before")
    _G.IsInInstance, _G.issecretvalue, _G.FriendsFrame_ShowDropdown = keepII, keepSV, keepFF
    _G.UnitPopup_OpenMenu = nil
    NS.Books().record.nights["2026-10-09"].raiders.Kio = nil

    -- not the leader: nothing goes, and it says why
    H.inRaid, H.raid = true, { { name = "Kumlust" }, { name = "Zed" } }
    _G.UnitIsGroupLeader = function() return false end
    invited = {}
    I.Send((I.OnlineRaiders()), "raiders on the record")
    I.Send((I.OnlineRaiders()), "raiders on the record")
    H.ok(#invited == 0 and f.status:GetText():find("only the leader", 1, true), "only the leader invites", f.status:GetText())
    H.inRaid, H.raid, _G.UnitIsGroupLeader = false, { { name = "Kumlust" } }, nil

    NS.Books().record.nights["2026-10-09"].raiders.Kio = nil
    NS.Books().roster = nil
    _G.C_PartyInfo = keepPI
    _G.GetNumGuildMembers, _G.GetGuildRosterInfo = realNum, realInfo
    K._guildDirty = true
    K.Hide()
end

-- MORE THAN A PARTY HOLDS BECOMES A RAID (Arn, 21 Oct: "auto turn the party into raid when more than 5
-- people in the party or if the invited people will be more than 5"). THE CLIENT'S RULES: a party, or you
-- alone, holds five counting the invites out - the sixth is refused "party is full", no Lua error; a raid
-- is made only from a party. The kit's timers run at once whatever their delay, so this test keeps its
-- own clock that honours them.
do
    local I = NS.Inv
    local keep = { PI = _G.C_PartyInfo, IG = _G.IsInGroup, IR = _G.IsInRaid, N = _G.GetNumGroupMembers,
                   UN = _G.UnitName, Lead = _G.UnitIsGroupLeader, T = _G.C_Timer, clock = H.clock }
    local party, raid = { "Kumlust" }, false                    -- you first
    local out, full, made = {}, {}, 0
    _G.C_PartyInfo = {
        InviteUnit = function(n)
            if not raid and #party + #out >= 5 then full[#full + 1] = n return end
            out[#out + 1] = n
        end,
        ConvertToRaid = function() made = made + 1 if #party > 1 then raid = true end end,
    }
    _G.IsInGroup = function() return #party > 1 end
    _G.IsInRaid = function() return raid end
    _G.GetNumGroupMembers = function() return #party > 1 and #party or 0 end
    _G.UnitName = function(u)
        if u == "player" then return "Kumlust" end
        local i = tonumber(tostring(u):match("^party(%d+)$") or tostring(u):match("^raid(%d+)$") or "")
        if not i then return nil end
        return raid and party[i] or party[i + 1]
    end
    _G.UnitIsGroupLeader = function() return true end
    local due = {}
    _G.C_Timer = { After = function(d, fn) due[#due + 1] = { at = H.clock + d, fn = fn } end }
    local function run(dt)                          -- in small steps: a timer may set the next one
        local stop = H.clock + dt
        while H.clock < stop do
            H.clock = math.min(stop, H.clock + 0.05)
            for i = #due, 1, -1 do
                if due[i] and due[i].at <= H.clock then local t = table.remove(due, i) t.fn() end
            end
        end
    end
    local function join(n)                          -- an invite accepted: out of `out`, into the party
        for i, o in ipairs(out) do if o == n then table.remove(out, i) end end
        party[#party + 1] = (n:match("^(%S+)"))     -- Forever names a group member by first name
        fire("GROUP_ROSTER_UPDATE")
    end
    I.out, I.held, I.queue, I._armed = {}, nil, {}, false

    I.Queue({ "Ari", "Mare", "Shwed", "Kio Alpha", "Bob" })
    run(5)
    H.ok(#out == 4 and #full == 0 and I.held and I.held.names[1] == "Bob",
         "alone with five to ask: four go out, Bob WAITS - the game would refuse him (party full)", #out .. " out, " .. #full .. " refused")
    H.eq(made, 0, "no raid yet: alone there is no party to make one of")
    join("Ari")
    H.ok(made == 1 and raid, "Ari joins: the party becomes a raid by itself", made)
    fire("GROUP_ROSTER_UPDATE")                     -- the raid's own roster change
    run(5)
    H.ok(I.held == nil and out[#out] == "Bob" and #full == 0, "the raid is here: Bob is asked, nothing refused", table.concat(out, ","))

    -- ONE AT A TIME (the raid-night pop-up, each raider as they log in): three of you, two out
    party, raid, out, full, made, I.out, I.queue = { "Kumlust", "Tobi", "Kio" }, false, {}, {}, 0, {}, {}
    I.Queue({ "Ari" }) run(1)
    I.Queue({ "Mare" }) run(1)
    H.ok(#out == 2 and made == 0 and I.held == nil, "three of you, two asked: five, still a party", #out)
    I.Queue({ "Shwed" }) run(1)
    H.ok(made == 1 and I.held and I.held.names[1] == "Shwed" and #full == 0,
         "the next would be the sixth: the party becomes a raid, Shwed waits instead of being refused", #full)
    fire("GROUP_ROSTER_UPDATE") run(1)
    H.ok(I.held == nil and out[3] == "Shwed", "the raid made: Shwed is asked", table.concat(out, ","))

    -- a joined player stops counting as out, by first name or whole
    party, raid, out, full, made, I.out, I.queue = { "Kumlust" }, false, {}, {}, 0, {}, {}
    I.Queue({ "Kio Alpha", "Bob" }) run(1)
    H.eq(I.Out(), 2, "alone, two asked: two out")
    join("Kio Alpha")
    H.eq(I.Out(), 1, "Kio joins (the client calls him Kio): one out")
    H.clock = H.clock + I.OUT_FOR + 1
    H.eq(I.Out(), 0, "a minute unanswered: Bob no longer counts")

    -- nobody ever joins: the waiting ones are dropped and said, never sent on some later group
    party, raid, out, full, made, I.out, I.queue = { "Kumlust" }, false, {}, {}, 0, {}, {}
    I.Queue({ "A1", "B1", "C1", "D1", "E1", "F1" }) run(5)
    H.ok(I.held and #I.held.names == 2, "alone with six: two wait", I.held and #I.held.names)
    run(I.HOLD_FOR + 1)
    H.ok(I.held == nil, "two minutes and nobody joined: dropped")
    -- LEAN: the watcher is one look at I.held - a roster change with nobody waiting asks the game nothing
    local Cost = dofile("../_bisdev/dev/cost.lua")
    local n, by = Cost.Count(function() I.events._scripts.OnEvent(I.events, "GROUP_ROSTER_UPDATE") end)
    H.ok(n == 0, "cost: a roster change, nobody waiting = 0 calls", Cost.Top and Cost.Top(by, 3))

    I.out, I.held, I.queue, I._armed = {}, nil, {}, false
    _G.C_PartyInfo, _G.IsInGroup, _G.IsInRaid, _G.GetNumGroupMembers = keep.PI, keep.IG, keep.IR, keep.N
    _G.UnitName, _G.UnitIsGroupLeader, _G.C_Timer = keep.UN, keep.Lead, keep.T
end

--=============================================================================
-- "X JUST LOGGED IN - INVITE?" (16 Oct 2026). Arn: "if the addons can see if someone logged in and
-- they are on the roster, makes the invite button pulse or a window pop up". And: "does the json say
-- what time the raid is supposed to start?" - it does, and the pop-up keeps to raid time.
--=============================================================================
H.section("logins: somebody on the roster comes online")
do
    local L, I, K = NS.Login, NS.Inv, NS.K
    local ROSTER = {
        { "Bob", "WARRIOR", false }, { "Kio Alpha", "MAGE", false }, { "Cara", "MAGE", false }, { "Zed", "ROGUE", false },
    }
    local realNum, realInfo, realPI = _G.GetNumGuildMembers, _G.GetGuildRosterInfo, _G.C_PartyInfo
    _G.GetNumGuildMembers = function() return #ROSTER end
    _G.GetGuildRosterInfo = function(i)
        local r = ROSTER[i]
        if r then return r[1], "Raider", 1, 30, r[2], "Orgrimmar", "", "", r[3], 0, r[2] end
    end
    local invited = {}
    _G.C_PartyInfo = { InviteUnit = function(n) invited[#invited + 1] = n end, ConvertToRaid = function() end }
    _G.ERR_FRIEND_ONLINE_SS = "|Hplayer:%s|h[%s]|h has come online."
    K._guildDirty = true
    L.waiting, L.told, L.lastOnline = {}, {}, nil
    local start = clock + 3600                                   -- raid in an hour
    NS.Books().roster = '{"date":"16-10-2026","signUps":['
        .. '{"className":"Mage","specName":"Arcane","name":"Bloodbow/Kio","position":1},'
        .. '{"className":"Warrior","specName":"Fury","name":"bob09","position":2},'
        .. '{"className":"Absence","name":"Cara","position":3}'
        .. '],"displayTitle":"Raid night","time":"20:00","startTime":' .. start .. '}'
    local function online(name) fire("CHAT_MSG_SYSTEM", ("|Hplayer:%s-Realm|h[%s]|h has come online."):format(name, name)) end

    -- a new install starts with the pop-up off (Forever 1.0): a roster and raid time arm nothing
    H.ok(_G.BiSGuildDB.logins == false and not L.Armed(), "a new install: the login pop-up starts off, never armed")
    online("Kio Alpha")
    H.eq(#L.waiting, 0, "and a login on the roster pops nothing up")
    L.told = {}
    _G.SlashCmdList.BISGUILD("logins on")
    H.ok(L.Armed(), "a roster pasted, raid in an hour, on my own: armed")
    online("Kio Alpha")
    H.eq(#L.waiting, 1, "Kio logs in: on the roster, so he waits for an invite")
    H.ok(L.frame and L.frame:IsShown(), "the window pops up")
    H.ok(L.frame.rows[1].name:GetText():find("Kio Alpha", 1, true) and L.frame.rows[1].name:GetText():find("Arcane", 1, true),
         "named, with what he signed", L.frame.rows[1].name:GetText())
    online("Kio Alpha")
    H.eq(#L.waiting, 1, "the same login twice is one row")
    online("Cara")
    H.eq(#L.waiting, 1, "Cara signed Absence: not offered")
    online("Zed")
    H.eq(#L.waiting, 1, "Zed is not on the roster: not offered")
    online("Bob")
    H.eq(#L.waiting, 2, "Bob joins the same window")
    H.eq(L.frame.all.fs:GetText(), "Invite all (2)", "Invite all says how many")
    H.ok(math.abs(L.W / L.H - 1.43) < 0.01, "the family's 1.43:1")

    -- the terminal's invite buttons pulse while somebody waits
    local f = K.Show("raiders")
    H.clock = H.clock + 0.3
    f._scripts.OnUpdate(f, 0.016)
    H.ok(f.pages.raiders.invite._alpha and f.pages.raiders.invite._alpha < 1 or (f.pages.raiders.invite.alpha or 1) < 1,
         "INVITE ONLINE pulses while someone waits")

    -- Invite on one row: he is invited by his whole name and leaves the window
    L.frame.rows[1].invite:Click()
    for _ = 1, 3 do H.RunTimers() end
    H.ok(invited[1] == "Kio Alpha" and #L.waiting == 1, "Invite: Kio Alpha invited, one left", table.concat(invited, ","))
    L.frame.later:Click()
    H.ok(#L.waiting == 0 and not L.frame:IsShown(), "Not now: the window goes")
    f._scripts.OnUpdate(f, 0.016)
    H.eq(f.pages.raiders.invite._alpha or f.pages.raiders.invite.alpha or 1, 1, "and the pulse stops, the button solid again")
    K.Hide()

    -- RAID TIME ONLY: five hours after the start, the same roster is quiet
    L.told = {}
    local keepClock = clock
    clock = start + 5 * 3600
    H.ok(not L.Armed(), "five hours after the start: not armed")
    online("Kio Alpha")
    H.eq(#L.waiting, 0, "and no pop-up")
    clock = keepClock

    -- THE ROSTER AS BACKUP (the login chat line can be switched off): baseline, then Bob turns online
    L.told, L.lastOnline = {}, nil
    fire("GUILD_ROSTER_UPDATE")
    H.eq(#L.waiting, 0, "the first roster look only takes the baseline - nobody 'just' logged in")
    ROSTER[1][3] = true
    fire("GUILD_ROSTER_UPDATE")
    H.ok(#L.waiting == 1 and L.waiting[1].name == "Bob", "Bob turned online in the roster: offered")
    L.waiting = {}
    if L.frame then L.frame:Hide() end

    -- not the leader of the group you are in: quiet
    H.inRaid, H.raid = true, { { name = "Kumlust" }, { name = "Zed" } }
    _G.UnitIsGroupLeader = function() return false end
    L.told = {}
    H.ok(not L.Armed(), "in someone else's group: not armed")
    H.inRaid, H.raid, _G.UnitIsGroupLeader = false, { { name = "Kumlust" } }, nil

    -- /bisg logins off
    _G.SlashCmdList.BISGUILD("logins off")
    H.ok(not L.Armed(), "/bisg logins off: never")
    _G.SlashCmdList.BISGUILD("logins on")

    -- the countdown over the paste
    H.eq(I.When(I.Event(NS.Books().roster)), "starts in 1 h 0 min", "the ROSTER header counts down to the start")

    -- PUNCTUALITY (Arn: "how close they were ... if the invite went out after, meaning they were late
    -- ... server time, real time, their time zone ... habitually late, or perfect attendance")
    NS.Books().punctual = nil
    L.told, L.done, L.loggedAt, L.waiting = {}, {}, {}, {}
    for _, r in ipairs(ROSTER) do r[3] = false end
    K._guildDirty = true
    clock = start - 10 * 60                                   -- ten minutes before the start
    ROSTER[2][3] = true
    online("Kio Alpha")
    H.ok(L.waiting[1] and L.waiting[1].delta == -600, "Kio logs in 10 min early")
    H.ok(L.frame.rows[1].note:GetText():find("10 min early", 1, true), "the pop-up says so", L.frame.rows[1].note:GetText())
    clock = start + 60                                        -- the start passes
    L.Tick()
    local book = NS.Books().punctual
    H.ok(book["kio alpha"] and book["kio alpha"][start] and book["kio alpha"][start].late == false and book["kio alpha"][start].d == -600,
         "at the start, online: on time - 10 min early on record")
    H.eq(book.bob, nil, "Bob is not online at the start: nothing yet")
    clock = start + 12 * 60                                   -- Bob, twelve minutes late
    ROSTER[1][3] = true
    K._guildDirty = true
    online("Bob")
    H.ok(book.bob and book.bob[start].late and book.bob[start].d == 720, "Bob logs in 12 min after the start: late, by 12 min")
    local bobRow
    for _, row in ipairs(L.frame.rows) do if row.who and row.who.name == "Bob" then bobRow = row end end
    H.ok(bobRow and bobRow.note:GetText():find("+12 min late", 1, true), "the pop-up: '+12 min late'", bobRow and bobRow.note:GetText())
    H.ok(bobRow and bobRow.note:GetText():find("late 1 of last 1", 1, true), "and his habit so far", bobRow and bobRow.note:GetText())
    L.Tick()
    H.ok(book["kio alpha"][start].late == false, "a second look at the start changes nothing")
    -- a few more raids: Kio perfect, Bob late again and a no-show
    for n = 1, 3 do
        local s = start + n * 7 * 86400
        L.Mark("kio alpha", s, { d = -300, late = false })
        L.Mark("bob", s, n == 3 and { noshow = true } or { d = 600, late = true })
    end
    H.eq(L.HabitText("Kio Alpha"), "perfect 4 of 4", "Kio: perfect 4 of 4")
    local bh, bc = L.HabitText("Bob")
    H.ok(bh == "late 3 of last 4, avg 11 min, 1 no-show" and bc == "warn", "Bob: habitually late, and once not at all", bh)
    for n = 4, 12 do L.Mark("kio alpha", start + n * 7 * 86400, { d = -60, late = false }) end
    local kept = 0
    for _ in pairs(book["kio alpha"]) do kept = kept + 1 end
    H.eq(kept, L.KEEP, "only the last " .. L.KEEP .. " raids are kept")
    -- the window closes: whoever signed and never came is a no-show (Cara signed Absence - she is not)
    NS.Books().roster = NS.Books().roster:gsub('"name":"Cara"', '"name":"Zed","specName":"Combat"'):gsub("Absence", "Rogue")
    clock = start + L.AFTER + 60
    L.Tick()
    H.ok(book.zed and book.zed[start] and book.zed[start].noshow, "Zed signed, never came: a no-show")
    H.ok(book.bob[start].late, "and the late stay late, not turned into no-shows")
    -- the raider card says it
    clock = start - 600
    NS.Books().record.nights["2026-10-09"].raiders.Bob = NS.Books().record.nights["2026-10-09"].raiders.Bob or raider(1, 2)
    K.Show("bob <raider>")
    H.ok(K.frame.pages.raider.punct:GetText():find("late 3 of last", 1, true), "Bob's card: punctual - late 3 of last ...",
         K.frame.pages.raider.punct:GetText())
    local wr = { NS.T.rgb("warn") }
    local pr = K.frame.pages.raider.punct._color
    H.ok(pr and math.abs(pr[1] - wr[1]) < 0.01, "in the warning colour - habitually late reads red")
    K.Hide()
    if L.frame then L.frame:Hide() end
    L.waiting = {}
    NS.Books().punctual = nil
    clock = start - 3600

    -- RAID NIGHT AT A GLANCE (Arn: "raid night > raiding <xxx> start time 00:00, any info at a glance")
    local tf = K.Show("raiders")
    local gl = strip(tf.glance.fs:GetText() or "")
    local title = tf.banner.title:GetText()
    H.ok(tf.glance:IsShown() and gl:find("RAID NIGHT", 1, true) and title:find("Raid night", 1, true)
         and title:find("20:00", 1, true) and gl:find("starts in 1 h", 1, true) and gl:find("%d+ of %d+ online"),
         "the banner: the raid and its time, the countdown, who is on", title .. " / " .. gl)
    H.ok(tonumber(tf.banner.boxes.signed.num:GetText()), "and how many signed, in its number box")
    tf.glance:Click()
    H.eq(K.page, "roster", "clicking it opens the roster")
    local keepClock2 = clock
    clock = start + 7 * 3600
    K.Paint()
    H.ok(not tf.glance:IsShown(), "the morning after: gone")
    clock = keepClock2
    K.Hide()

    NS.Books().roster = nil
    _G.ERR_FRIEND_ONLINE_SS = nil
    _G.GetNumGuildMembers, _G.GetGuildRosterInfo, _G.C_PartyInfo = realNum, realInfo, realPI
    K._guildDirty = true
    L.waiting, L.told, L.lastOnline = {}, {}, nil
end

--=============================================================================
-- BiSGuildAPI (16 Oct 2026, Arn: "lets do api calls for the other addons, and going forward our stuff
-- will have open api to call") - read-only copies, safe at any time
--=============================================================================
H.section("BiSGuildAPI: the guild's record for other addons")
do
    local A = _G.BiSGuildAPI
    H.ok(A and A.major == 1 and A.version >= 1, "BiSGuildAPI is there, major 1")
    H.ok(A.Ready(), "ready")
    local saved = NS.Books().record
    NS.Books().record = {
        nights = {
            ["2026-10-09"] = { kills = 2, raiders = { Alice = raider(2, 3), Bob = raider(1, 3, 2) },
                               bosses = { ["Boss One"] = { pulls = 3, kills = 1, best = 250000, killers = { "Alice" } } } },
            ["2026-10-16"] = { kills = 1, raiders = { Alice = raider(1, 2) }, bosses = {} },
        },
        gear = {},
    }
    local heard = {}
    A.RegisterCallback("test", "BiSGuild_Night", function(d) heard[#heard + 1] = d end)
    S.Put("2026-10-23", { kills = 1, raiders = { Alice = raider(1, 1) }, bosses = {} }, "Kumlust")
    H.ok(heard[1] == "2026-10-23", "BiSGuild_Night: a night entered the record")
    S.Put("2026-10-23", { kills = 1, raiders = { Alice = raider(1, 1) }, bosses = {} }, "Kumlust")
    H.eq(#heard, 1, "an equal copy is not news")
    A.UnregisterCallback("test", "BiSGuild_Night")

    H.ok(deq(A.Nights(), { "2026-10-09", "2026-10-16", "2026-10-23" }), "Nights, oldest first")
    local n = A.Night("2026-10-09")
    H.ok(n and n.raiders.Bob.deaths == 2 and n.bosses["Boss One"].best == 250000, "Night(date): the whole night")
    H.eq(select(2, A.Night("1999-01-01")), "no such night", "an unknown night: nil and why")
    -- v2: a key as people read it (dev/NIGHTS.md)
    H.ok(A.version >= 2, "the API's version went up with raids as nights (3 since MapDots)", A.version)
    H.eq(A.Label("2026-10-09"), "2026-10-09", "a whole-date night's label is its date")
    H.eq(A.Label("2026-10-24 409"), "2026-10-24 raid 409", "a raid not on record: its instance number")
    local rs = A.Raiders()
    H.ok(rs[1].name == "Alice" and rs[1].attend == 100 and rs[2].name == "Bob", "Raiders: everyone, attendance %")
    local alice = A.Raider("alice")
    H.ok(alice and alice.name == "Alice" and alice.nights == 3 and alice.last.date == "2026-10-23", "Raider(name), any case")
    H.eq(select(2, A.Raider("Nobody")), "no such raider", "an unknown raider: nil and why")
    local b = A.Boss("boss one")
    H.ok(b and b.kills == 1 and b.wipes == 2 and b.killers.Alice == 1, "Boss(name), any case: kills, wipes, who")
    H.ok(A.Bosses()["Boss One"].best == 250000, "Bosses: every page")
    H.eq(select(2, A.RaidNight()), "no raid pasted", "RaidNight with nothing pasted: nil and why")
    -- copies: nothing an answer is edited into reaches the record
    alice.attended[1] = "hacked"
    n.raiders.Bob.deaths = 99
    H.eq(A.Raider("Alice").attended[1], "2026-10-09", "answers are copies - the record cannot be edited through them")
    H.eq(S.Record().nights["2026-10-09"].raiders.Bob.deaths, 2, "not even a night's numbers")
    -- Open: the terminal on a raider
    H.ok(A.Open("alice <raider>") and NS.K.frame:IsShown() and NS.K.key == "Alice", "Open: the terminal, on her card")
    NS.K.Hide()

    -- BiS Guild's own loot panel asks BiSLootAPI first (it used to read BiSLootDB's lines)
    local keepLootAPI = _G.BiSLootAPI
    _G.BiSLootAPI = { major = 1, version = 1, AwardsTo = function(who)
        return who == "Alice" and { { itemId = 28830, item = "[Dragonspine Trophy]", boss = "Gruul", t = 5 } } or {} end }
    local loot, have = NS.K.Loot("Alice")
    H.ok(have and loot[1] and loot[1].item == 28830 and loot[1].boss == "Gruul", "the terminal's loot comes from BiSLootAPI")
    _G.BiSLootAPI = keepLootAPI

    -- not ready: before the addon has its pieces
    local keepS = NS.S
    NS.S = nil
    H.eq(select(2, A.Raiders()), "not ready", "before the record exists: nil, 'not ready' - never an error")
    NS.S = keepS
    NS.Books().record = saved
end

--=============================================================================
-- THE LOOT LEDGER, FOLDED IN FROM BiS LOOT (16 Oct 2026). Arn: "if they are going to install one thing
-- it's BiS Guild ... or maybe we put it into the library thing".
--=============================================================================
H.section("the loot ledger lives in BiS Guild now")
do
    local LT, Lib = NS.Loot, _G.LibBiSLedger
    -- the library is the canon's bytes
    local canon = bytes((os.getenv("BISDEV") or (ROOT .. "/../_bisdev")) .. "/LibBiSLedger-1.0/LibBiSLedger-1.0.lua")
    if canon then H.ok(bytes(ROOT .. "/Libs/LibBiSLedger-1.0/LibBiSLedger-1.0.lua") == canon, "LibBiSLedger byte-identical to _bisdev")
    else H.say("  (note) no _bisdev beside the checkout - ledger bytes fence skipped") end
    H.ok(listed("Libs/LibBiSLedger-1.0/LibBiSLedger-1.0.lua"), "the TOC carries it")

    local L = LT.Ledger()
    L:Reset()
    NS.Books().loot = { lines = {}, meta = {} }
    -- BiS LOOT'S SAVED LINES, taken in once and never doubled
    local function line(seq, prev, who, item, t)
        return Lib.pack({ v = "1", author = "Kumlust", seq = seq, prev = prev, t = t, kind = "award", who = who,
                          item = item, resp = "bis", boss = "Gruul", raid = "K-1" })
    end
    local l1 = line(1, "0", "Kio Alpha", "|cffa335ee|Hitem:28830::::::::70:::::|h[Dragonspine Trophy]|h|r", 1700000100)
    local l2 = line(2, Lib.unpack(l1).sum, "Bob", "[Eye of Gruul]", 1700000200)
    _G.BiSLootDB = { lines = { l1, l2 }, snapshot = { l1 } }
    local before = #said
    H.eq(LT.ImportBiSLoot(), 2, "BiS Loot's two awards are taken in")
    H.ok(said[before + 1] and said[before + 1]:find("BiS Loot can be removed", 1, true), "and the player is told, once", said[before + 1])
    H.eq(LT.ImportBiSLoot(), 0, "a second login takes in nothing new - nothing doubles")
    H.eq(#said, before + 1, "and does not say it again")
    _G.BiSLootDB = { lines = { line(1, "0", "Kio Alpha", "[Forged]", 1) } }    -- a tampered copy
    H.eq(LT.ImportBiSLoot(), 0, "a line that clashes with the chain is a fork, never taken in")
    _G.BiSLootDB = nil
    H.ok(L:Verify().ok == false and L:Verify().forks == 1, "and is reported as a fork, as BiS Loot did")
    L.forks = {}

    -- BiSLootAPI, answered by BiS Guild
    local A = _G.BiSLootAPI
    H.ok(A and A.major == 1 and A.provider == "BiSGuild", "BiSLootAPI is BiS Guild's while BiS Loot is not installed")
    local kio = A.AwardsTo("Kio")
    H.ok(kio and #kio == 1 and kio[1].itemId == 28830, "AwardsTo: Kio's trophy, the id from the link")
    H.eq(#A.AwardsFrom("gruul"), 2, "AwardsFrom a boss")
    kio[1].who = "Hacker"
    H.eq(A.AwardsTo("Kio")[1].who, "Kio Alpha", "answers are copies")
    local heard = {}
    A.RegisterCallback("t", "BiSLoot_Award", function(a) heard[#heard + 1] = a.who end)

    -- /bisl: BiS Loot's words, kept
    local keepClock = clock
    clock = 1800000000                    -- now: after the imported awards
    _G.SlashCmdList.BISLOOT("award Zed [Gruul's Dragonslayer] os")
    clock = keepClock
    H.ok(heard[1] == "Zed", "/bisl award writes an award - and BiSLoot_Award fires")
    A.UnregisterCallback("t", "BiSLoot_Award")
    before = #said
    _G.SlashCmdList.BISLOOT("status")
    H.ok(said[before + 1] and said[before + 1]:find("3 events", 1, true), "/bisl status", said[before + 1])
    _G.SlashCmdList.BISLOOT("last 2")
    H.ok(said[before + 2] and said[before + 2]:find("Zed", 1, true), "/bisl last: newest first", said[before + 2])

    -- logout and back: the ledger is in this guild's books
    fire("PLAYER_LOGOUT")
    H.eq(#NS.Books().loot.lines, 3, "logout writes the three lines into the guild's books")
    LT.ledgers = {}
    H.eq(LT.Ledger().count, 3, "a new session reads them back")
    H.ok(LT.Ledger():Verify().ok, "verified on the way in")
    -- an alt in another guild has its own ledger
    local realGI = _G.GetGuildInfo
    _G.GetGuildInfo = function() return "Some Other Guild" end
    H.eq(LT.Ledger().count, 0, "an alt in another guild: an empty ledger of its own")
    _G.GetGuildInfo = realGI
    LT.ledgers = {}
    NS.Books().loot = nil
end

H.section("the terminal's edge is the family's, never the borrowed accent")
do
    -- Arn, 16 Oct: "there is a white line on top of the window". A 2 px "accent" bar - and the accent
    -- is EllesmereUI's when it is installed (his is white). Now a hairline all round in BiSTheme
    -- Options' fixed edge colour, the one BiS Tools' windows wear - whatever the accent is.
    local realTheme = _G.BiSTheme
    _G.BiSTheme = { hex = { accent = "ffffff" }, rgb = function() return 1, 1, 1 end, text = function(_, s) return s end }
    local f = NS.K.frame or NS.K.Build()
    local want = { 0x3a / 255, 0x32 / 255, 0x60 / 255 }
    local function purple(e)
        return e and math.abs(e.r - want[1]) < 0.01 and math.abs(e.g - want[2]) < 0.01 and math.abs(e.b - want[3]) < 0.01
    end
    H.ok(purple(f.edge), "the edge is 3a3260, all round")
    -- built under a white accent keeps it purple
    local keepFull = NS.K.full
    NS.K.frame, NS.K.full = nil, nil
    local g = NS.K.Build()
    H.ok(purple(g.edge), "built under a white EllesmereUI accent, the edge is still dark purple")
    NS.K.full = keepFull
    NS.K.frame = f
    _G.BiSTheme = realTheme
end

H.section("the guild's versions: is a newer one about? (Core/Copies.lua)")
do
    local C, X = NS.Copy, NS.X
    local ROSTER = { { "Kumlust", 1 }, { "Bigboss", 0 }, { "Anna", 4 }, { "Bea", 4 }, { "Cid", 4 },
                     { "Dot", 4 }, { "Eve", 4 }, { "Fay", 4 } }
    local realNum, realInfo = _G.GetNumGuildMembers, _G.GetGuildRosterInfo
    _G.GetNumGuildMembers = function() return #ROSTER end
    _G.GetGuildRosterInfo = function(i) local r = ROSTER[i] return r[1], "rank", r[2] end
    X._ranksDirty = true
    local function drain() for _ = 1, 20 do H.clock = H.clock + 2 H.RunTimers() end end
    local function builds()
        local out = {}
        for _, w in ipairs(H.wire) do
            if w.channel == "GUILD" and w.msg:find("|GLOG|BUILD|", 1, true) then out[#out + 1] = w.msg end
        end
        return out
    end
    drain()
    NS.Books().copies = nil
    C.toldOld = nil
    local V = TOC_VERSION
    local OLDFP = ("AB"):rep(32)        -- what a 0.1.x copy still sends in the middle field

    -- at login: one line, asking. THE MIDDLE FIELD STAYS, AS "-": 0.1.x copies drop a BUILD line whose
    -- middle is not "-" or 64 hex, and they are the very copies that need to hear a newer one is about
    H.wire = {}
    C.lastSent = nil
    H.ok(C.Say(true), "the copy tells the guild")
    drain()
    local b = builds()
    H.eq(#b, 1, "in one line")
    H.ok(b[1] and b[1]:find("|BUILD|" .. V .. "|-|?", 1, true), "its version, a '-' where the fingerprint was, and a question", b[1])
    H.ok(b[1] and #b[1] <= 250, "under the client's limit: " .. (b[1] and #b[1] or 0))
    -- the 0.1.1 check, verbatim from the released Core/Copies.lua C.Hear: our line passes it
    local fp = "-"
    H.ok(fp == "-" or (#fp == 64 and fp:match("^%x+$")), "a released 0.1.1 copy accepts that line")

    -- what is believed: guildmates only, never ourselves, nothing malformed
    C.Hear("Stranger", "9.0.0", "-", ".")
    C.Hear("Kumlust", "9.0.0", "-", ".")
    C.Hear("Anna", "0.1;drop", "-", ".")
    H.eq(next(C.Book()), nil, "a stranger, ourselves and garbage are not written down")
    H.ok(not C.toldOld, "and none of them told us anything")

    -- an old copy still sends its fingerprint: heard all the same, the field ignored
    C.Hear("Anna-Dreamscythe", V, OLDFP, ".")
    C.Hear("Bea", "0.0.0", OLDFP, ".x")
    H.eq(C.Summary().newer, 0, "the same version and an older one: nothing newer")
    H.ok(not C.toldOld, "so nothing said")
    -- THE NOTE HAS A SWITCH NOW, OFF FOR A NEW INSTALL (Forever 1.0): the shared lib's /biscomm ver lists the
    -- versions and speaks up only for a critical one, so a chat line on every newer copy is a nag for a new player
    local before = #said
    H.eq(_G.BiSGuildDB.versionNote, false, "a new install: the newer-version note starts off")
    C.Hear("Eve", "9.0.0", "-", ".")
    H.eq(#said, before, "a newer copy heard: written down, nothing said in chat")
    H.eq(C.Summary().newer, 1, "but the book still knows")
    _G.BiSGuildDB.versionNote = true                     -- an existing save, frozen on (or the switch turned on)
    before = #said
    C.Hear("Eve", "9.0.0", "-", ".")
    local told = table.concat(said, "\n", before + 1)
    H.ok(told:find("1 guildmate(s) run BiS Guild 9.0.0", 1, true) and told:find("CurseForge", 1, true),
         "a newer copy about: said, with where to update", told)
    before = #said
    C.Hear("Fay", "9.1.0", "-", ".")
    H.eq(#said, before, "once a session")
    H.eq(C.Summary().newest, "9.1.0", "the newest is kept")
    H.ok(C.Newer("0.10.0", "0.9.3") and not C.Newer("0.9.3", "0.10.0"), "0.10.0 is newer than 0.9.3")

    -- an ask is answered - by a few, not by everyone
    H.wire = {}
    C.lastSent, C.waiting = nil, nil
    C.Hear("Anna", V, "-", "?")
    H.ok(C.waiting, "an ask: we wait our turn")
    C.Hear("Bea", V, "-", ".")
    drain()
    H.eq(#builds(), 1, "and answer, when not enough copies of our version already have")
    H.wire = {}
    C.Hear("Cid", V, "-", "?")
    drain()
    H.eq(#builds(), 0, "a second ask right after: we spoke a moment ago, so we stay quiet")
    C.lastSent, C.waiting = nil, nil
    C.Hear("Dot", "0.0.0", "-", "?")
    for _, n in ipairs({ "Anna", "Bea", "Fay" }) do C.Hear(n, V, OLDFP, ".") end
    drain()
    H.eq(#builds(), 0, C.ENOUGH .. " copies of our version answered first: we stand down")

    -- /bisg copy is gone with the fingerprint: it is just a word now, and words are the report
    H.eq(NS.Copy.Report, nil, "no /bisg copy report any more")

    -- a guildmate's copy is forgotten after a month
    C.Book().Anna.t = time() - C.KEEP - 1
    C.Summary()
    H.eq(C.Book().Anna, nil, "a month-old copy is dropped")

    -- lean: hearing a whole guild log in
    local Cost = dofile("../_bisdev/dev/cost.lua")
    local n, by = Cost.Count(function()
        for i = 1, 40 do C.Hear(ROSTER[(i % #ROSTER) + 1][1], V, "-", ".") end
    end)
    H.say(("   cost: hearing 40 copies = %d calls (%s)"):format(n, Cost.Top(by, 3)))
    H.ok(n <= 3 * 40, "hearing a copy costs a few client calls: " .. n, Cost.Top(by, 4))

    NS.Books().copies = nil
    C.toldOld, C.waiting, C.lastSent = nil, nil, nil
    _G.BiSGuildDB.versionNote = false
    _G.GetNumGuildMembers, _G.GetGuildRosterInfo = realNum, realInfo
    X._ranksDirty = true
    drain()
    H.wire = {}
end

-- WHAT AN OPEN WINDOW COSTS, IN CLIENT CALLS (7 Oct 2026). BiSHealing asked the client ~630,000
-- things a second and every suite was green; Arn: "make sure stuff like this does not happen".
-- The window ticks every frame while it is open (the cursor, the prompt, the typing). A second of
-- frames is held to a budget with the family's counter.
H.section("what a second of the open window costs")
do
    local Cost = dofile("../_bisdev/dev/cost.lua")
    local U = NS.U
    local f = U.Build()
    U.Show()
    local tick = f.cmdWrap._scripts.OnUpdate
    for _ = 1, 30 do H.clock = H.clock + 0.1 tick(f.cmdWrap, 0.1) end     -- settled, typed out
    local n, by = Cost.Count(function()
        for _ = 1, 60 do H.clock = H.clock + 1 / 60 tick(f.cmdWrap, 1 / 60) end
    end)
    H.say(("   cost: open window, 1 s = %d calls (%s)"):format(n, Cost.Top(by, 3)))
    H.ok(n <= 120, "a second of the open window asks the client at most two things a frame: " .. n,
         Cost.Top(by, 4))

    -- a second of the open terminal: the ticker slides one SetPoint a frame
    local K = NS.K
    local kf = K.Show("raiders")
    local tick = kf._scripts.OnUpdate
    local nk, byk = Cost.Count(function()
        for _ = 1, 60 do H.clock = H.clock + 1 / 60 tick(kf, 1 / 60) end
    end)
    H.say(("   cost: open terminal, 1 s = %d calls (%s)"):format(nk, Cost.Top(byk, 3)))
    H.ok(nk <= 120, "a second of the open terminal: at most two client calls a frame: " .. nk, Cost.Top(byk, 4))
    K.Hide()

    -- A BIG ROSTER KEPT IS NOT A SLOW ONE (Arn, 16 Oct: "kept the old roster, not bad as long as it's
    -- not making it lag because it's a lot of text"): a 70-sign-up Raid-Helper export, redrawn
    local parts = {}
    for i = 1, 70 do
        parts[i] = ('{"cClassName":"Melee","className":"Melee","cSpecName":"Fury","specEmoteId":"637564445215948810",'
            .. '"userId":"%d","cRoleName":"Dps","entryTime":1791494745,"specName":"Fury","name":"Raider%02d",'
            .. '"roleName":"Dps","roleEmoteId":"592440132129521664","id":%d,"position":%d,"status":"primary"}'):format(i, i, i, i)
    end
    local big = '{"date":"04-11-2026","signUps":[' .. table.concat(parts, ",") .. '],"displayTitle":"Forever Class"}'
    NS.Books().roster = big
    K.Show("roster")
    K.Paint()                                      -- the first draw reads the export once
    local nr, byr = Cost.Count(function() for _ = 1, 10 do K.Paint() end end)
    H.say(("   cost: ROSTER with a %d-character export, 10 redraws = %d calls (%s)"):format(#big, nr, Cost.Top(byr, 3)))
    H.ok(nr <= 10 * 24, "a kept 70-person export costs a redraw almost nothing: " .. nr, Cost.Top(byr, 4))
    NS.Books().roster = nil
    K.Hide()

    -- hearing a whole 25-raider night from an officer: the roster is read once, not once a part
    local text = NS.X.EncodeNight(bigNight())
    local parts, N = {}, math.ceil(#text / NS.X.CHUNK)
    for i = 1, N do parts[i] = text:sub((i - 1) * NS.X.CHUNK + 1, i * NS.X.CHUNK) end
    local saved = NS.Books().record
    NS.Books().record = { nights = {}, gear = {} }
    local realNum, realInfo = _G.GetNumGuildMembers, _G.GetGuildRosterInfo
    _G.GetNumGuildMembers = function() return 1 end
    _G.GetGuildRosterInfo = function() return "Bigboss", "rank", 0 end
    NS.X._ranksDirty = true
    local n2, by2 = Cost.Count(function()
        for i = 1, N do NS.X.handlers.NIGHT("Bigboss", "2026-10-23", i, N, parts[i]) end
    end)
    H.say(("   cost: hearing a %d-part night = %d calls (%s)"):format(N, n2, Cost.Top(by2, 3)))
    H.ok(NS.S.Record().nights["2026-10-23"] ~= nil, "the night arrived")
    H.ok(n2 <= 4 * N, "hearing a night costs a few client calls a part: " .. n2, Cost.Top(by2, 4))
    NS.Books().record = saved
    _G.GetNumGuildMembers, _G.GetGuildRosterInfo = realNum, realInfo
    NS.X._ranksDirty = true
end

-- THE PASTE (17 Oct: the Colab notebook - "drag and drop their log ... hit run ... something to
-- paste"). dev/test_logreport.py proves the reader's text decodes here; this proves the box and every
-- refusal a person can meet.
do
    H.section("the paste: the notebook's text in, no PowerShell")
    local S, X, U = NS.S, NS.X, NS.U
    local keep = NS.Books().record
    NS.Books().record = { nights = {}, gear = {} }
    local T0 = 1792202400
    local raid = { v = 2, i = 409, zone = "Molten Core", start = T0, pulls = {
        { t = T0, e = 663, b = "Lucifron", k = 1, ms = 60000, r = { Ann = 9, Bo = 9 }, d = {}, p = {} },
        { t = T0 + 900, e = 664, b = "Magmadar", k = 1, ms = 70000, r = { Ann = 9, Bo = 9 }, d = { Bo = 1 }, p = {} } } }
    local gear = {}
    for i = 1, 19 do gear[i] = { i == 18 and 0 or 1000 + i, i == 18 and 0 or 30, 0, 0, {} } end
    local function paste(lines)
        local body, n = {}, 0
        for _, l in ipairs(lines) do body[#body + 1] = l n = n + #l end
        return "BiSGuild paste 2\n" .. table.concat(body, "\n") .. ("\nEND~%d~%d\n"):format(#body, n)
    end
    local good = paste({ "R~2026-10-16 409~" .. X.EncodeRaid(raid), "G~Ann~2026-10-16~" .. X.EncodeGear(gear) })

    -- A COMMA IN A BOSS NAME (11 Dec 2026, Hyjal's "Bandalar, Summit Guardian"): kept, not dropped -
    -- the strict name rule had left every Bandalar pull out of the paste and the guild copy
    local hy = { v = 2, i = 242, zone = "Hyjal Summit", start = T0, pulls = {
        { t = T0, e = 3337, b = "Bandalar, Summit Guardian", k = 1, ms = 249039, r = { Ann = 9 }, d = {}, p = {} },
        { t = T0 + 60, e = 1, b = "Bad;Boss", k = 1, ms = 1000, r = { Ann = 9 }, d = {}, p = {} } } }
    local back = X.DecodeRaid(X.EncodeRaid(hy))
    H.ok(back and #back.pulls == 1 and back.pulls[1].b == "Bandalar, Summit Guardian" and back.pulls[1].k == 1,
        "a boss with a comma rides the raid text whole; one with a ';' is still left out", back and #back.pulls)

    local r, g, bad = X.ImportPaste("----- copy everything -----\n" .. good .. "----- end -----")
    H.ok(r == 1 and g == 1 and bad == 0, "the notebook's text, markers and all: one raid, one gear set", tostring(g))
    H.eq(S.Record().nights["2026-10-16 409"].kills, 2, "the raid is on record, two kills")
    H.eq(S.Record().nights["2026-10-16 409"].raiders.Bo.deaths, 1, "with each raider's numbers")
    H.eq(select(1, X.ImportPaste(good)), 0, "the same paste again: nothing new")
    NS.Books().record = { nights = {}, gear = {} }
    H.eq(select(1, X.ImportPaste((good:gsub("\n", "\r\n")))), 1, "copied on Windows (CR LF line ends): still read")
    H.eq(select(2, X.ImportPaste("")), "nothing pasted", "an empty box says so")
    H.ok(select(2, X.ImportPaste("hello there")):find("not a BiS Guild paste", 1, true), "text from somewhere else is refused")
    H.ok(select(2, X.ImportPaste(good:gsub("paste 2", "paste 9"))):find("update BiS Guild", 1, true),
         "a newer layout: update BiS Guild")
    H.ok(select(2, X.ImportPaste(good:gsub("END~[^\n]*", ""))):find("cut off", 1, true), "no END line: cut off")
    H.ok(select(2, X.ImportPaste(good:gsub("Lucifron", "Lucifro"))):find("damaged", 1, true),
         "a letter missing: damaged, refused whole")
    local junk = paste({ "R~2026-10-16 409~2#garbage", "Q~what" })
    local r2, g2, bad2 = X.ImportPaste(junk)
    H.ok(r2 == 0 and bad2 == 2, "lines that do not decode are counted, never guessed at")

    -- the window: Import says what happened, in the window
    NS.Books().record = { nights = {}, gear = {} }
    SlashCmdList.BISGUILD("paste")
    local p = U.paste
    H.ok(p and p:IsShown(), "/bisg paste opens the paste window")
    H.ok(math.abs(U.PW / U.PH - 1.43) < 0.01, "at the family's 1.43:1")
    p.box:SetText(good)
    -- MOSTLY NOT OUR GUILD (Arn, 18 Oct: "a check that says this has more people not in your guild"):
    -- Ann and Bo are not in the test guild - said, nothing taken, and the same text pressed again goes in
    H.eq(U.DoPaste(), nil, "a raid of strangers: Import stops first")
    H.ok(p.status:GetText():find("2 of 2 aren't in your guild", 1, true), "and says how many aren't in the guild",
         p.status:GetText())
    H.eq(S.Record().nights["2026-10-16 409"], nil, "nothing taken in yet")
    H.eq(p:GetScript("OnUpdate"), nil, "and no bar")
    fitsIn(p, "the paste window: the link, and the guild warning")
    U.DoPaste()
    -- THE BAR (Arn, 18 Oct: "fake progress bars - to make it look like its doing something"): the raid
    -- is in at once; the bar plays it out, the window narrating, and only then says the result
    H.ok(S.Record().nights["2026-10-16 409"] ~= nil, "Import: the raid is on record at once")
    local step = p:GetScript("OnUpdate")
    H.ok(step ~= nil and p.bar:IsShown(), "and the bar starts")
    step(p, U.BAR_LEN * 0.3)
    local lit = 0
    for _, b in ipairs(p.bar.blocks) do if b:IsShown() then lit = lit + 1 end end
    H.ok(lit > 0 and lit < U.BAR_BLOCKS, "a third of the way: part of the bar lit", lit)
    H.ok(p.status:GetText():find("Raid 2026-10-16 Molten Core", 1, true), "the window says which raid it is reading", p.status:GetText())
    H.ok(U.DoPaste() == nil, "a second Import while the bar runs does nothing")
    step(p, U.BAR_LEN)
    H.ok(p.status:GetText():find("1 raid", 1, true), "at the end: '1 raid(s) taken in'", p.status:GetText())
    H.eq(p:GetScript("OnUpdate"), nil, "and the bar stops ticking (nothing runs after)")
    H.eq(p.box:GetText(), "", "and the box empties")
    p.box:SetText("nonsense")
    U.DoPaste()
    H.ok(p.status:GetText():find("not a BiS Guild paste", 1, true), "a refusal is said in the window too", p.status:GetText())
    -- the script window's button opens it, above the PowerShell warning
    U.Build()
    p:Hide()
    U.frame:Show()
    U.frame.pasteBtn:GetScript("OnClick")()
    H.ok(p:IsShown(), "'Paste from the notebook' on the script window opens it")
    -- Arn's first paste (18 Oct): it opened BEHIND the script window, and the text ran off the screen
    H.ok(not U.frame:IsShown(), "and the script window steps aside, so the paste is in front")
    local onText = p.box:GetScript("OnTextChanged")
    p.box:SetText(good)
    onText(p.box, true)
    H.ok(p.status:GetText():find("pasted: 4 lines", 1, true), "pasting says what came in, in words", p.status:GetText())
    p.box:SetText("hello")
    onText(p.box, true)
    H.ok(p.status:GetText():find("doesn't look like", 1, true), "and when it is something else", p.status:GetText())
    p:Hide()
    NS.Books().record = keep
end

-- A WRONG RAID IS ARCHIVED, NEVER DELETED (18 Oct 2026). Arn: "someone can accidently upload a wrong log
-- and we need a way to purge it maybe a list to click it off where it archives it or something incase
-- soemeone accidently clicks a correct log" - and an officer's archive is everyone's.
H.section("a wrong raid is archived, never deleted - and an officer's archive is the guild's")
do
    local S, X, U = NS.S, NS.X, NS.U
    local keep = NS.Books().record
    local ROSTER = { { "Kumlust", 1 }, { "Bigboss", 0 }, { "Anna", 4 } }
    local realNum, realInfo = _G.GetNumGuildMembers, _G.GetGuildRosterInfo
    _G.GetNumGuildMembers = function() return #ROSTER end
    _G.GetGuildRosterInfo = function(i) local r = ROSTER[i] return r[1], "rank", r[2] end
    X._ranksDirty = true
    local function drain() for _ = 1, 20 do H.clock = H.clock + 2 H.RunTimers() end end
    local function sent(cmd)
        local out = {}
        for _, w in ipairs(H.wire) do
            if w.channel == "GUILD" and w.msg:find("|GLOG|" .. cmd .. "|", 1, true) then out[#out + 1] = w.msg end
        end
        return out
    end
    drain()
    local T0 = 1792202400
    local function raid(t0)
        return { v = 2, i = 409, zone = "Molten Core", start = t0, pulls = {
            { t = t0, e = 663, b = "Lucifron", k = 1, ms = 60000, r = { Ann = 9, Bo = 9 }, d = {}, p = {} } } }
    end
    local KEY = "2026-10-16 409"
    NS.Books().record = { nights = {}, gear = {} }
    H.ok(S.Put(KEY, raid(T0), "Kumlust"), "a raid on record")
    S.Put("2026-10-09 409", raid(T0 - 7 * 86400), "Kumlust")
    H.eq(#S.Dates(), 2, "two raids")
    local p, h = X.Check(S.Record().nights[KEY])

    -- archived by an officer (we are one): off the record, kept whole, and the guild told
    H.wire = {}
    H.ok(X.SetArchived(KEY, true), "archived")
    H.eq(S.Record().nights[KEY], nil, "off the record - nothing counts it")
    H.eq(#S.Dates(), 1, "one raid counted now")
    H.ok(S.Record().archived[KEY] and S.Record().archived[KEY].night.pulls[1].b == "Lucifron", "but kept, whole")
    H.eq(#S.Cards().Ann.attended, 1, "Ann's attendance no longer counts it")
    drain()
    local a = sent("ARCH")
    H.eq(#a, 1, "an officer's archive goes to the guild, in one line")
    H.ok(a[1] and a[1]:find(("|ARCH|261016-409|%d|%d|1|"):format(p, h), 1, true), "by key, check number and time", a[1])
    H.ok(a[1] and #a[1] <= 250, "under the client's limit")

    -- SEEN ONLY IN AN ARCHIVED RAID: OFF THE RAIDERS LIST (Arn, 18 Oct: "if a raider only apperes in one
    -- log and we archive that log can we hide all those people"). Their gear stays on record (every log
    -- brings everyone's gear), so the card is there - the list leaves it off. Ann and Bo are in the
    -- other raid too; Zed, gear only, is not; Kumlust, gear only, is a guild member.
    do
        local g = {}
        for i = 1, 19 do g[i] = { 0, 0, 0, 0, {} } end
        S.PutGear("Zed", "2026-10-16", g)
        S.PutGear("Kumlust", "2026-10-16", g)
        local names = {}
        for _, r in ipairs(NS.K.Rows(S.Cards())) do names[r.name] = r end
        H.ok(S.Cards().Zed ~= nil, "Zed's gear is still on record")
        H.eq(names.Zed, nil, "but Zed, seen in no raid on record, is not listed")
        H.ok(names.Ann and not names.Ann.none, "Ann, in a raid still on record, is")
        H.ok(names.Kumlust and names.Kumlust.none, "a guild member seen only in gear: a member with no raids")
    end

    -- the same raid again - pasted again, or another officer's copy: not let back in
    H.eq(S.Put(KEY, raid(T0), "Bigboss"), false, "the same raid again is not let back in")
    H.ok(X.HaveRaid(KEY, p, h), "and counts as held, so it is never asked for")

    -- restored: back, and the guild told
    H.wire = {}
    H.ok(X.SetArchived(KEY, false), "restored")
    H.ok(S.Record().nights[KEY] ~= nil and S.Record().archived[KEY] == nil, "back on record")
    H.eq(#S.Cards().Ann.attended, 2, "and counted again")
    drain()
    H.ok((sent("ARCH")[1] or ""):find(("|%d|%d|0|"):format(p, h), 1, true), "the restore goes to the guild too")

    -- what we hear: an officer's archive files ours away; a member's is not believed; the older loses
    X.HearArch("Anna", "261016-409", p, h, "1", time() + 5)
    H.ok(S.Record().nights[KEY] ~= nil, "a member's archive is not believed")
    X.HearArch("Bigboss", "261016-409", p, h, "1", 1)
    H.ok(S.Record().nights[KEY] ~= nil, "an archive decided before our restore loses")
    X.HearArch("Bigboss", "261016-409", p, h, "1", time() + 5)
    H.eq(S.Record().nights[KEY], nil, "an officer's later archive files ours away")
    X.HearArch("Bigboss", "261017-409", p, h, "0", time() + 10)
    H.ok(S.Record().nights[KEY] ~= nil, "a restore dated a day off (another time zone) still finds our raid")
    X.HearArch("Bigboss", "261016-409", p + 1, h, "1", time() + 20)
    H.ok(S.Record().nights[KEY] ~= nil, "an archive of a different raid under the same key touches nothing")

    -- THE OFFICER WHO WAS OFFLINE still offers a raid we archived: we say so again, once a session
    X.HearArch("Bigboss", "261016-409", p, h, "1", time() + 30)
    X.retold = {}
    local offer = ("261016-409.%d.%d"):format(p, h)
    H.wire = {}
    X.handlers.HAVE2("Bigboss", offer)
    drain()
    H.eq(#sent("ARCH"), 1, "an officer still offering an archived raid hears that it is archived")
    H.eq(#sent("WANT2"), 0, "and nobody asks for it back")
    H.wire = {}
    X.handlers.HAVE2("Bigboss", offer)
    drain()
    H.eq(#sent("ARCH"), 0, "once a session")

    -- FORENAME OR WHOLE NAME (Arn, the guild master, was told "only your copy"): the guild list says
    -- "Nebeon Nohealzforu", the player's own name can be "Nebeon" - the client's shape, online 9th
    do
        local realInfo2 = _G.GetGuildRosterInfo
        local R2 = { { "Nebeon Nohealzforu", 0, true }, { "Nebeon Nohotzforu", 1, false }, { "Nebeon Notrapforu", 4, false },
                     { "Solo Person", 2, false } }
        _G.GetNumGuildMembers = function() return #R2 end
        _G.GetGuildRosterInfo = function(i)
            local r = R2[i]
            return r[1], "rank", r[2], 60, "MAGE", "", "", "", r[3], 0, "MAGE"
        end
        X._ranksDirty = true
        H.eq(X.Rank("Nebeon Nohealzforu"), 0, "a whole name: its own rank")
        H.eq(X.Rank("Nebeon Notrapforu-Realm"), 4, "realm dropped")
        H.eq(X.Rank("Nebeon"), 0, "a forename shared by alts: the one online (the guild master)")
        H.eq(X.Rank("Solo"), 2, "a forename only one member has: theirs")
        H.eq(X.Rank("Nebeon Fakename"), nil, "a whole name not on the list is not ours")
        H.eq(X.Rank("Stranger"), nil, "nor a stranger")
        _G.GetNumGuildMembers, _G.GetGuildRosterInfo = function() return #ROSTER end, realInfo2
        X._ranksDirty = true
    end

    -- a member's own archive stays theirs
    ROSTER[1][2] = 4
    X._ranksDirty = true
    NS.Books().record = { nights = {}, gear = {} }
    S.Put(KEY, raid(T0), "Kumlust")
    H.wire = {}
    H.ok(X.SetArchived(KEY, true), "a member can archive in their own copy")
    drain()
    H.eq(#sent("ARCH"), 0, "and nothing goes to the guild")
    ROSTER[1][2] = 1
    X._ranksDirty = true

    -- THE LIST: the raids on record newest first with Archive, the archived below with Restore
    NS.Books().record = { nights = {}, gear = {} }
    S.Put(KEY, raid(T0), "Kumlust")
    S.Put("2026-10-09 409", raid(T0 - 7 * 86400), "Kumlust")
    X.SetArchived("2026-10-09 409", true)
    U.ShowPaste()
    U.paste.listBtn:Click()
    local w = U.raids
    H.ok(w and w:IsShown(), "'Raids on record' in the paste window opens the list")
    -- ONE WINDOW AT A TIME (Arn, 18 Oct: "it opens the window right on top of the otherone")
    H.ok(not U.paste:IsShown(), "and the paste window steps aside - never two on top of each other")
    w.back:Click()
    H.ok(U.paste:IsShown() and not w:IsShown(), "Back returns to the paste window, alone")
    U.Show()
    H.ok(U.frame:IsShown() and not U.paste:IsShown(), "the officers' window opens alone too")
    U.paste.listBtn:Click()
    H.ok(w:IsShown() and not U.frame:IsShown(), "and steps aside for the list")
    H.ok(w.rows[1].label:GetText():find("2026-10-16 Molten Core", 1, true), "the raids on record first",
         w.rows[1].label:GetText())
    H.ok(w.rows[1].sizes:GetText():find("1 kill, 2 raiders", 1, true), "with their size", w.rows[1].sizes:GetText())
    H.eq(w.rows[1].btn:GetText(), "Archive", "and an Archive button")
    H.ok(w.rows[2].label:GetText():find("2026-10-09 Molten Core", 1, true) and w.rows[2].btn:GetText() == "Restore",
         "the archived below, with Restore")
    H.ok(w.rows[2].sizes:GetText():find("archived by Kumlust", 1, true), "and who archived it", w.rows[2].sizes:GetText())
    H.ok(not w.rows[3]:IsShown(), "and no empty rows")
    H.ok(w.who:GetText():find("1 on record, 1 archived", 1, true), "the counts", w.who:GetText())
    H.ok(w.who:GetText():find("whole guild", 1, true), "and an officer is told it goes to the whole guild")
    fitsIn(w, "the raids on record")
    w.rows[2].btn:Click()
    H.ok(S.Record().nights["2026-10-09 409"] ~= nil, "Restore in the list brings it back, at once")
    -- THE ROW'S BAR (Arn, 18 Oct: "when i click archive it turns to a fake progress bar and says restore")
    H.ok(w.rows[2].bar:IsShown() and not w.rows[2].btn:IsShown(), "the button turns into a bar")
    H.ok(w.rows[2].sizes:GetText():find("restoring...", 1, true), "and the row says what it is doing", w.rows[2].sizes:GetText())
    local step = w:GetScript("OnUpdate")
    H.ok(step ~= nil, "the bar ticks")
    step(w, U.ROW_BAR_LEN * 0.5)
    local lit = 0
    for _, b in ipairs(w.rows[2].bar.blocks) do if b:IsShown() then lit = lit + 1 end end
    H.ok(lit > 0 and lit < U.ROW_BLOCKS, "half way: half lit", lit)
    -- SEVERAL AT ONCE (Arn, 18 Oct: "i cant click on another one to start the next archive")
    w.rows[1].btn:Click()
    H.eq(S.Record().nights[KEY], nil, "a second row clicked while the first plays: archived too, at once")
    H.ok(w.rows[1].bar:IsShown() and w.rows[2].bar:IsShown(), "two bars at once")
    w.rows[2].btn:Click()
    H.ok(S.Record().nights["2026-10-09 409"] ~= nil, "a row mid-bar ignores another click")
    U.PaintRaids()
    H.ok(w.rows[2].bar:IsShown(), "and nothing repaints the list from under them")
    step(w, U.ROW_BAR_LEN * 0.5)                     -- row 2's bar ends; row 1's is half way
    H.ok(w.rows[2].btn:IsShown() and not w.rows[2].bar:IsShown(), "the first bar done: its button is back")
    H.eq(w.rows[2].btn:GetText(), "Archive", "saying what it does now")
    H.ok(w.rows[1].bar:IsShown(), "while the other still plays")
    H.ok(w.rows[2].label:GetText():find("2026-10-09", 1, true), "and no row has moved yet")
    step(w, U.ROW_BAR_LEN)
    H.eq(w:GetScript("OnUpdate"), nil, "all done: nothing left ticking")
    H.ok(w.rows[1].label:GetText():find("2026-10-09", 1, true) and w.rows[1].btn:GetText() == "Archive",
         "then the list re-sorts: the restored raid on top")
    H.eq(w.rows[2].btn:GetText(), "Restore", "the archived one to the bottom, with Restore")
    -- closed mid-bar: finished, nothing ticking on a hidden window
    w.rows[2].btn:Click()
    w:Hide()
    w:Fire("OnHide")             -- the client fires it on Hide; the kit (Nebbinator's, verbatim) does not
    H.eq(w:GetScript("OnUpdate"), nil, "closing the list mid-bar finishes it - nothing ticks on")
    H.ok(S.Record().nights[KEY] ~= nil, "and the restore stands")
    U.paste:Hide()

    NS.Books().record = keep
    _G.GetNumGuildMembers, _G.GetGuildRosterInfo = realNum, realInfo
    X._ranksDirty = true
    drain()
    H.wire = {}
end

-- RECRUITS (21 Oct 2026): BiS> Nebbinator's guild book in the terminal, through NebbinatorAPI v2. The stand-in
-- answers in the shapes Nebbinator's API.lua documents (and its own suite holds): Team rows carry class,
-- level and note only on an officer's client, Needs a list of { classFile, class, spec, role, count }.
H.section("RECRUITS: the guild's recruits, from BiS> Nebbinator")
do
    local K = NS.K
    local realNum, realInfo = _G.GetNumGuildMembers, _G.GetGuildRosterInfo
    local ROSTER = { { "Kumlust-Dreamscythe", 4 } }
    _G.GetNumGuildMembers = function() return #ROSTER end
    _G.GetGuildRosterInfo = function(i) local r = ROSTER[i] return r[1], "rank", r[2] end
    X._ranksDirty = true
    local f = K.Show()
    -- seven tabs (RAIDS since 17 Dec), centred, and the first one clear of the prompt
    H.ok(f.keys.recruits == nil and f.keys.bosses == nil, "RECRUITS lives in ROSTER, BOSSES in RAIDS (23 Dec)")
    local first = f.keys.raiders:OffsetFor("TOPLEFT")
    local last = f.keys.settings:OffsetFor("TOPLEFT") + f.keys.settings:GetWidth()
    H.ok(math.abs(first - (K.W - last)) <= 1 and first >= 8, "the word pills centred, inside the window: " .. first)

    _G.NebbinatorAPI = nil
    f.keys.roster:Click()
    H.eq(f.subs[2].fs:GetText(), "RECRUITS", "ROSTER holds SIGN-UPS and RECRUITS")
    f.subs[2]:Click()
    local p = f.pages.recruits
    H.eq(K.page, "recruits", "the word opens its page")
    H.ok(p.needLines[1]:GetText():find("BiS> Nebbinator keeps the guild's recruits", 1, true), "without Nebbinator: what would be here",
         p.needLines[1]:GetText())
    H.ok(p.needsBy:GetText():find("install it", 1, true) and not p.setNeeds:IsShown(), "and which addon brings it")
    _G.NebbinatorAPI = { major = 1, version = 1, Ready = function() return true end }
    K.Paint()
    H.ok(p.needLines[1]:GetText():find("Update BiS> Nebbinator", 1, true), "an old Nebbinator (version 1): update it")

    local now = GetServerTime()                  -- the API's clock (the kit's, here)
    local opened
    local officerClient = false
    _G.NebbinatorAPI = {
        major = 1, version = 2,
        Ready = function() return true end,
        Needs = function() return { text = "2 Resto Shaman", by = "Bigboss", at = now - 2 * 86400,
            list = { { classFile = "SHAMAN", class = "Shaman", spec = "Resto", role = "HEALER", count = 2 } } } end,
        Team = function()
            return { { name = "Newest", status = "contacted", by = "Memberguy", at = now - 120,
                       class = officerClient and "PRIEST" or nil, note = officerClient and "good logs" or nil },
                     { name = "Older", status = "trial", by = "Kumlust", at = now - 7200 } }
        end,
        Stats = function() return { posts = 4, whispers = 3, where = { { key = "Trade", posts = 2, whispers = 3 },
            { key = "General", posts = 2, whispers = 0 } }, ad = {}, when = {} } end,
        Open = function(page) opened = page return true end,
    }
    K.Paint()
    H.eq(p.needLines[1]:GetText(), "2  Resto Shaman", "everyone sees what the guild needs")
    H.ok(p.needsBy:GetText():find("set by Bigboss, 2 d ago", 1, true), "and who set it", p.needsBy:GetText())
    H.ok(not p.setNeeds:IsShown(), "a member has no SET THEM")
    H.ok(p.hint:IsShown() and p.hint:GetText():find("Officers see", 1, true), "and no list - officers see it")
    H.ok(not p.grid.rows[1]:IsShown(), "no rows")

    ROSTER = { { "Kumlust-Dreamscythe", 1 } }
    X._ranksDirty = true
    officerClient = true
    K.Paint()
    H.ok(p.setNeeds:IsShown(), "an officer: SET THEM")
    p.setNeeds:Click()
    H.eq(opened, "Team", "which opens Nebbinator's Team page (the needs are set and sent there)")
    H.ok(not p.hint:IsShown() and p.grid.rows[1]:IsShown(), "the guild's list")
    H.eq(p.grid.rows[1].cells[1]:GetText(), "Newest", "newest first")
    H.eq(p.grid.rows[1].cells[3]:GetText(), "Memberguy", "who is talking to them")
    H.eq(p.grid.rows[1].cells[5]:GetText(), "good logs", "the note")
    H.eq(p.grid.rows[1].who, "Newest", "right-click: the game's menu for them")
    H.eq(p.workLines[2]:GetText(), "Trade  3 / 2", "what works: the best channel")
    H.eq(p.list.right:GetText(), "2 on the list", "how many")
    -- typed
    K.Go("raiders")
    K.Go("recruits")
    H.eq(K.page, "recruits", "typing recruits opens it too")
    _G.NebbinatorAPI = { major = 1, version = 2, Ready = function() error("boom") end, Team = function() end }
    local ok = pcall(K.Paint)
    H.ok(ok, "a broken Nebbinator never breaks the terminal")
    _G.NebbinatorAPI = nil
    K.Hide()
    _G.GetNumGuildMembers, _G.GetGuildRosterInfo = realNum, realInfo
    X._ranksDirty = true
end

--=============================================================================
-- FOREVER 1.0: ONE OPTIONS HOME (Arn, 7 Nov: "when they open the options, they go to add-ons ... they'll just see
-- BiS> ... click into that add-on"). Every extra a new install starts with OFF has a switch here, and every switch
-- runs the same function as its slash command. No minimap button - BiS Guild never had one.
--=============================================================================
H.section("Forever 1.0: the options window and the BiS> page")
do
    local O, T, L, C = NS.Opt, _G.BiSTheme, NS.Login, NS.Copy
    H.ok(T.OPTIONS_MINOR and T.OPTIONS_MINOR >= 4 and T.Options, "the shared options kit loaded")
    local f = O.Build()
    H.ok(f and f:GetName() == "BiSGuildOptions" and not f:IsShown(), "the window builds, named, and starts hidden")
    H.eq(O.Build(), f, "built once")
    local rowsBy = {}
    for _, r in ipairs(f.rows) do if r.opt then rowsBy[r.opt.key] = r end end
    -- every quiet-start extra has a visible switch, and the channel's
    for _, key in ipairs({ "logins", "versionNote", "comm" }) do
        H.ok(rowsBy[key] and rowsBy[key].opt.kind == "toggle", "a switch for " .. key)
    end
    H.ok(rowsBy.commShare == nil and O.SetShare == nil, "no 'share my spot' row (LibBiSComm minor 22 retired the sharing)")
    for key in pairs(NS.QUIET) do H.ok(rowsBy[key] ~= nil, "quiet-start key " .. key .. " can be switched on in the window") end
    H.ok(rowsBy.terminal and rowsBy.terminal.opt.kind == "button", "and a button to the terminal")
    H.ok(math.abs(f:GetWidth() / f:GetHeight() - 1.43) < 0.02, "the family's 1.43:1",
         ("%d x %d"):format(f:GetWidth(), f:GetHeight()))
    -- every clickable row pops under the mouse (the standing rule): the kit hooks the row and its control
    H.ok(rowsBy.logins.hoverable and rowsBy.logins.lit and rowsBy.logins.bar, "rows pop under the mouse (wash + bar)")
    rowsBy.logins:Fire("OnEnter")       -- its script, then the kit's hook
    H.ok(rowsBy.logins.lit:GetAlpha() > 0 and rowsBy.logins.bar:GetAlpha() == 1, "and light up when hovered")
    rowsBy.logins.ctl._scripts.OnEnter(rowsBy.logins.ctl)
    H.ok(rowsBy.logins.ctl.wash:GetAlpha() > 0, "its box too")

    -- a switch does what its slash command does (earlier sections switched dots and logins on, as a player would)
    _G.SlashCmdList.BISGUILD("logins off")
    f:Paint()
    H.ok(not rowsBy.logins.ctl.on and not rowsBy.versionNote.ctl.on,
         "a new install: the two extras paint off")
    L.waiting = { { name = "Kio Alpha", key = "kio alpha" } }
    rowsBy.logins.ctl:Click()
    H.ok(_G.BiSGuildDB.logins == true and L.On(), "logins: on from the window")
    rowsBy.logins.ctl:Click()
    H.ok(_G.BiSGuildDB.logins == false and #L.waiting == 0, "off: and whoever was waiting goes with the window")
    rowsBy.versionNote.ctl:Click()
    H.ok(_G.BiSGuildDB.versionNote == true and C.NoteOn(), "the newer-version note: on from the window")
    _G.SlashCmdList.BISGUILD("note off")
    H.ok(_G.BiSGuildDB.versionNote == false and not C.NoteOn(), "/bisg note off: the same switch")
    f:Paint()
    H.ok(not rowsBy.versionNote.ctl.on, "and the window shows it")
    rowsBy.comm.ctl:Click()
    H.ok(not lib:Enabled() and _G.BiSGuildDB.comm == false, "the BiS channel: off from the window, and saved at once")
    rowsBy.comm.ctl:Click()
    H.ok(lib:Enabled() and _G.BiSGuildDB.comm == true, "and on again")
    rowsBy.terminal.ctl:Click()
    H.ok(NS.K.frame and NS.K.frame:IsShown(), "the terminal button opens the terminal")
    NS.K.Hide()

    -- the BiS> page: the game's Settings panel stood in as Forever's does where it matters (BiSTheme/dev/tests.lua
    -- section 10): a subcategory needs a REGISTERED parent, an unknown id opens nothing, categories answer GetID
    H.eq(O.Register(), nil, "no game options panel: no page, no error")
    local reg, opened, nextId = {}, {}, 0
    local function Category(name)
        nextId = nextId + 1
        local c = { name = name, id = nextId }
        function c:GetID() return self.id end
        reg[c.id] = c
        return c
    end
    _G.Settings = {
        RegisterCanvasLayoutCategory = function(frame, name) local c = Category(name) c.frame = frame return c, {} end,
        RegisterAddOnCategory = function(c) c.addon = true end,
        RegisterCanvasLayoutSubcategory = function(parent, frame, name)
            if not (parent and parent.addon) then error("parent category is not registered") end
            local c = Category(name) c.frame, c.parentCat = frame, parent
            return c, {}
        end,
        OpenToCategory = function(id) if not reg[id] then return false end opened[#opened + 1] = reg[id].name return true end,
    }
    fire("PLAYER_LOGIN")
    local page = T.settingsPages.BiSGuild
    H.ok(page and page.category and page.category.name == "BiS> Guild" and page.category.parentCat.name == "BiS>",
         "at login: BiS> Guild, under the one BiS> entry")
    local spec = page and page.spec or {}
    H.eq(spec.status and spec.status(), "logins off  -  note off", "the front page says what is on")
    H.ok(spec.api and spec.api.name == "BiSGuildAPI" and _G.BiSGuildAPI ~= nil, "and names the API table, which exists")
    H.ok(spec.open and spec.open.label == "the terminal", "the page's big button: the terminal")
    spec.open.func()
    H.ok(NS.K.frame:IsShown(), "which opens it")
    NS.K.Hide()
    -- THE DASHBOARD (Settings minor 3, the family rule - Arn, 8 Nov, of BiS> Tools: "it looks way way better do it
    -- for the other ones"): the page draws itself from the window's own rows and never takes the window in
    H.ok(T.SETTINGS_MINOR == 3 and T.Dashboard, "the kit's Settings minor 3: the whole dashboard")
    H.ok(spec.build and spec.refresh and spec.window == nil, "the page is a dashboard, not the options window in a box")
    f:Hide()
    local parentBefore, scaleBefore = f:GetParent(), f:GetScale()
    -- a spy on the note's setter BEFORE the page is first drawn: the section switch must take this road
    local realSetNote, noteCalls = O.SetNote, 0
    O.SetNote = function(on) noteCalls = noteCalls + 1 return realSetNote(on) end
    T.ShowSettingsPage("BiSGuild")
    H.ok(f:GetParent() == parentBefore and f:GetScale() == scaleBefore and not f:IsShown(),
         "showing the page leaves the options window alone: same parent, same scale, still hidden")
    H.ok(not (page.frame.optBtn and page.frame.optBtn:IsShown()), "no stand-in button: the dashboard is the page")
    local d = page.frame.body.dash
    local titles = {}
    for i, r in ipairs(d and d.rows or {}) do titles[i] = r.entry.title end
    H.eq(table.concat(titles, ", "), "the terminal, guild window tab, SIMS tab, RCLC Shift box, login pop-up, the BiS channel, version note",
         "a row per section down the left")
    H.ok(d.list.head:GetText() == "SECTIONS" and d.selected == "terminal", "the list's title; the terminal picked first")
    for _, r in ipairs(d.rows) do
        H.ok(not r.lamp._all and r.lamp._w == 8 and not r.bar._all and r.bar._w == 3,
             "a row's lamp and bar are their own size: " .. r.entry.title)
        H.ok(r.entry.desc and #r.entry.desc > 20, "every section says what it is for: " .. r.entry.title)
    end
    -- the guild window's BiS tab is the terminal's own door (J), so it starts on; the extras start off
    H.eq(d.count:GetText(), "2 of 6 on", "how many are on (the guild tab and the BiS channel, a new install's quiet start; SIMS starts off; the RCLC Shift box is off for a non-officer)")
    -- the terminal: no switch of its own, a button to it, its command
    H.ok(not d.detail.switch:IsShown() and d.detail.open:IsShown() and d.detail.none:IsShown(),
         "the terminal: always on, nothing to set, a button to open it")
    H.eq(d.detail.usage:GetText(), "command:  /bisg", "and its command at the foot")
    d.detail.open:Click()
    H.ok(NS.K.frame:IsShown(), "which opens the terminal")
    NS.K.Hide()
    -- pick a section: its words and its switch
    local rowBy = {}
    for _, r in ipairs(d.rows) do rowBy[r.entry.key] = r end
    rowBy.logins:Click("LeftButton")
    H.ok(d.selected == "logins" and d.detail.name:GetText() == "login pop-up" and d.detail.switch:IsShown()
         and not d.detail.switch.on, "click login pop-up: its name, its switch (off)")
    H.eq(d.detail.usage:GetText(), "command:  /bisg logins on | off", "and its slash command")
    -- the big switch: the SAME saved value the options window shows, and the window agrees after its Paint
    d.detail.switch:Click()
    H.ok(_G.BiSGuildDB.logins == true and L.On() and d.detail.switch.on and rowBy.logins.state:GetText() == "ON",
         "the big switch: logins on, saved, the list follows")
    f:Paint()
    H.ok(rowsBy.logins.ctl.on, "the options window's row agrees")
    _G.SlashCmdList.BISGUILD("logins off")
    spec.refresh(page.frame.body)
    H.ok(not d.detail.switch.on and rowBy.logins.state:GetText() == "off", "/bisg logins off: the page shows it on its next paint")
    -- right-click in the list: the logins setter (whoever was waiting goes with the window - only SetLogins does that)
    L.waiting = { { name = "Kio Alpha", key = "kio alpha" } }
    rowBy.logins:Click("RightButton")
    H.ok(_G.BiSGuildDB.logins == true and L.On(), "right-click login pop-up: on")
    rowBy.logins:Click("RightButton")
    H.ok(_G.BiSGuildDB.logins == false and #L.waiting == 0, "and off, through SetLogins: the waiting list went with it")
    -- a section switch goes through the same setter as its slash command
    rowBy.note:Click("LeftButton")
    d.detail.switch:Click()
    H.ok(noteCalls == 1 and _G.BiSGuildDB.versionNote == true and C.NoteOn(), "version note: on, through O.SetNote")
    _G.SlashCmdList.BISGUILD("note off")
    H.ok(noteCalls == 2 and not C.NoteOn(), "/bisg note off: the same O.SetNote")
    O.SetNote = realSetNote
    -- the BiS channel: its own switch, nothing under it since share my spot went (LibBiSComm minor 22, 7 Dec 2026)
    rowBy.comm:Click("LeftButton")
    local commRows = d.pages.comm or {}
    H.ok(d.detail.switch.on and #commRows == 0, "the BiS channel: on, and no share my spot under it", #commRows)
    d.detail.switch:Click()
    H.ok(not lib:Enabled() and _G.BiSGuildDB.comm == false, "channel off from the page: saved")
    rowBy.comm:Click("RightButton")
    H.ok(lib:Enabled() and _G.BiSGuildDB.comm == true, "right-click: on again")
    -- pointing at a section reads its words in the help strip
    rowBy.logins._scripts.OnEnter(rowBy.logins)
    H.eq(d.help.text:GetText(), rowBy.logins.entry.desc, "a list row pops and reads its words")
    rowBy.logins._scripts.OnLeave(rowBy.logins)
    -- an open options window is repainted when the page changes something
    f:Show()
    rowBy.logins:Click("RightButton")
    H.ok(_G.BiSGuildDB.logins == true and rowsBy.logins.ctl.on, "the window, open, repaints when the page flips a switch")
    rowBy.logins:Click("RightButton")
    f:Hide()
    H.ok(f:GetParent() == parentBefore and f:GetScale() == scaleBefore, "the options window was never re-parented")
    T.HideSettingsPage("BiSGuild")
    H.ok(not f:IsShown() and f:GetParent() == parentBefore, "leaving the page gives nothing back - nothing was taken")
    local before = #opened
    _G.SlashCmdList.BISGUILD("options")
    H.ok(f:IsShown() and #opened == before, "/bisg options opens the options window itself, not the game's options")
    f:Hide()
    H.ok(T.OpenSettings("BiSGuild") and opened[#opened] == "BiS> Guild", "(the family's OpenSettings still reaches the page)")
    _G.Settings = nil
    T.settingsPages.BiSGuild.category = nil
    _G.SlashCmdList.BISGUILD("options")
    H.ok(f:IsShown(), "without the game's panel too")
    f:Hide()
    T.settingsRoot, T.settingsPages, T.settingsOrder = nil, {}, {}

    -- NO MINIMAP BUTTON (BiS Guild never had one; /bisg and the BiS> page are the doors)
    H.ok(not listed("Libs/BiSTheme/Minimap.lua") and T.Minimap == nil, "no minimap button: the kit is not even loaded")
    -- and still no fingerprint of BiS Guild's own (dropped 18 Oct): the kit's help strip may name the build at rest
    H.ok(NS.BUILD == nil and bytes(ROOT .. "/Core/Build.lua") == nil, "BiS Guild carries no build fingerprint of its own")
    _G.SlashCmdList.BISGUILD("help")
end

--=============================================================================
-- THE GUILD WINDOW'S BiS TAB (3 Dec 2026, Core/GuildTab.lua). Arn: "we just become tabs inside that window", "J is
-- the key", and from the sketch page: "defualt to A toggle option for C". The window as the probe measured it: J opens
-- CommunitiesFrame, 814 x 426, its side tabs chained down its right edge (Chat, Roster, Benefits hidden, Info).
H.section("the guild window's BiS tab: A at the window's size, C behind its switch")
do
    local K, GT, O, db = NS.K, NS.GT, NS.Opt, _G.BiSGuildDB
    local fighting = false
    local keepICL, keepHide, keepSV = rawget(_G, "InCombatLockdown"), rawget(_G, "HideUIPanel"), rawget(_G, "issecretvalue")
    _G.InCombatLockdown = function() return fighting end
    _G.HideUIPanel = function(fr) fr:Hide() end
    local win = CreateFrame("Frame", "CommunitiesFrame", UIParent)
    win:SetSize(814, 426)
    win:Hide()
    local blizz = {}
    local function tab(key, prev, shown)
        local t = CreateFrame("CheckButton", nil, win, "CommunitiesFrameTabTemplate")
        t:SetSize(48, 48)
        if prev then t:SetPoint("TOP", prev, "BOTTOM", 0, -20) else t:SetPoint("TOPLEFT", win, "TOPRIGHT", 0, -36) end
        -- Blizzard's own click: its page, its tab lit and the others dark
        t:SetScript("OnClick", function(self) for _, o in ipairs(blizz) do o:SetChecked(o == self) end end)
        if not shown then t:Hide() end
        win[key] = t
        blizz[#blizz + 1] = t
        return t
    end
    local chat = tab("ChatTab", nil, true)
    local roster = tab("RosterTab", chat, true)
    local benefits = tab("GuildBenefitsTab", roster, false)
    local info = tab("GuildInfoTab", benefits, true)
    -- FOREVER'S OWN 4TH TAB (Arn's shot, 3 Dec: "Preferred Play Settings", under Info) - a key we do not know
    local play = tab("SomeForeverTab", info, true)
    win.SomeForeverTab = nil
    -- the window's chat input box: a child far above the window itself (it covered our last row in Arn's shot)
    local chatBox = CreateFrame("EditBox", nil, win)
    chatBox:SetFrameLevel(400)
    -- the chat's scrollbar ON A HIGHER LAYER than the window (probe "white mark #3", 3 Dec: CommunitiesFrame.Chat.ScrollBar
    -- strata HIGH lvl 3, its thumb lvl 6, the window MEDIUM) - Ellesmere paints the thumb a 4px white strip, Arn's mark
    local chatPage = CreateFrame("Frame", nil, win)
    chatPage:SetFrameLevel(3)
    local chatBar = CreateFrame("Frame", nil, chatPage)
    chatBar:SetFrameStrata("HIGH")
    chatBar:SetFrameLevel(3)
    local chatThumb = CreateFrame("Button", nil, CreateFrame("Frame", nil, chatBar))
    chatThumb:SetFrameLevel(6)
    local RANK = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
    local function over(a, b)      -- a drawn over b: the higher layer wins, then the higher level
        local ra, rb = RANK[a:GetFrameStrata()], RANK[b:GetFrameStrata()]
        if ra ~= rb then return ra > rb end
        return a:GetFrameLevel() > b:GetFrameLevel()
    end
    -- EllesmereUI skins the window (Arn runs it): our tab dresses like its tabs
    local keepEll = rawget(_G, "EllesmereUI")
    _G.EllesmereUI = {}
    H.ok(GT.host == nil, "nothing attached before the game's guild window loads")
    fire("ADDON_LOADED", "Blizzard_Communities")
    _G.EllesmereUI = keepEll
    local t = GT.tab
    H.ok(t and t:GetParent() == win and t:IsShown(), "Blizzard_Communities loaded: a BiS tab on the guild window itself")
    local p = t and t._points[#t._points] or {}
    H.ok(p.rel == play and p.point == "TOP" and p.relPoint == "BOTTOM" and p.x == 0 and p.y == -20,
         "under the LAST tab showing - Forever's own 4th, a key we never knew - the same step down as the window's own",
         tostring(p.point) .. " " .. tostring(p.y))
    play:Hide()
    p = t._points[#t._points]
    H.ok(p.rel == info and p.y == -20, "that one hidden: ours moves up under Info (not the hidden Benefits)")
    play:Show()
    H.ok(t._points[#t._points].rel == play, "and back under it when it shows")
    local icon = rawget(t, "Icon")
    H.ok(t.ellBox and icon and icon._coord and icon._coord[1] == 0.12, "with Ellesmere: our tab is a square icon in a dark box, like its tabs")
    do  -- the tooltip: beside OUR tab, level with it, and named as the family names it
        local real, got = _G.GameTooltip, {}
        _G.GameTooltip = { SetOwner = function(_, o, a) got.owner, got.anchor = o, a end, ClearAllPoints = function() end,
            SetPoint = function(_, p, rel, rp) got.point, got.rel, got.rp = p, rel, rp end,
            SetText = function(_, s) got.text = s end, Show = function() got.shown = true end, Hide = function() end }
        t._scripts.OnEnter(t)
        _G.GameTooltip = real
        H.ok(got.owner == t and got.anchor == "ANCHOR_NONE" and got.point == "LEFT" and got.rel == t and got.rp == "RIGHT",
             "hover: the tooltip sits beside our tab, not up level with the tab above it", tostring(got.anchor))
        H.eq(got.text, "BiS> Guild", "and says BiS> Guild")
    end

    -- J: the window opens on Blizzard's own page; our tab waits
    db.tabOpen, db.tabGrow, db.guildTab = nil, nil, nil
    K.Show("raiders")                                    -- the window of its own is open too
    K.full = K.frame        -- (an earlier section built a second one and put the first back: one, as in the game)
    local full = K.full
    win:Show()
    chat:Click()
    H.ok(not GT.panel:IsShown() and full:IsShown(), "J opens the window on Blizzard's page; nothing of ours over it")
    t:Click()
    local term = GT.term
    H.ok(GT.panel:IsShown() and term and term:IsShown() and K.frame == term, "our tab: the terminal fills the window")
    H.eq(term and (term.W .. " x " .. term.H), "806 x 398", "at the window's own size, inside its edge, under its title")
    H.ok(over(GT.panel, chatBox), "over everything in the window, its chat box too",
         GT.panel:GetFrameLevel() .. " vs " .. chatBox:GetFrameLevel())
    H.ok(over(GT.panel, chatThumb) and over(term, chatThumb),
         "over the chat's scrollbar too, which sits on a higher layer than the window (the white mark, Arn 3 Dec)",
         GT.panel:GetFrameStrata() .. " " .. GT.panel:GetFrameLevel() .. " vs " .. chatThumb:GetFrameStrata() .. " " .. chatThumb:GetFrameLevel())
    H.eq(GT.panel:GetFrameStrata(), "HIGH", "on the highest layer used inside the window, no higher (pop-ups and menus stay over it)")
    local bgTex = term._regions and term._regions[1]
    H.ok(bgTex and bgTex._color and bgTex._color[4] == 1, "docked, the terminal is fully solid - nothing of the page under it shows",
         bgTex and bgTex._color and bgTex._color[4])
    H.ok(t:GetChecked() and not chat:GetChecked(), "our tab lit, Chat dark")
    local edge = t.ellBox and t.ellBox.lines and t.ellBox.lines[1]
    H.ok(edge and edge._color and edge._color[1] > 0.5, "with Ellesmere's look: our open tab wears a light edge")
    H.ok(not full:IsShown(), "one terminal at a time: the window of its own steps aside")
    H.ok(not term.cmd:HasFocus(), "the keyboard stays the player's - J must still close the window")
    H.ok(term:IsMouseWheelEnabled() and GT.panel:IsMouseWheelEnabled() and pcall(term._scripts.OnMouseWheel, term, -1),
         "the wheel stops at our page: the chat under it never scrolls (its scrollbar faded in over our rows)")
    H.ok(term.docked and term.con == nil and term.head == nil and term._scripts.OnDragStart == nil,
         "docked: no prompt, no drag - the guild window's title and X are the ones")
    K.Show("bosses")
    H.ok(K.frame == term and term.pages.bosses:IsShown() and not full:IsShown(), "/bisg with the tab open: it goes to the tab")

    -- EVERY PAGE FITS: panels inside the page, rows inside their panel, lines inside their box - at both sizes
    local function under(fr, root)
        local up = fr
        while up do if up == root then return true end up = up._parent end
        return false
    end
    local function fits(root, what)
        local bodyH, bad, n = root.bodyH, {}, 0
        for _, fr in ipairs(H.frames) do
            local pt = fr._points and fr._points[1]
            if pt and fr.w and fr.h and under(fr, root) then
                n = n + 1
                if pt.x < 0 or pt.x + fr.w > root.W + 1 or -pt.y + fr.h > bodyH + 1 then
                    bad[#bad + 1] = ("panel %s at %d,%d is %d x %d"):format(fr.title and fr.title:GetText() or "?", pt.x, pt.y, fr.w, fr.h)
                end
            elseif pt and fr.cells and fr._parent and fr._parent.h and under(fr, root) then
                local par = fr._parent
                n = n + 1
                if -pt.y + K.ROW > par.h - (par.reserve or 0) - 4 + 0.5 or pt.x + fr._w > par.w + 2 then
                    bad[#bad + 1] = ("a row of %s at %d is %d wide, the panel %d x %d"):format(
                        par.title and par.title:GetText() or "?", pt.y, fr._w, par.w, par.h)
                end
            end
        end
        for _, fs in ipairs(H.labels) do
            local par, pt = fs._parent, fs._points and fs._points[1]
            if pt and par and par.h and pt.point == "TOPLEFT" and under(par, root) then
                n = n + 1
                if -(pt.y or 0) + (fs._size or 12) > par.h + 1 then
                    bad[#bad + 1] = ("a line of %s at %d, the panel is %d tall"):format(
                        par.title and par.title:GetText() or "?", pt.y or 0, par.h)
                end
            end
        end
        H.ok(n > 50, what .. ": measured something", n)
        H.ok(#bad == 0, what .. ": every panel, row and line inside", table.concat(bad, "; "))
    end
    -- every source's table, built (each is made the first time it shows)
    for _, t in ipairs({ term, full }) do
        for mode in pairs(NS.Team.MODES) do t.pages.raiders:Table(mode) end
        for kind in pairs(NS.LootTab.COLS) do t.pages.loot:Table(kind) end
    end
    fits(term, "docked 806 x 398")
    fits(full, "the window of its own, " .. K.W .. " x " .. K.H)
    local rows = #term.pages.raiders:Table("own").grid.rows
    H.ok(rows >= 13 and rows < K.LIST_ROWS, "docked: the raiders list shows what fits and scrolls the rest", rows)
    H.eq(#full.pages.raiders:Table("own").grid.rows, K.LIST_ROWS - 2, "the window of its own: its rows, less the sort words' row")
    H.eq(#full.pages.raider.consLines .. "/" .. #full.pages.raider.lootLines .. "/" .. #full.pages.boss.nightLines,
         "6/14/16", "and every line of its cards")
    H.eq(#full.pages.raider.gear.rows, #NS.S.SLOTS, "and every gear slot")
    -- docked, the card's room is shared out: consumes and loot each keep a few lines, not one starved for the other
    local rc = term.pages.raider
    H.ok(#rc.consLines >= 4 and #rc.lootLines >= 4, "docked card: consumes and loot each show four lines or more",
         #rc.consLines .. " / " .. #rc.lootLines)
    -- the roster's rows stop above its INVITE ONLINE button (20 tall, 8 up from the panel's foot)
    local ro = term.pages.roster
    local lastRow = ro.grid.rows[#ro.grid.rows]
    H.ok(-lastRow._points[1].y + K.ROW <= ro.list.h - 28, "docked roster: the rows end above INVITE ONLINE",
         -lastRow._points[1].y + K.ROW .. " vs " .. (ro.list.h - 28))
    -- every page draws, docked
    for _, page in ipairs({ "raiders", "report", "bosses", "roster", "recruits" }) do
        local ok, err = pcall(K.Go, page)
        H.ok(ok and term.pages[page]:IsShown(), "docked, the " .. page .. " page draws", err)
    end
    local who = next(NS.S.Cards())
    if who then
        local ok, err = pcall(K.Go, who .. " <raider>")
        H.ok(ok and term.pages.raider:IsShown(), "docked, a raider's card draws", err)
        local gear = term.pages.raider.gear
        H.ok(#gear.rows < #NS.S.SLOTS and gear.total == #NS.S.SLOTS, "its gear slots scroll in the shorter armory",
             #gear.rows .. " of " .. tostring(gear.total))
    end
    local boss = next(NS.S.Bosses())
    if boss then
        local ok, err = pcall(K.Go, boss .. " <boss>")
        H.ok(ok and term.pages.boss:IsShown(), "docked, a boss page draws", err)
    end
    -- a panel's note never runs into its title: pinned to the title's end, the client cuts it short (Arn's shot: the
    -- docked ROSTER page's "PASTE A ROSTER" printed through "names, a list, a table, Raid-Helper's JSON")
    local notes, loose = 0, {}
    for _, fr in ipairs(H.frames) do
        if fr.title and fr.right and fr.w and under(fr, term) then
            notes = notes + 1
            local pinned = false
            for _, pt in ipairs(fr.right._points or {}) do
                if pt.rel == fr.title and pt.point == "TOPLEFT" and pt.relPoint == "TOPRIGHT" then pinned = true end
            end
            if not pinned then loose[#loose + 1] = fr.title:GetText() end
        end
    end
    H.ok(notes > 10 and #loose == 0, "every panel's note is pinned to the end of its title", table.concat(loose, ", "))
    K.Go("raiders")

    -- Blizzard's tabs take the window back
    play:Click()
    H.ok(not GT.panel:IsShown() and play:GetChecked(), "Forever's own tab clicked: ours hides too")
    t:Click()
    roster:Click()
    H.ok(not GT.panel:IsShown() and not term:IsShown() and roster:GetChecked() and not t:GetChecked(),
         "Roster clicked: ours hides, theirs is lit")
    H.ok(K.frame ~= term and db.tabOpen == false, "the terminal is the window of its own again; J opens on theirs next")
    H.ok(edge and edge._color[1] == 0, "and our tab's edge goes dark again")
    -- the window opens where you left it
    t:Click()
    win:Hide()
    H.ok(not GT.panel:IsShown() and db.tabOpen == true, "closed on our tab: ours goes with it, remembered")
    win:Show()
    H.ok(GT.panel:IsShown() and K.frame == GT.term, "J again: the window opens on our tab")
    -- /bisg toggles it shut, the way J does
    K.Toggle()
    H.ok(not win:IsShown() and db.tabOpen == false and K.frame ~= GT.term, "/bisg with the tab open shuts the window")

    -- C: THE WINDOW GROWS, behind its switch, out of a fight
    win:Show()
    t:Click()
    H.eq(win:GetWidth() .. " x " .. win:GetHeight(), "814 x 426", "the grow switch starts off: the window keeps its size")
    O.SetTabGrow(true)
    H.eq(win:GetWidth() .. " x " .. win:GetHeight(), "928 x 671", "grow on: the window opens out round the full terminal")
    H.eq(GT.term.W .. " x " .. GT.term.H, "920 x 643", "and the terminal inside is the full one")
    fits(GT.term, "docked full size")
    H.ok(#GT.term.pages.raiders:Table("own").grid.rows == K.LIST_ROWS - 2 and K.frame == GT.term, "every row, in the window")
    chat:Click()
    H.eq(win:GetWidth() .. " x " .. win:GetHeight(), "814 x 426", "Chat clicked: the window back to its own size")
    fighting = true
    t:Click()
    H.eq(win:GetWidth() .. " x " .. win:GetHeight(), "814 x 426", "in a fight it does not grow")
    H.eq(GT.term.W .. " x " .. GT.term.H, "806 x 398", "and the tab opens at the window's size")
    chat:Click()
    fighting = false
    t:Click()
    fighting = true
    chat:Click()
    H.eq(win:GetWidth(), 928, "grown, then left in a fight: it waits")
    fighting = false
    fire("PLAYER_REGEN_ENABLED")
    H.eq(win:GetWidth() .. " x " .. win:GetHeight(), "814 x 426", "and goes back when the fight ends")
    O.SetTabGrow(false)

    -- a size the client keeps secret (inside an instance): the window's measured size, no growing
    local SECRET = {}
    _G.issecretvalue = function(v) return rawequal(v, SECRET) end
    local keepW = win.GetWidth
    win.GetWidth = function() return SECRET end
    O.SetTabGrow(true)
    local ok, err = pcall(t.Click, t)
    H.ok(ok and GT.term and GT.term.W == 806 and not GT.grown, "a secret size: the probe's size, and no growing", err)
    chat:Click()
    win.GetWidth = keepW
    O.SetTabGrow(false)
    _G.issecretvalue = keepSV

    -- the switch, and the window's small mode
    O.SetGuildTab(false)
    H.ok(not t:IsShown(), "tab off: it leaves the window")
    O.SetGuildTab(true)
    H.ok(t:IsShown(), "on again: back in the window")
    t:Click()
    chat:Hide() roster:Hide() info:Hide() play:Hide()
    H.ok(not t:IsShown() and not GT.panel:IsShown(), "no side tabs showing (the window's small mode): ours goes too")
    chat:Show() roster:Show() info:Show() play:Show()
    H.ok(t:IsShown(), "and comes back with them")
    local rowsOf = {}
    for _, r in ipairs(O.Rows()) do rowsOf[r.key] = r end
    H.ok(rowsOf.guildTab and rowsOf.tabGrow and rowsOf.guildTab.get() == true and rowsOf.tabGrow.get() == false,
         "both switches in the options window: the tab on, the grow off")
    _G.SlashCmdList.BISGUILD("grow on")
    H.ok(db.tabGrow == true, "/bisg grow on")
    _G.SlashCmdList.BISGUILD("grow off")
    _G.SlashCmdList.BISGUILD("tab off")
    H.ok(db.guildTab == false and not t:IsShown(), "/bisg tab off")
    _G.SlashCmdList.BISGUILD("tab on")

    win:Hide()
    db.tabOpen = nil
    _G.InCombatLockdown, _G.HideUIPanel = keepICL, keepHide
    if K.frame and K.frame.docked then K.frame = K.full end
end

H.section("SIMS: loot council's tab, test numbers until the box's sims arrive (7 Dec)")
do
    local K, SM, db = NS.K, NS.Sims, NS.DB()
    local keep = { TDP = _G.TooltipDataProcessor, Enum = _G.Enum, CI = _G.C_Item, GII = _G.GetItemInfo,
                   shift = _G.IsShiftKeyDown, N = _G.GetNumGroupMembers, IR = _G.IsInRaid, GUN = _G.GetUnitName,
                   neck = _G.INVTYPE_NECK, sims = _G.BiSGuildSims }
    local f = K.Show()
    H.ok(db.sims == nil and not SM.On(), "a new install: the SIMS tab is off")
    H.ok(not f.keys.sims:IsShown(), "off: no SIMS tab in the terminal")
    H.eq((K.Parse("sims", {}, {})), nil, "off: typing sims opens nothing")

    -- the client's tooltip post call (Forever has it: EllesmereUI and Gargul hook items this way)
    local post = {}
    _G.TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn) post[kind] = fn end }
    _G.Enum = { TooltipDataType = { Item = 0 } }
    SM.hooked = nil
    H.eq(SM.Hook(), "post call", "hooked once, through the client's tooltip post call")
    H.eq(SM.Hook(), "post call", "and never twice")
    local lines = {}
    local tip = { AddLine = function(_, t) lines[#lines + 1] = t end,
                  AddDoubleLine = function(_, a, b) lines[#lines + 1] = a .. " | " .. b end, Show = function() end,
                  GetName = function() return "GameTooltip" end }
    -- the client's answers for gear and not gear (classID 4 = armour); names only for the cached ones
    _G.C_Item = {
        GetItemInfoInstant = function(id)
            if id == 18404 or id == 777 then return id, "Armor", "Misc", "INVTYPE_NECK", 1, 4, 0 end
            if id == 555 then return id, "Container", "Bag", "INVTYPE_BAG", 1, 1, 0 end   -- worn, but not gear
            return id, "Consumable", "Potion", "", 1, 0, 1
        end,
        GetItemInfo = function(id)
            if id == 18404 then return "Onyxia Tooth Pendant", nil, 4, 60, 60, "Armor", "Misc", 1, "INVTYPE_NECK" end
            return nil
        end,
    }
    _G.INVTYPE_NECK = "Neck"
    _G.IsShiftKeyDown = function() return false end
    post[0](tip, { id = 18404 })
    H.eq(#lines, 0, "switched off: no tooltip is touched")

    _G.SlashCmdList.BISGUILD("sims on")
    H.ok(SM.On() and f.keys.sims:IsShown(), "/bisg sims on: the tab is there")
    local first = f.keys.raiders:OffsetFor("TOPLEFT")
    local last = f.keys.settings:OffsetFor("TOPLEFT") + f.keys.settings:GetWidth()
    H.ok(math.abs(first - (K.W - last)) <= 1 and first >= 8, "with SIMS, still centred and inside: " .. first)
    -- eight words in 56 px: the longest, RECRUITS, still fits its key
    for key, b in pairs(f.keys) do
        if b:IsShown() then
            H.ok((b.fs:GetStringWidth() or 0) <= b:GetWidth() - 4, "the " .. key .. " key's word fits it",
                 (b.fs:GetStringWidth() or 0) .. " in " .. b:GetWidth())
        end
    end
    -- WHERE retired 7 Dec 2026 (Arn: "people have map addons already"): no tab, no page, nothing typed opens it
    H.ok(f.keys.where == nil and f.pages.where == nil and NS.Where == nil, "no WHERE tab or page")
    H.eq((K.Parse("where", {}, {})), nil, "typing where opens nothing")
    H.eq(table.concat(K.TAB_ORDER, " "), "raiders raids loot sims roster settings", "six tabs (23 Dec: BOSSES in RAIDS, RECRUITS in ROSTER)")
    -- the world-map dots went the same day ("open maps already does that"): no module, no switch; the API's courtesy
    -- check (v3) stays and says off, so any map addon may draw the guild
    local okD, whyD = BiSGuildAPI.MapDots()
    H.ok(NS.Pins == nil and NS.Opt.SetDots == nil and okD == false and whyD == "off", "no world-map dots; MapDots says off")
    post[0](tip, { id = 18404 })
    H.eq(#lines, 0, "on, but the page is not showing: tooltips untouched")

    f.keys.sims:Click()
    local p = f.pages.sims
    H.eq(K.page, "sims", "the tab opens its page")
    H.eq(p.itemName:GetText(), "Onyxia Tooth Pendant", "the sample item until one is hovered")
    H.eq(p.itemSlot:GetText(), "Neck", "with its slot")
    H.ok(f.status:GetText():find("TEST NUMBERS", 1, true), "the status line says the numbers are made up", f.status:GetText())

    local rows, source, topDps, topRaid = SM.Rank(18404)
    H.eq(source, "test", "no box numbers yet: the test raid")
    H.eq(#rows, #SM.TEST_RAID, "every test raider listed")
    local ordered = true
    for i = 2, #rows - 1 do if rows[i - 1].score < rows[i].score then ordered = false end end
    H.ok(ordered, "best score first")
    H.ok(rows[#rows].name == "Pug Earner" and rows[#rows].score == nil, "the pug who already has it: last, never scored")
    H.ok(p.grid.rows[1].cells[1]:GetText() == "1" and p.grid.rows[1].cells[2]:GetText() == rows[1].name,
         "row 1 is the best score")
    H.ok(p.grid.rows[#rows].cells[7]:GetText():find("pug, not counted against", 1, true), "the pug's row says why",
         p.grid.rows[#rows].cells[7]:GetText())
    H.eq(p.best.big:GetText(), "+" .. topDps.gain, "BEST DPS box: the biggest gain")
    H.eq(p.bestRaid.big:GetText(), "+" .. topRaid.raid, "BEST RAID DPS box: the biggest raid gain")
    local again, _, top2 = SM.Rank(18404)
    H.ok(top2.name == topDps.name and top2.gain == topDps.gain, "the same numbers every look")
    local other = select(3, SM.Rank(19019))
    H.ok(other.gain ~= topDps.gain or other.name ~= topDps.name, "another item, other numbers")

    -- the score explains: four parts, 25 each
    H.eq((SM.Score({ attend = { 6, 6 }, cons = "flask", ench = 0, gap = "large" }, 40, 40)), 100, "everything right: 100")
    H.eq((SM.Score({ attend = { 3, 6 }, cons = "none", ench = 0, gap = "none" }, 20, 40)), 25,
         "half the best gain, half the nights, nothing else: 25")
    local _, parts = SM.Score({ attend = { 6, 6 }, cons = "elixir", ench = 1, gap = "small" }, 40, 40)
    H.ok(math.abs(parts.con - 0.45) < 1e-9, "elixirs with one enchant missing: 0.6 less a quarter")

    -- the tooltip, while the page shows
    lines = {}
    post[0](tip, { id = 18404 })
    H.ok(lines[1] == " " and lines[2]:find("BiS SIMS", 1, true) and lines[2]:find("(test numbers)", 1, true),
         "the tooltip says SIMS and that the numbers are made up", tostring(lines[2]))
    local text = table.concat(lines, "\n")
    H.ok(text:find("\n4%. ") and not text:find("\n5%. "), "four raiders by default")
    H.ok(text:find("Most raid DPS: " .. topRaid.name, 1, true), "and the most raid DPS")
    H.ok(text:find("Pug Earner (pug) already has it", 1, true), "and who already has it from a pug")
    _G.IsShiftKeyDown = function() return true end
    lines = {}
    post[0](tip, { id = 18404 })
    H.ok(table.concat(lines, "\n"):find("\n7%. "), "Shift: every raider")
    _G.IsShiftKeyDown = function() return false end

    -- hovering another item makes it the page's; not gear, or a hidden id, touches nothing
    lines = {}
    post[0](tip, { id = 777 })
    H.ok(SM.item == 777 and p.itemName:GetText() == "item 777", "a hovered item becomes the page's (its name not cached yet)")
    -- the client then fills the "Equipped" boxes beside it, last (7 Dec live: the worn trinket took the page), and
    -- addons read your gear through hidden tooltips of their own (7 Dec live: the worn necklace flashed onto the page)
    for _, nm in ipairs({ "ShoppingTooltip1", "ShoppingTooltip2", "ItemRefShoppingTooltip1", "FojjiScanTooltip", "" }) do
        local cl = {}
        local cmp = { AddLine = function(_, t) cl[#cl + 1] = t end, AddDoubleLine = function(_, a) cl[#cl + 1] = a end,
                      Show = function() end, GetName = function() return nm end }
        post[0](cmp, { id = 18404 })
        H.ok(#cl == 0 and SM.item == 777, "'" .. nm .. "' (not one a person reads): no lines, the page keeps its item")
    end
    -- a clicked chat link opens ItemRefTooltip (chat links show nothing on hover): that one counts
    local rl = {}
    local ref = { AddLine = function(_, t) rl[#rl + 1] = t end, AddDoubleLine = function(_, a) rl[#rl + 1] = a end,
                  Show = function() end, GetName = function() return "ItemRefTooltip" end }
    post[0](ref, { id = 18404 })
    H.ok(#rl > 0 and SM.item == 18404, "a clicked chat link: lines on it, and it takes the page")
    post[0](tip, { id = 777 })
    lines = {}
    post[0](tip, { id = 999 })
    H.ok(#lines == 0 and SM.item == 777, "a potion is not gear: nothing added, the page keeps its item")
    post[0](tip, { id = 555 })
    H.ok(#lines == 0 and SM.item == 777, "a bag goes in a slot but is not gear: nothing either")
    _G.issecretvalue = function(v) return v == 18404 end
    post[0](tip, { id = 18404 })
    H.ok(#lines == 0 and SM.item == 777, "a secret item id: nothing")
    _G.issecretvalue = nil

    -- the box's numbers win, and only raiders in your raid count
    NS.Books().sims, SM._imported = nil, nil
    _G.BiSGuildSims = { v = 1, at = 1796600000, from = "Arn", raiders = {
        Alice = { class = "MAGE", attend = { 6, 6 }, cons = "flask", ench = 0, gap = "small", items = { [777] = { 30, 45 } } },
        Bob = { class = "WARRIOR", attend = { 4, 6 }, cons = "elixir", ench = 0, gap = "large", items = { [777] = { 20, 20 } } },
        Carl = { class = "ROGUE", attend = { 6, 6 }, cons = "flask", ench = 0, gap = "large", items = { [777] = { 50, 50 } } },
    } }
    _G.GetNumGroupMembers, _G.IsInRaid = function() return 2 end, function() return false end
    _G.GetUnitName = function(unit) return unit == "player" and "Alice" or (unit == "party1" and "Bob") or nil end
    local real, rsrc = SM.Rank(777)
    H.ok(rsrc == "sims" and #real == 2, "the box's numbers, only for the two in your group (Carl is not)")
    K.Go("sims")
    H.ok(f.status:GetText():find("from Arn", 1, true), "the status line says whose numbers", f.status:GetText())
    _G.GetNumGroupMembers = function() return 0 end
    H.eq(#SM.Rank(777), 3, "in no group: everyone with numbers")

    -- HEALERS (22 Dec, Arn: "add healers too"): healing power points, ranked among healers, never called DPS
    NS.Books().sims, SM._imported = nil, nil
    _G.BiSGuildSims = { v = 1, at = 1796600100, from = "aigen", raiders = {
        Alice = { class = "MAGE", attend = { 6, 6 }, cons = "flask", ench = 0, gap = "small", items = { [777] = { 12, 12 }, [888] = { 9, 9 } } },
        Hana = { class = "PRIEST", score = "heal", attend = { 6, 6 }, cons = "flask", ench = 0, gap = "small",
                 items = { [777] = { 71, 71 }, [888] = { 30, 30 } } },
        Hugo = { class = "SHAMAN", score = "heal", attend = { 6, 6 }, cons = "flask", ench = 0, gap = "small",
                 items = { [888] = { 60, 60 } } },
    } }
    local hr, _, hDps, hRaid, hHeal = SM.Rank(777)
    local byName = {}
    for _, r in ipairs(hr) do byName[r.name] = r end
    H.ok(hDps.name == "Alice" and hHeal.name == "Hana", "best DPS and best healer kept apart")
    H.ok(hRaid and hRaid.name == "Alice", "a healer never counts for the most raid DPS")
    H.eq(byName.Alice.parts.sim, 1, "the mage is the best DPS for it, whatever the healer's bigger number")
    H.eq(byName.Hana.parts.sim, 1, "the priest is the best healer for it")
    local _, _, _, _, h888 = SM.Rank(888)
    for _, r in ipairs((SM.Rank(888))) do byName[r.name] = r end
    H.eq(h888.name, "Hugo", "best healer by healing points")
    H.eq(byName.Hana.parts.sim, 0.5, "a healer's gain is scored against the best healer (30 of 60)")
    H.eq(SM.Unit(byName.Hana.r), "healing", "a healer's word is healing")
    H.eq(SM.Unit(byName.Alice.r), "DPS", "everyone else's is DPS")
    SM.item = 777
    K.Go("sims")
    H.eq(p.best.title:GetText(), "BEST DPS", "the left box stays BEST DPS while a DPS raider can use it")
    local healCell
    for _, row in ipairs(p.grid.rows) do
        if row.key == "Hana" then healCell = row.cells[4]:GetText() end
    end
    H.eq(healCell, "+71 heal", "a healer's row says heal after the number")
    local hl = SM.TipLines(777, true) or {}
    local hText = ""
    for _, l in ipairs(hl) do hText = hText .. " " .. l[1] .. " " .. tostring(l[2]) end
    H.ok(hText:find("+71 healing", 1, true) and hText:find("+12 DPS", 1, true) and not hText:find("+71 DPS", 1, true),
         "the tooltip says healing for a healer, DPS for the rest", hText)
    _G.BiSGuildSims.raiders.Alice.items[777] = nil
    NS.Books().sims, SM._imported = nil, nil
    _G.BiSGuildSims.at = 1796600200
    K.Go("sims")
    H.eq(p.best.title:GetText(), "BEST HEALING", "an item only healers have numbers for: the box says BEST HEALING")
    H.eq(p.best.big:GetText(), "+71", "with the best healer's points")
    -- the wire: the healer mark travels, and older copies still take the text
    local hd = SM.Data()
    hd.raiders.Hana.use = { flask = 100, elixir = 0, pot = 50 }
    local hTextW = SM.Encode(hd)
    local hBack = SM.Decode(hTextW, hd.at)
    H.ok(hBack and hBack.raiders.Hana.score == "heal" and hBack.raiders.Hugo.score == "heal" and hBack.raiders.Alice.score == nil
         and hBack.raiders.Hana.use.pot == 50, "healers encode and decode as healers (with their shares)", hTextW:sub(-60))
    H.eq(SM.Encode(hBack), hTextW, "the same text again from what was decoded")
    H.eq(SM.Decode(hTextW:gsub("#HHana", "#HGhost"), hd.at), nil, "a healer not in the copy spoils it")
    local function decode150(s)   -- SM.Decode's split as released in 1.5.0: #U off first, then every raider's pattern
        local from, body = s:match("^([^#]*)#(.*)$")
        if not from then return nil end
        local b = body:match("^(.-)#U(.*)$")
        if b then body = b end
        local n = 0
        for entry in body:gmatch("[^;]+") do
            local name = entry:match("^([^:]+):(%u*)%.(%d+)%.(%d+)%.([fen])%.(%d+)%.([lmsn]):([^:]*):([^:]*)$")
            if not name or name:find("[:;#,%.|/=~]") then return nil end
            n = n + 1
        end
        return n
    end
    H.eq(decode150(hTextW), 3, "a 1.5.0 guildmate still takes a copy with healers in it")
    hd.raiders.Hana.use = nil
    SM.item = nil

    NS.Books().sims, SM._imported = nil, nil
    _G.BiSGuildSims = { v = 2, raiders = {} }
    H.eq(select(2, SM.Rank(777)), "test", "a shape we do not know is not read")

    -- THE FILE IS AN IMPORT: taken into the guild's book once, so an addon update that wipes Data/Sims.lua loses nothing
    local function sample(at, n, items)
        local d = { v = 1, at = at, from = "box", raiders = {} }
        for i = 1, n do
            local r = { class = "MAGE", attend = { i % 7, 6 }, cons = (i % 3 == 0) and "none" or "flask", ench = i % 2,
                        gap = "medium", items = {}, has = {} }
            for j = 1, items do r.items[19000 + j] = { 10 + (i * j) % 40, 12 + (i * j) % 55 } end
            if i == 2 then r.has[19001] = "pug" end
            d.raiders[("Raider%02d Surname"):format(i)] = r
        end
        return d
    end
    NS.Books().sims, SM._imported = nil, nil
    local s1000 = sample(1000, 3, 2)
    _G.BiSGuildSims = s1000
    H.ok(SM.Data() == s1000 and NS.Books().sims == s1000, "a new file goes into the guild's book")
    _G.BiSGuildSims = nil
    H.ok(SM.Data() == s1000, "the file wiped by an update: the book still has them")
    _G.BiSGuildSims = sample(900, 1, 1)
    H.ok(SM.Data() == s1000, "an older file never replaces newer sims")
    local s2000 = sample(2000, 3, 2)
    _G.BiSGuildSims = s2000
    H.ok(SM.Data() == s2000, "a newer file does")
    _G.BiSGuildSims = nil

    -- the text on the wire, and back
    local text = SM.Encode(s2000)
    local back = SM.Decode(text, 2000)
    local same = back and back.from == "box" and back.at == 2000
    for name, r in pairs(s2000.raiders) do
        local b = back and back.raiders[name]
        same = same and b and b.attend[1] == r.attend[1] and b.cons == r.cons and b.ench == r.ench and b.gap == r.gap
            and b.items[19002][1] == r.items[19002][1] and b.items[19002][2] == r.items[19002][2] and b.has[19001] == r.has[19001]
    end
    H.ok(same, "sims encode and decode to the same numbers, pug items included")
    H.eq(SM.Encode(s2000), text, "the same sims are the same text (so the same check number on every PC)")
    local reversed = { v = 1, at = 2000, from = "box", raiders = {} }
    local order = {}
    for name in pairs(s2000.raiders) do order[#order + 1] = name end
    table.sort(order, function(a, b) return a > b end)
    for _, name in ipairs(order) do reversed.raiders[name] = s2000.raiders[name] end
    H.eq(SM.Encode(reversed), text, "whatever order the raiders were added in")
    H.eq(SM.Decode("box#Bad,Name:MAGE.1.6.f.0.m::", 1), nil, "a name with a separator in it is refused")
    local realIG = _G.IsInGuild
    _G.IsInGuild = function() return false end
    _G.BiSGuildSims = s1000
    H.ok(SM.Data() == s1000, "not in a guild: the file is read as it is (no book to keep it in)")
    _G.IsInGuild, _G.BiSGuildSims = realIG, nil
    H.eq(SM.Decode("garbage", 1), nil, "garbage decodes to nothing")
    H.eq(SM.Decode("box#Bad:MAGE.1.6.f.0.q::", 1), nil, "one bad raider spoils the copy")
    local big = sample(1, 25, 40)
    local bigParts = math.ceil(#SM.Encode(big) / NS.X.CHUNK)
    H.say(("   sims for 25 raiders x 40 items: %d characters, %d parts"):format(#SM.Encode(big), bigParts))
    H.ok(bigParts <= SM.MAX_PARTS, "a 25-man raid's sims for 40 items fit the parts limit: " .. bigParts)

    -- the guild channel: officers offer, members ask, one officer answers, everyone takes the same copy
    local X, lib = NS.X, _G.LibBiSComm
    local ROSTER = { { "Kumlust-Dreamscythe", 1 }, { "Bigboss", 0 }, { "Memberguy", 4 } }
    local realNum, realInfo = _G.GetNumGuildMembers, _G.GetGuildRosterInfo
    _G.GetNumGuildMembers = function() return #ROSTER end
    _G.GetGuildRosterInfo = function(i) local r = ROSTER[i] return r[1], "rank", r[2] end
    lib._guildDirty, X._ranksDirty = true, true
    local function drain() for _ = 1, 60 do H.clock = H.clock + 3 H.RunTimers() end end
    local function ours(cmd)
        local out = {}
        for _, w in ipairs(H.wire) do
            if w.channel == "GUILD" and w.msg:find("|GLOG|" .. cmd .. "|", 1, true) then out[#out + 1] = w end
        end
        return out
    end
    local function hear(sender, w) lib:OnMessage("BiS", w.msg, "GUILD", sender) end
    drain()
    H.wire = {}
    X.Announce()
    drain()
    local shave = ours("SHAVE")
    H.ok(shave[1] and shave[1].msg:find("|SHAVE|2000." .. SM.Check(text), 1, true), "an officer offers its sims: time and check",
         shave[1] and shave[1].msg)
    NS.Books().sims, SM._asked = nil, nil
    H.wire = {}
    hear("Memberguy", shave[1])
    drain()
    H.eq(#ours("SWANT"), 0, "a member's offer is not worth asking about")
    hear("Bigboss", shave[1])
    hear("Bigboss", shave[1])                    -- heard twice in the same moment (two officers' offers)
    drain()
    local swant = ours("SWANT")
    H.ok(#swant == 1 and swant[1].msg:find("|SWANT|2000", 1, true), "an officer's newer sims are asked for, once")
    H.wire = {}
    NS.Books().sims, SM._asked = s2000, nil
    hear("Bigboss", shave[1])
    drain()
    H.eq(#ours("SWANT"), 0, "already holding those sims: nothing to ask")
    H.wire = {}
    X.handlers.SWANT("Memberguy", "1234")
    drain()
    H.eq(#ours("SIMS"), 0, "asked for sims we do not hold: no answer")
    ROSTER[1][2] = 4
    X._ranksDirty = true
    X.handlers.SWANT("Memberguy", "2000")
    drain()
    H.eq(#ours("SIMS"), 0, "a member holding them does not answer: nobody would believe it")
    ROSTER[1][2] = 1
    X._ranksDirty = true
    NS.Books().sims = s2000
    H.wire = {}
    X.handlers.SWANT("Memberguy", "2000")
    drain()
    local parts = ours("SIMS")
    local longest = 0
    for _, w in ipairs(parts) do longest = math.max(longest, #w.msg) end
    H.ok(#parts >= 1 and longest <= 250, ("the officer answers in %d part(s), the longest %d characters"):format(#parts, longest))
    NS.Books().sims = nil
    for _, w in ipairs(parts) do hear("Memberguy", w) end
    H.eq(NS.Books().sims, nil, "sims from a member are not taken")
    for _, w in ipairs(parts) do hear("Bigboss", w) end
    local got = NS.Books().sims
    H.ok(got and got.at == 2000 and got.raiders["Raider02 Surname"].has[19001] == "pug", "an officer's sims are taken whole")
    NS.Books().sims = sample(3000, 1, 1)
    for _, w in ipairs(parts) do hear("Bigboss", w) end
    H.eq(NS.Books().sims.at, 3000, "older sims from the channel never replace newer ones")
    NS.Books().sims = nil
    local spliced = {}
    for i, w in ipairs(parts) do spliced[i] = { channel = w.channel, msg = w.msg } end
    spliced[#spliced].msg = spliced[#spliced].msg:gsub("Raider", "Raidor")
    for _, w in ipairs(spliced) do hear("Bigboss", w) end
    H.eq(NS.Books().sims, nil, "a copy that does not match its check number is refused")

    -- in a fight nothing goes out; after it, everything does
    NS.Books().sims = s2000
    local realICL = _G.InCombatLockdown
    _G.InCombatLockdown = function() return true end
    H.wire = {}
    SM.SendSims()
    drain()
    H.eq(#ours("SIMS"), 0, "in a fight the parts wait")
    _G.InCombatLockdown = function() return false end
    drain()
    H.eq(#ours("SIMS"), #parts, "after it they all go")
    _G.InCombatLockdown = realICL
    _G.GetNumGuildMembers, _G.GetGuildRosterInfo = realNum, realInfo
    lib._guildDirty, X._ranksDirty = true, true
    NS.Books().sims, SM._imported, SM._asked = nil, nil, nil

    -- what a tooltip costs: almost nothing with the page closed
    local Cost = dofile("../_bisdev/dev/cost.lua")
    _G.BiSGuildSims = nil
    local nOpen, byOpen = Cost.Count(function() post[0](tip, { id = 18404 }) end)
    H.say(("   cost: one item tooltip with SIMS showing = %d calls (%s)"):format(nOpen, Cost.Top(byOpen, 3)))
    H.ok(nOpen <= 300, "one item tooltip with the page showing stays small: " .. nOpen, Cost.Top(byOpen, 4))

    _G.SlashCmdList.BISGUILD("sims off")
    H.ok(not SM.On() and not f.keys.sims:IsShown() and K.page == "raiders", "/bisg sims off: the tab leaves, back to RAIDERS")
    local nOff = Cost.Count(function() post[0](tip, { id = 18404 }) end)
    H.ok(nOff <= 4, "a tooltip with SIMS off costs " .. nOff .. " calls")
    local rowsOf = {}
    for _, r in ipairs(NS.Opt.Rows()) do rowsOf[r.key] = r end
    H.ok(rowsOf.sims and rowsOf.sims.get() == false, "the switch is in the options window, off")

    _G.TooltipDataProcessor, _G.Enum, _G.C_Item, _G.GetItemInfo = keep.TDP, keep.Enum, keep.CI, keep.GII
    _G.IsShiftKeyDown, _G.GetNumGroupMembers, _G.IsInRaid, _G.GetUnitName = keep.shift, keep.N, keep.IR, keep.GUN
    _G.INVTYPE_NECK, _G.BiSGuildSims = keep.neck, keep.sims
    SM.item, SM.hooked = nil, nil
    db.sims = nil
    K.Hide()
end

H.section("RAIDS: the raid pages' numbers into the book, and night by night to the guild (17 Dec)")
do
    local RD, X, lib = NS.Raids, NS.X, _G.LibBiSComm
    local keep = { num = _G.GetNumGuildMembers, info = _G.GetGuildRosterInfo, raids = _G.BiSGuildRaids,
                   council = _G.BiSGuildCouncil, ICL = _G.InCombatLockdown, IG = _G.IsInGuild }
    local ROSTER = { { "Kumlust", 1 }, { "Bigboss", 0 }, { "Memberguy", 4 } }
    _G.GetNumGuildMembers = function() return #ROSTER end
    _G.GetGuildRosterInfo = function(i) local r = ROSTER[i] return r[1], "rank", r[2] end
    lib._guildDirty, X._ranksDirty = true, true
    local function night(day, who, parse)
        return { id = day .. "-Hyjal Summit", day = day, raid = "Hyjal Summit", start = 1797000000, minutes = 40, kills = 2,
                 wipes = 1, closest = { boss = "Kazrogal", pct = 3.5 },
                 pulls = { { boss = "Rage Winterchill", kill = true, dur = 190 }, { boss = "Kazrogal", kill = false, pct = 3.5, dur = 80 } },
                 awards = { { tag = "MVP", title = "Phase MVP", who = who, cls = "Warlock", line = "77.6 - 100% \"att\" | é" } },
                 players = { { name = who, cls = "Warlock", role = "dps", flask = 1, elixir = 0, pot = 1, kills = 2, deaths = 1,
                               deathList = { { boss = "Kazrogal", by = "Mark of Kaz'rogal", src = "Kazrogal", kill = false } },
                               ff = 3, ffOn = { ["Haden Gorefury"] = 3 }, ffSp = { ["Reeking Miasma"] = 3 },
                               parses = { ["Rage Winterchill"] = parse }, parse = parse, gear = false } } }
    end
    local function pages(at, nights, guild)
        return { v = 1, at = at, from = "aigen", guild = guild or "The Heathens",
                 phases = { { id = "p1", name = "Phase 1", from = "2026-12-08", ends = "2027-04-06", guess = true } },
                 mvp = { phase = "Phase 1", gate = 3, running = { ["Phase MVP"] = { "Kiiz Cristo" } },
                         board = { { name = "Kiiz Cristo", cls = "Warlock", total = 77.6, parts = { perf = 79 } } } },
                 nights = nights, armory = { ["Kiiz Cristo"] = { cls = "Warlock", slots = { HEAD = { id = 22267, e = 2543 } } } },
                 trees = { [265] = { name = "Affliction", nodes = { { id = 1, tid = 2, row = 1, col = 0, max = 5, sp = 18827 } } } } }
    end
    local b = NS.Books()
    b.raids, b.council, RD._imported, RD._councilImported = nil, nil, nil, nil

    -- packing: the same table is the same text, and back
    local n1 = night("2026-12-16", "Kiiz Cristo", 79.5)
    local text = RD.Pack(n1)
    H.ok(not text:find("[^ -~]"), "packed text is plain ASCII (an accent rides as %XX)")
    local back = RD.Unpack(text)
    H.ok(back and back.awards[1].line == n1.awards[1].line and back.players[1].ffSp["Reeking Miasma"] == 3
         and back.pulls[2].pct == 3.5 and back.pulls[1].kill == true and back.players[1].gear == false,
         "a night packs and unpacks to the same numbers, words and true/false")
    H.eq(RD.Pack(back), text, "and packs again to the same text (the same check number on every PC)")
    H.eq(RD.Unpack(text:sub(1, -2)), nil, "a cut-off text unpacks to nothing")
    H.eq(RD.Unpack(text .. "N1;"), nil, "text after the end unpacks to nothing")
    H.eq(RD.Unpack("S99:abc"), nil, "a word longer than the text is refused")
    H.eq(RD.Unpack("return os.exit()"), nil, "code is never run, only read")
    H.eq(RD.Unpack(("["):rep(40) .. ("]"):rep(40)), nil, "too deep is refused")

    -- the files are an import: into this guild's book once, newer wins whole, another guild's never
    local p1000 = pages(1000, { n1 })
    _G.BiSGuildRaids = p1000
    H.ok(RD.Data() == p1000 and b.raids == p1000, "a new raids file goes into the guild's book")
    _G.BiSGuildRaids = nil
    H.ok(RD.Data() == p1000, "the file wiped by an update: the book still has it")
    _G.BiSGuildRaids = pages(900, {})
    H.ok(RD.Data() == p1000, "an older file never replaces newer numbers")
    local p2000 = pages(2000, { night("2026-12-17", "Hav Low", 90), n1 })
    _G.BiSGuildRaids = p2000
    H.ok(RD.Data() == p2000, "a newer file does")
    _G.BiSGuildRaids = pages(3000, {}, "Some Other Guild")
    H.ok(RD.Data() == p2000, "another guild's file is never taken")
    _G.BiSGuildRaids = { v = 2, at = 4000, nights = {} }
    H.ok(RD.Data() == p2000, "a shape we do not know is not read")
    _G.BiSGuildRaids = nil
    H.ok(RD.Status():find("raids from 2026-12-17 - from aigen, 2 nights", 1, true), "the status line", RD.Status())
    local said = {}
    local realPrint = NS.Print
    NS.Print = function(fmt, ...) said[#said + 1] = fmt:format(...) end
    _G.SlashCmdList.BISGUILD("raids")
    NS.Print = realPrint
    H.ok(said[1] and said[1]:find("raids from 2026-12-17", 1, true), "/bisg raids says it", said[1])

    -- the council part: officers only, taken and read
    local c1 = { v = 1, at = 5000, from = "aigen", guild = "The Heathens", roster = { { name = "Kiiz Cristo", att = 4, of = 5 } } }
    ROSTER[1][2] = 4
    X._ranksDirty = true
    _G.BiSGuildCouncil = c1
    H.eq(RD.Council(), nil, "a member's PC never takes the council numbers")
    H.eq(b.council, nil, "not even into the book")
    RD._councilImported = nil
    ROSTER[1][2] = 1
    X._ranksDirty = true
    H.ok(RD.Council() == c1 and b.council == c1, "an officer's PC does")
    ROSTER[1][2] = 4
    X._ranksDirty = true
    H.eq(RD.Council(), nil, "an officer demoted sees nothing, though the book keeps it")
    ROSTER[1][2] = 1
    X._ranksDirty = true
    local realNum = _G.GetNumGuildMembers
    _G.GetNumGuildMembers = function() return 0 end
    X._ranksDirty, RD._councilImported, b.council = true, nil, nil
    H.eq(RD.ImportCouncil(), false, "the roster not in yet: the council file waits")
    H.eq(RD._councilImported, nil, "and is asked again when it is")
    _G.GetNumGuildMembers = realNum
    X._ranksDirty = true
    H.ok(RD.ImportCouncil() and b.council == c1, "the roster in: taken")
    b.council, RD._councilImported = nil, nil
    _G.BiSGuildCouncil = { v = 1, at = 6000, guild = "Some Other Guild", roster = {} }
    H.eq(RD.Council(), nil, "another guild's council file is never taken")
    _G.BiSGuildCouncil = nil

    -- the guild channel: an officer offers, a member asks with what it has, only the missing night goes out
    local function drain() for _ = 1, 400 do H.clock = H.clock + 3 H.RunTimers() end end
    local function ours(cmd)
        local out = {}
        for _, w in ipairs(H.wire) do
            if w.channel == "GUILD" and w.msg:find("|GLOG|" .. cmd .. "|", 1, true) then out[#out + 1] = w end
        end
        return out
    end
    local function hear(sender, w) lib:OnMessage("BiS", w.msg, "GUILD", sender) end
    drain()
    H.wire = {}
    X.Announce()
    drain()
    local rhave = ours("RHAVE")
    H.ok(rhave[1] and rhave[1].msg:find("|RHAVE|2000.2", 1, true), "an officer offers its raid numbers: time and nights",
         rhave[1] and rhave[1].msg)
    H.ok(#ours("RPART") == 0 and not table.concat((function() local t = {} for _, w in ipairs(H.wire) do t[#t + 1] = w.msg end return t end)(), "\n"):find("roster", 1, true),
         "nothing of the council part is on the channel")
    -- a member who has the older copy (one night)
    b.raids, RD._asked, RD._imported = p1000, nil, p2000
    _G.BiSGuildRaids = p2000                          -- RD._imported says it was looked at already
    H.wire = {}
    hear("Memberguy", rhave[1])
    drain()
    H.eq(#ours("RWANT"), 0, "a member's offer is not worth asking about")
    hear("Bigboss", rhave[1])
    hear("Bigboss", rhave[1])
    drain()
    local rwant = ours("RWANT")
    local c16 = RD.Check(RD.Pack(n1))
    H.ok(#rwant == 1 and rwant[1].msg:find("|RWANT|2000|" .. c16, 1, true), "asked once, naming the night it already has",
         rwant[1] and rwant[1].msg)
    -- the officer answers: head + the one missing night
    b.raids, RD._need, RD._asked = p2000, nil, nil
    H.wire = {}
    hear("Memberguy", rwant[1])
    drain()
    local parts = ours("RPART")
    local heads, nights, longest = 0, {}, 0
    for _, w in ipairs(parts) do
        longest = math.max(longest, #w.msg)
        local tag = w.msg:match("|RPART|2000|([HN]%d+)|")
        if tag and tag:sub(1, 1) == "H" then heads = heads + 1 elseif tag then nights[tag] = true end
    end
    local nNights = 0
    for _ in pairs(nights) do nNights = nNights + 1 end
    H.ok(heads >= 1 and nNights == 1 and not nights["N" .. c16] and longest <= 250,
         ("the head and only the missing night (%d parts, longest %d)"):format(#parts, longest))
    -- the member takes them
    b.raids, RD.pool, RD.head, RD._checks = p1000, nil, nil, nil
    for _, w in ipairs(parts) do hear("Memberguy", w) end
    H.ok(b.raids == p1000, "parts from a member are not taken")
    for _, w in ipairs(parts) do hear("Bigboss", w) end
    local got = b.raids
    H.ok(got ~= p1000 and got.at == 2000 and #got.nights == 2 and got.nights[1].players[1].name == "Hav Low"
         and got.nights[2] == n1 and got.mvp.board[1].total == 77.6, "the new copy is whole: the new night, the old one kept, the MVP board")
    H.ok(got.armory == p1000.armory, "Armory cards are not on the wire: the old ones stay")
    H.eq(RD.Status():match("2 nights") ~= nil, true, "and the status line counts them")
    -- older from the channel never replaces newer; a spliced copy is refused
    b.raids, RD.pool, RD.head = pages(3000, {}), nil, nil
    for _, w in ipairs(parts) do hear("Bigboss", w) end
    H.eq(b.raids.at, 3000, "older numbers from the channel never replace newer ones")
    b.raids, RD.pool, RD.head, RD.inbox = p1000, nil, nil, {}
    local spliced = {}
    for i, w in ipairs(parts) do spliced[i] = { channel = w.channel, msg = w.msg } end
    spliced[#spliced].msg = spliced[#spliced].msg:gsub("a", "o")
    for _, w in ipairs(spliced) do hear("Bigboss", w) end
    H.ok(b.raids == p1000, "a copy that does not match its check number is refused")
    -- a member with nothing at all gets everything
    b.raids, RD.pool, RD.head, RD.inbox, RD.sent, RD._need = p2000, nil, nil, {}, {}, nil
    H.wire = {}
    X.handlers.RWANT("Memberguy", "2000", "")
    drain()
    local all = ours("RPART")
    b.raids, RD._imported = nil, p2000
    for _, w in ipairs(all) do hear("Bigboss", w) end
    H.ok(b.raids and #b.raids.nights == 2 and b.raids.nights[2].players[1].parse == 79.5, "a member with no copy gets every night")
    -- in a fight nothing goes out
    b.raids, RD.sent, RD._need = p2000, {}, nil
    _G.InCombatLockdown = function() return true end
    H.wire = {}
    X.handlers.RWANT("Memberguy", "2000", "")
    drain()
    H.eq(#ours("RPART"), 0, "in a fight the parts wait")
    _G.InCombatLockdown = function() return false end
    drain()
    H.eq(#ours("RPART"), #all, "after it they all go")
    -- a member never answers
    ROSTER[1][2] = 4
    X._ranksDirty, RD.sent, RD._need = true, {}, nil
    H.wire = {}
    X.handlers.RWANT("Memberguy", "2000", "")
    drain()
    H.eq(#ours("RPART"), 0, "a member holding them does not answer: nobody would believe it")
    ROSTER[1][2] = 1

    -- the real file from the bot, when this PC has it: how big a night is on the wire
    local real = bytes("C:/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/BiSGuild/Data/Raids.lua")
    if real then
        local env = {}
        local chunk = loadstring(real)
        if chunk then
            setfenv(chunk, env)
            pcall(chunk)
        end
        local d = env.BiSGuildRaids
        if RD.Valid(d) then
            local total = #RD.Pack(RD.Head(d))
            for _, nt in ipairs(d.nights) do total = total + #RD.Pack(nt) end
            local first = #RD.Pack(d.nights[1])
            H.say(("   the bot's file: %d nights, head + nights %d characters = %d parts; newest night %d parts (~%d min)")
                :format(#d.nights, total, math.ceil(total / X.CHUNK), math.ceil(first / X.CHUNK),
                        math.ceil(math.ceil(first / X.CHUNK) * RD.PUMP_GAP / 60)))
            H.ok(math.ceil(first / X.CHUNK) <= RD.MAX_PARTS, "a real night fits the parts limit")
            local again = RD.Unpack(RD.Pack(d.nights[1]))
            H.ok(again and RD.Pack(again) == RD.Pack(d.nights[1]), "a real night round-trips")
        end
    end

    -- what /reload costs: the import is one look
    local Cost = dofile("../_bisdev/dev/cost.lua")
    _G.BiSGuildRaids, RD._imported = p2000, nil
    local nImp = Cost.Count(function() RD.Data() RD.Data() RD.Data() end)
    H.ok(nImp <= 60, "three reads of the numbers cost " .. nImp .. " calls")

    _G.GetNumGuildMembers, _G.GetGuildRosterInfo, _G.BiSGuildRaids, _G.BiSGuildCouncil = keep.num, keep.info, keep.raids, keep.council
    _G.InCombatLockdown, _G.IsInGuild = keep.ICL, keep.IG
    lib._guildDirty, X._ranksDirty = true, true
    b.raids, b.council, RD._imported, RD._councilImported, RD.pool, RD.head, RD.sent, RD._need, RD._asked =
        nil, nil, nil, nil, nil, nil, {}, nil, nil
    RD.out = {}
end

H.section("RAIDS tab: the raider page in look B - nights and MVP on the left (17 Dec, Arn's pick)")
do
    local K, RD, RT, S = NS.K, NS.Raids, NS.RaidsTab, NS.S
    local b = NS.Books()
    local keep = { raids = _G.BiSGuildRaids, tip = _G.GameTooltip, record = b.record, time = rawget(_G, "time") }
    _G.time = keep.time or os.time
    local function player(name, cls, role, parse, flask, deaths, ff, extra)
        local p = { name = name, cls = cls, role = role, parse = parse, flask = flask, elixir = 1, pot = 0, kills = 2,
                    deaths = deaths, ff = ff, ffSp = ff > 0 and { ["Reeking Miasma"] = ff } or {},
                    parses = parse and { ["Rage Winterchill"] = parse } or nil, deathList = {} }
        for i = 1, deaths do p.deathList[i] = { boss = "Kazrogal", by = i == 1 and "Melee" or "Mark of Kaz'rogal", src = "Kazrogal" } end
        for k, v in pairs(extra or {}) do p[k] = v end
        return p
    end
    local function nightOf(day, raid, players)
        return { id = day .. "-" .. raid, day = day, raid = raid, minutes = 59, kills = 2, wipes = 2,
                 closest = { boss = "Kazrogal", pct = 3.6 },
                 pulls = { { boss = "Rage Winterchill", kill = true, dur = 190 }, { boss = "Kazrogal", kill = false, pct = 3.6, dur = 80 },
                           { boss = "Kazrogal", kill = false, pct = 12.2, dur = 70 }, { boss = "Kazrogal", kill = true, dur = 260 } },
                 awards = { { tag = "MVP", title = "MVP", who = "Forge Hammer", cls = "Priest", line = "257K damage + 1.2M healing" },
                            { tag = "DPS", title = "Damage Machine", who = "Kiiz Cristo", cls = "Warlock", line = "2.1M damage" },
                            { tag = "HPS", title = "Heal Bot Supreme", who = "Hav Low", cls = "Priest", line = "1.6M healing" },
                            { tag = "TNK", title = "Main Character Tank", who = "Haden Gorefury", cls = "Warrior", line = "ate 1.1M" },
                            { tag = "RIP", title = "Floor Inspector", who = "Hav Low", cls = "Priest", line = "9 deaths" } },
                 players = players }
    end
    local P1 = { player("Kiiz Cristo", "Warlock", "dps", 82, 1, 1, 7), player("Haden Gorefury", "Warrior", "tank", 67, 1, 7, 21),
                 player("Hav Low", "Priest", "healer", 59, 1, 10, 11), player("Altezza Turbo", "Shaman", "dps", 17, 0, 10, 12),
                 player("Old Magus", "Mage", "dps", nil, 1, 0, 0) }
    local data = { v = 1, at = 9000, from = "aigen", guild = "The Heathens",
                   mvp = { phase = "Phase 1", from = "2026-12-08", ends = "2027-04-06", guess = true, gate = 3,
                           running = { ["Phase MVP"] = { "Kiiz Cristo" }, ["MVP tank"] = { "Haden Gorefury" } },
                           board = { { name = "Kiiz Cristo", cls = "Warlock", nights = 4, total = 77.6 },
                                     { name = "Haden Gorefury", cls = "Warrior", nights = 5, total = 76.7 },
                                     { name = "Hav Low", cls = "Priest", nights = 5, total = 73.6 },
                                     { name = "Forge Hammer", cls = "Priest", nights = 4, total = 70.7 } } },
                   nights = { nightOf("2026-12-16", "The Barrow Deeps", P1),
                              nightOf("2026-12-15", "Hyjal Summit", { player("Kiiz Cristo", "Warlock", "dps", 90, 1, 0, 0) }) } }
    b.raids, RD._imported = nil, nil
    _G.BiSGuildRaids = data
    RT.view.id, RT.view.open, RT.view.by, RT.view.railOff = nil, nil, "parse", 0
    local tips = {}
    _G.GameTooltip = { SetOwner = function() tips = {} end, Show = function() end, Hide = function() end,
                       SetText = function(_, t) tips[#tips + 1] = t end, AddLine = function(_, t) tips[#tips + 1] = t end }
    local function said() return table.concat(tips, "\n") end

    local f = K.Show()
    H.ok(f.keys.raids ~= nil and f.pages.raids ~= nil, "a RAIDS tab and its page")
    f.keys.raids:Click()
    local p = f.pages.raids
    H.eq(K.page, "raids", "RAIDS opens its page")
    H.ok(f.status:GetText():find("guild bot", 1, true) and f.status:GetText():find("aigen", 1, true),
         "the status line says whose numbers these are", f.status:GetText())

    -- LEFT: the phase's MVP and the nights
    H.ok(p.mvp.title:GetText() == "PHASE 1 MVP" and p.mvp.right:GetText():find("^wk %d+/17$") ~= nil,
         "the MVP box: the phase and its week", p.mvp.title:GetText() .. " " .. p.mvp.right:GetText())
    H.ok(p.mvpLines[1][1]:GetText():find("Kiiz Cristo", 1, true) and p.mvpLines[1][2]:GetText() == "77.6"
         and p.mvpLines[3][1]:GetText():find("Hav Low", 1, true), "the board's top three, best first")
    p.mvpHit:Fire("OnEnter")
    H.ok(said():find("Phase MVP: Kiiz Cristo", 1, true) and said():find("ends around 2027-04-06", 1, true),
         "hover: who leads each title, the board, when it ends", said())
    H.ok(p.cards[1]:IsShown() and p.cards[1].top:GetText():find("12-16", 1, true)
         and p.cards[1].top:GetText():find("The Barrow Deeps", 1, true), "the newest night is the first card", p.cards[1].top:GetText())
    H.ok(p.cards[1].sub:GetText() == "2 kills - 2 wipes - 5 raiders", "a card says kills, wipes, raiders", p.cards[1].sub:GetText())
    H.ok(p.cards[2]:IsShown() and not p.cards[3]:IsShown(), "a card a night, the rest hidden")

    -- RIGHT: tiles, awards, pulls
    H.ok(p.tiles[1].value:GetText() == "2" and p.tiles[2].value:GetText() == "2" and p.tiles[3].value:GetText() == "4/5"
         and p.tiles[4].value:GetText() == "28" and p.tiles[5].value:GetText() == "51" and p.tiles[6].value:GetText() == "5",
         "six tiles: kills, wipes, flasked of raiders, deaths, hits on others, raiders")
    p.tiles[2]:Fire("OnEnter")
    H.ok(said():find("closest Kazrogal at 3.6%", 1, true) and said():find("Kazrogal took 3 tries", 1, true), "the wipes tile's tooltip", said())
    p.tiles[3]:Fire("OnEnter")
    H.ok(said():find("No flask: Altezza Turbo", 1, true), "the flask tile names who had none", said())
    p.tiles[5]:Fire("OnEnter")
    H.ok(said():find("Mostly Reeking Miasma (51)", 1, true), "hits on others: mostly which mechanic", said())
    local aw = p.awards.fs:GetText()
    H.ok(aw:find("AWARDS", 1, true) and aw:find("Forge Hammer", 1, true) and aw:find("+1 more", 1, true),
         "the awards line: four that fit, the rest counted", aw)
    p.awards:Fire("OnEnter")
    H.ok(said():find("Floor Inspector: Hav Low - 9 deaths", 1, true), "every award in its tooltip", said())
    H.ok(p.pills[1].fs:GetText() == "Rage" and p.pills[2].fs:GetText() == "Kazrogal 4%" and p.pills[4].fs:GetText() == "Kazrogal"
         and not p.pills[5]:IsShown(), "a pill a pull: a kill by name, a wipe with what was left")
    p.pills[3]:Fire("OnEnter")
    H.ok(said():find("Wipe at 12.2%", 1, true) and said():find("Pull 3  -  1:10", 1, true), "a pull's tooltip", said())

    -- THE RAIDERS: best parse first, the boxes in one column
    local rows = p.grid.rows
    H.ok(rows[1].cells[1]:GetText():find("^Kiiz Cristo") and rows[1].cells[2]:GetText() == "82", "best parse first")
    H.ok(rows[5].cells[1]:GetText():find("^Old Magus") and rows[5].cells[2]:GetText() == "-" and not rows[5].box:IsShown(),
         "no parse: a dash, no box, at the bottom")
    H.ok(rows[2].cells[1]:GetText():find("tank", 1, true), "a tank says so beside the name")
    local lined = true
    for i = 1, 4 do
        local pt = rows[i].box._points and rows[i].box._points[1]
        if not (rows[i].box:IsShown() and pt and pt.rel == rows[i].cells[2] and pt.point == "CENTER"
                and rows[i].box:GetWidth() == rows[1].box:GetWidth()) then lined = false end
    end
    H.ok(lined, "every parse box the same size, centred on the PARSE column: lined up in one column")
    H.ok(rows[1].cells[3]:GetText() == "yes" and rows[4].cells[3]:GetText() == "-", "flask yes, or a dash")
    H.ok(rows[2].cells[8]:GetText() == "21", "hits on others counted")
    rows[2]:Fire("OnEnter")
    H.ok(said():find("Haden Gorefury", 1, true) and said():find("With: Reeking Miasma (21)", 1, true), "a raider's tooltip: their night", said())
    -- a click opens their night under the row; again closes it
    rows[2]:Click()
    H.ok(rows[3].wide:IsShown() and rows[3].wide:GetText():find("Deaths: Mark of Kaz'rogal x6, Melee", 1, true),
         "opened: deaths by what, most first", rows[3].wide:GetText())
    H.ok(rows[4].wide:GetText() == "Hits on others: With: Reeking Miasma (21)", "then hits on others, with the mechanic", rows[4].wide:GetText())
    H.ok(rows[5].wide:GetText():find("Parse 67 average over the night's kills: Rage Winterchill 67", 1, true), "then parses by boss",
         rows[5].wide:GetText())
    H.ok(rows[6].cells[1]:GetText():find("^Hav Low") and not rows[6].wide:IsShown(), "and the list carries on under it")
    rows[2]:Click()
    H.ok(not rows[3].wide:IsShown() and rows[3].cells[1]:GetText():find("^Hav Low"), "clicked again: closed")
    -- sorting
    p.sorts[3]:Click()
    H.ok(RT.view.by == "deaths" and rows[1].cells[7]:GetText() == "10", "DEATHS sorts the most deaths first")
    p.sorts[5]:Click()
    H.ok(rows[1].cells[1]:GetText():find("^Altezza Turbo"), "NAME sorts by name")
    p.sorts[1]:Click()
    -- another night
    p.cards[2]:Click()
    H.ok(rows[1].cells[1]:GetText():find("^Kiiz Cristo") and rows[1].cells[2]:GetText() == "90" and not rows[2]:IsShown(),
         "a click on a card shows that night")
    H.eq(K.Go("night 2026-12-16"), "raids", "typed: night <date>")
    H.ok(p.cards[1].id == RT.view.id and rows[5]:IsShown(), "and that night is the one on show")
    _G.SlashCmdList.BISGUILD("night 2026-12-15")
    H.ok(rows[1].cells[2]:GetText() == "90", "/bisg night <date> too")
    H.ok(K.Go("night 2026-01-01") == "raids" and f.status:GetText():find("no raid on 2026-01-01", 1, true), "a date with no raid says so")
    -- a new copy from an officer: the open tab shows it
    data.nights[3] = nightOf("2026-12-13", "Hyjal Summit", {})
    RD.OnChange()
    H.ok(p.cards[3]:IsShown(), "a new copy arrives: the open tab repaints")

    -- WHAT A REPAINT COSTS
    local Cost = dofile("../_bisdev/dev/cost.lua")
    K.Go("night 2026-12-16")
    local nP, byP = Cost.Count(function() K.Paint() end)
    H.say(("   cost: one RAIDS repaint, 5 raiders = %d calls (%s)"):format(nP, Cost.Top(byP, 3)))
    H.ok(nP <= 40, "one RAIDS repaint asks the client little: " .. nP, Cost.Top(byP, 4))
    K.Go("raiders")
    local nOff = Cost.Count(function() RD.OnChange() end)
    H.eq(nOff, 0, "another tab open: a new copy costs nothing")

    -- THE BOT'S REAL FILE, when this PC has it: every night paints, and its parse boxes are real numbers
    local fh = io.open("C:/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/BiSGuild/Data/Raids.lua", "rb")
    if fh then
        local env = {}
        local chunk = loadstring(fh:read("*a"))
        fh:close()
        if chunk then setfenv(chunk, env) pcall(chunk) end
        local real = env.BiSGuildRaids
        if RD.Valid(real) then
            real.guild = nil                                  -- read here as this guild's
            b.raids, RD._imported, _G.BiSGuildRaids = nil, nil, real
            local okAll, boxes = true, 0
            for _, nt in ipairs(real.nights) do
                RT.view.id, RT.view.open = nil, nil
                local ok, err = pcall(K.Go, "night " .. tostring(nt.day))
                local ok2, err2 = pcall(K.Paint)
                if not (ok and ok2) then okAll = false H.say("   real night " .. tostring(nt.day) .. ": " .. tostring(err or err2)) end
                for _, r in ipairs(rows) do if r:IsShown() and r.box:IsShown() then boxes = boxes + 1 end end
            end
            -- every raider of the first night opened, every sort
            for _, by in ipairs({ "parse", "cons", "deaths", "ff", "name" }) do
                RT.view.by = by
                for _, pl in ipairs(real.nights[1].players or {}) do
                    RT.view.open = pl.name
                    local ok, err = pcall(K.Paint)
                    if not ok then okAll = false H.say("   real raider " .. tostring(pl.name) .. ": " .. tostring(err)) end
                end
            end
            RT.view.by, RT.view.open = "parse", nil
            H.ok(okAll and boxes > 0, ("the bot's real file: %d nights paint, %d parse boxes drawn"):format(#real.nights, boxes))
        end
    end

    -- NO BOT: the guild's own nights, the same look
    b.raids, RD._imported, _G.BiSGuildRaids = nil, nil, nil
    b.record = { nights = {}, gear = {} }
    S.PutRaid("2026-12-12 1234", { zone = "Hyjal Summit", start = 1797000000, pulls = {
        { b = "Rage Winterchill", k = 1, t = 1797000000, ms = 190000, r = { Kumlust = 2 + 4, Bigboss = 2 }, d = { Bigboss = 1 }, p = { Kumlust = 1 } },
        { b = "Anetheron", k = 0, t = 1797000600, ms = 80000, r = { Kumlust = 2 }, d = { Kumlust = 2 } } } }, "Kumlust")
    RT.view.id, RT._conv = nil, {}
    K.Go("raids")
    H.ok(f.status:GetText():find("your own nights", 1, true), "no bot: the status line says these are our own", f.status:GetText())
    H.ok(p.cards[1].top:GetText():find("Hyjal Summit", 1, true) and p.cards[1].sub:GetText() == "1 kill - 1 wipe - 2 raiders",
         "our own night as a card", p.cards[1].sub:GetText())
    H.ok(p.tiles[1].value:GetText() == "1" and p.tiles[3].value:GetText() == "2/2" and p.tiles[5].value:GetText() == "-",
         "the tiles from the log; hits on others a dash")
    H.ok(p.awards.fs:GetText():find("come with the guild bot", 1, true), "awards: one quiet line")
    H.ok(p.mvpLines[1][1]:GetText():find("comes with the guild bot", 1, true), "the MVP box: the same")
    H.ok(rows[1].cells[2]:GetText() == "-" and rows[1].cells[8]:GetText() == "-", "parse and hits: dashes, never made up")
    local kum
    for _, r in ipairs(rows) do if r:IsShown() and (r.cells[1]:GetText() or ""):find("^Kumlust") then kum = r end end
    H.ok(kum and kum.cells[7]:GetText() == "2" and kum.cells[5]:GetText() == "yes", "deaths and potions from the log")

    -- NOTHING AT ALL: the hint says where nights come from
    b.record = { nights = {}, gear = {} }
    K.Paint()
    H.ok(p.hint:IsShown() and not p.tiles[1]:IsShown() and not rows[1]:IsShown(), "no nights: the hint, nothing else")

    -- A SMALLER TERMINAL (the guild window's dock): everything inside its width
    b.raids, RD._imported, _G.BiSGuildRaids = nil, nil, data
    local small = K.Make(nil, UIParent, 700, 460, true)
    local sp = small.pages.raids
    local right = sp.tiles[6]:OffsetFor("TOPLEFT") + sp.tiles[6]:GetWidth()
    H.ok(right <= 700 - 8 and sp.railW < RT.RAIL_W and sp.panel.w + sp.railW + 24 <= 700,
         "a 700 px terminal: the rail narrows, the tiles and the grid fit", right .. " / " .. sp.panel.w)

    K.Hide()
    _G.BiSGuildRaids, _G.GameTooltip, b.record, _G.time = keep.raids, keep.tip, keep.record, keep.time
    b.raids, RD._imported, RT.view.id, RT.view.open, RT._conv = nil, nil, nil, nil, {}
end

H.section("COUNCIL: the Shift box on RCLootCouncil's voting frame (10 Dec)")
do
    local CN, SM, db, X, lib = NS.Council, NS.Sims, NS.DB(), NS.X, _G.LibBiSComm
    local keep = { hsf = _G.hooksecurefunc, CF = _G.CreateFrame, shift = _G.IsShiftKeyDown, RC = rawget(_G, "RCLootCouncil"),
                   N = _G.GetNumGroupMembers, num = _G.GetNumGuildMembers, info = _G.GetGuildRosterInfo, sims = _G.BiSGuildSims }
    -- THE CLIENT'S hooksecurefunc (the kit's keeps one global hook and never runs the original): (table, key, fn) or
    -- (key, fn) on _G; the original runs first with every argument and keeps its returns, then the hook; a key that is
    -- not a function is an error.
    _G.hooksecurefunc = function(t, key, fn)
        if type(t) ~= "table" then t, key, fn = _G, t, key end
        local orig = t[key]
        if type(orig) ~= "function" then error("hooksecurefunc(): " .. tostring(key) .. " is not a function", 2) end
        t[key] = function(...) local r = { orig(...) } fn(...) return unpack(r) end
    end
    -- A GameTooltip as the client keeps one: lines only after SetOwner (before it they are dropped), SetOwner starts it
    -- empty, a named frame is a global.
    _G.CreateFrame = function(ftype, name, parent, ...)
        local fr = keep.CF(ftype, name, parent, ...)
        if ftype == "GameTooltip" then
            fr._lines = {}
            function fr:SetOwner(o, anchor) self._owner, self._anchor, self._lines = o, anchor, {} end
            function fr:AddLine(t, r, g, b) if self._owner then self._lines[#self._lines + 1] = { t, nil, r, g, b } end end
            function fr:AddDoubleLine(a, b2, r1, g1, b1, r, g, b)
                if self._owner then self._lines[#self._lines + 1] = { a, b2, r, g, b } end
            end
            function fr:NumLines() return #self._lines end
            function fr:Hide() self._shown = false self._owner = nil end
            if name then _G[name] = fr end
        end
        return fr
    end
    local function text(tip)
        local out = {}
        for _, l in ipairs(tip and tip._lines or {}) do out[#out + 1] = l[2] and (l[1] .. " | " .. l[2]) or l[1] end
        return out
    end
    local function find(lines, s) for _, l in ipairs(lines) do if l:find(s, 1, true) then return l end end end

    CN.hooked, CN.hover, CN.tip = nil, nil, nil
    _G.RCLootCouncil = nil
    H.eq(CN.Hook(), false, "no RCLootCouncil: nothing to hook, no error")

    -- RCLC 3.26.2's shapes (Modules/VotingFrame/VotingFrame.lua): the module's UpdateMoreInfo(realrow, data), its frame
    -- with the more-info box, GetLootTable()[GetCurrentSession()] = { link, candidates = { [name] = { response, ... } } }
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:Show()
    frame.moreInfo = CreateFrame("GameTooltip", nil, frame)
    local lt = { { link = "|cnIQ4:|Hitem:777::::::::60:1491:::::::::|h[Rootbound Girdle]|h|r", candidates = {
        ["Alice"] = { response = 1 }, ["Bob"] = { response = 2 }, ["Carl"] = { response = "PASS" },
        ["Dora"] = { response = 1 }, ["Eve"] = { response = "AUTOPASS" }, ["Nosims"] = { response = 1 } } } }
    local vf = { frame = frame, infoCalls = 0 }
    function vf:UpdateMoreInfo(row, data) self.infoCalls = self.infoCalls + 1 end
    function vf:GetLootTable() return lt end
    function vf:GetCurrentSession() return 1 end
    local RC = { isCouncil = false, isMasterLooter = false }
    function RC:GetModule(name, silent) if name == "RCVotingFrame" then return vf end if not silent then error("no module") end end
    _G.RCLootCouncil = RC
    fire("PLAYER_LOGIN")
    H.ok(CN.hooked == true, "RCLC present at login: hooked")
    local hooked = vf.UpdateMoreInfo
    fire("ADDON_LOADED", "RCLootCouncil")
    H.ok(vf.UpdateMoreInfo == hooked, "and never twice")
    local data = { { name = "Alice" }, { name = "Bob" }, { name = "Carl" }, { name = "Dora" }, { name = "Nosims" } }
    vf:UpdateMoreInfo(1, data)
    H.eq(vf.infoCalls, 1, "RCLC's own more-info code still runs, first")
    H.eq(CN.hover, "Alice", "and we know the row under the mouse")

    -- the switch: a non-officer's new install is off; an officer's is on until switched
    local ROSTER = { { "Kumlust", 4 }, { "Bigboss", 0 } }
    _G.GetNumGuildMembers = function() return #ROSTER end
    _G.GetGuildRosterInfo = function(i) local r = ROSTER[i] return r[1], "rank", r[2] end
    lib._guildDirty, X._ranksDirty = true, true
    H.ok(db.council == nil and not CN.On(), "a member's new install: the Shift box is off")
    ROSTER[1][2] = 1
    lib._guildDirty, X._ranksDirty = true, true
    H.ok(CN.On(), "an officer's new install: on")

    NS.Books().sims, SM._imported = nil, nil
    _G.BiSGuildSims = { v = 1, at = 1796900000, from = "aigen", raiders = {
        Alice = { class = "MAGE", attend = { 6, 6 }, cons = "flask", ench = 0, gap = "small", items = { [777] = { 30, 45 } },
                  use = { flask = 100, elixir = 0, pot = 50 } },
        Bob = { class = "WARRIOR", attend = { 2, 6 }, cons = "none", ench = 1, gap = "large", items = { [777] = { 40, 40 } } },
        Carl = { class = "ROGUE", attend = { 6, 6 }, cons = "flask", ench = 0, gap = "large", items = { [777] = { 60, 60 } } },
        Dora = { class = "DRUID", attend = { 5, 6 }, cons = "elixir", ench = 0, gap = "medium", items = { [777] = { 0, 0 } },
                 has = { [777] = "pug" } },
    } }
    local shift = false
    _G.IsShiftKeyDown = function() return shift end
    _G.GetNumGroupMembers = function() return 0 end

    vf:UpdateMoreInfo(1, data)
    shift = true
    fire("MODIFIER_STATE_CHANGED", "LSHIFT", 1)
    H.ok(not (CN.tip and CN.tip:IsShown()), "not on the council: no box, even with Shift")
    RC.isCouncil = true
    shift = false
    vf:UpdateMoreInfo(1, data)
    H.ok(CN.tip and CN.tip:IsShown() and find(text(CN.tip), "Hold Shift for the full breakdown")
         and not find(text(CN.tip), "Attendance"), "on the council, Shift up: the short box - is it BiS, and why")
    vf:UpdateMoreInfo(3, data)
    H.ok(not CN.tip:IsShown(), "Shift up over a raider who passed: no box")
    vf:UpdateMoreInfo(1, data)
    shift = true
    fire("MODIFIER_STATE_CHANGED", "LSHIFT", 1)
    local tip = CN.tip
    H.ok(tip and tip:IsShown(), "Shift pressed over a candidate: our box shows")
    local L = text(tip)
    H.ok(table.concat(L, "\n"):find("BiS> Alice %- score %d+ %(#1 of 2%)"), "the raider, the score, the place among those asking", L[1])
    H.ok(find(L, "Sim gain | +30 DPS (best +40)"), "sim gain against the best gain of those ASKING (Carl passed: +60 is not it)")
    H.ok(find(L, "Raid DPS | +45") and find(L, "Attendance | 6 of 6 nights"), "raid DPS and attendance")
    H.ok(find(L, "Consumes | flask 100%, pots 50%"), "consumes from the box's shares", table.concat(L, " / "))
    H.ok(find(L, "Enchants | all") and find(L, "Gear gap | small"), "enchants and gear gap")
    H.ok(find(L, "Best candidate | this raider"), "she is the best candidate of those asking")
    H.ok(find(L, "the council decides"), "and the foot says who decides")
    H.ok(tip._anchor == "ANCHOR_NONE" and tip._owner == frame, "owned by RCLC's voting frame")

    vf:UpdateMoreInfo(2, data)
    L = text(tip)
    H.ok(table.concat(L, "\n"):find("BiS> Bob %- score %d+ %(#2 of 2%)") and find(L, "Best candidate | Alice"), "Bob: second, Alice best",
         table.concat(L, " / "))
    H.ok(find(L, "Consumes | none") and find(L, "Enchants | 1 missing"), "no box shares: the one word; an enchant missing")
    _G.BiSGuildSims.raiders.Bob.attend = { 0, 0 }
    vf:UpdateMoreInfo(2, data)
    L = text(tip)
    H.ok(find(L, "Attendance | no nights on record yet"), "0 of 0 nights (the box's first file, 10 Dec): said as no record")
    _G.BiSGuildSims.raiders.Bob.attend = { 2, 6 }
    vf:UpdateMoreInfo(3, data)
    L = text(tip)
    H.ok(L[1]:find("(passed)", 1, true), "Carl passed: his breakdown, no place", L[1])
    vf:UpdateMoreInfo(4, data)
    L = text(tip)
    H.ok(find(L, "already has it (pug)") and find(L, "never counted against them"), "Dora's pug item: said, not scored")
    vf:UpdateMoreInfo(5, data)
    L = text(tip)
    H.ok(find(L, "no sims for this raider"), "a candidate the box never simmed: said so")

    -- placement: under RCLC's more-info box while it shows, else beside the frame
    frame.moreInfo:Show()
    vf:UpdateMoreInfo(1, data)
    local p, rel, rp = tip:GetPoint(1)
    H.ok(p == "TOPLEFT" and rel == frame.moreInfo and rp == "BOTTOMLEFT", "under RCLC's more-info box")
    frame.moreInfo:Hide()
    vf:UpdateMoreInfo(1, data)
    p, rel, rp = tip:GetPoint(1)
    H.ok(p == "TOPLEFT" and rel == frame and rp == "TOPRIGHT", "no more-info box: beside the voting frame")

    shift = false
    fire("MODIFIER_STATE_CHANGED", "LSHIFT", 0)
    H.ok(tip:IsShown() and not find(text(tip), "Attendance"), "Shift up: back to the short box")
    shift = true
    fire("MODIFIER_STATE_CHANGED", "LSHIFT", 1)
    H.ok(tip:IsShown(), "down again over the same row: back")
    vf:UpdateMoreInfo()
    H.ok(not tip:IsShown() and CN.hover == nil, "the mouse leaves the rows (RCLC calls it bare): gone")
    vf:UpdateMoreInfo(1, data)
    frame:Hide()
    fire("MODIFIER_STATE_CHANGED", "LSHIFT", 1)
    H.ok(not tip:IsShown(), "voting frame closed: no box")
    frame:Show()
    _G.SlashCmdList.BISGUILD("council off")
    H.ok(db.council == false and not CN.On() and not tip:IsShown(), "/bisg council off: off, box hidden")
    fire("MODIFIER_STATE_CHANGED", "LSHIFT", 1)
    H.ok(not tip:IsShown(), "off: Shift does nothing")
    _G.SlashCmdList.BISGUILD("council on")
    H.ok(CN.On(), "/bisg council on")

    -- the officer's own consume points
    H.eq(SM.ConsPart({ cons = "flask" }), 1, "default points, only the word: a flask = 1 (the same as before)")
    H.eq(SM.ConsPart({ cons = "elixir" }), 0.6, "elixirs = 0.6")
    H.eq(SM.ConsPart({ cons = "none" }), 0, "none = 0")
    H.eq(SM.ConsPart({ use = { flask = 100, elixir = 0, pot = 100 } }), 1, "a flask and pots every night: the most")
    local half = SM.ConsPart({ use = { flask = 50, elixir = 50, pot = 0 } })
    H.ok(math.abs(half - (50 * 100 + 50 * 60) / (100 * 130)) < 1e-9, "half flask, half elixir, no pots: " .. half)
    local both = SM.ConsPart({ use = { flask = 100, elixir = 100, pot = 0 } })
    H.ok(math.abs(both - 100 / 130) < 1e-9, "elixirs on a flask night earn nothing more (a flask replaces them): " .. both)
    local partBefore = SM.ConsPart(_G.BiSGuildSims.raiders.Alice)
    -- /bisg council why: every gate, yes or no, the last hovered name kept after the mouse left
    CN.tip:SetSize(240, 180)                     -- the client sizes a tooltip to its lines; the harness does not
    CN.Refresh()
    -- WOWHEAD'S LISTS (13 Dec): the real file is loaded; its line rides every box, sims or not
    H.ok(type(NS.WowheadBiS) == "table" and NS.WowheadBiS.SHAMAN and NS.WowheadBiS.SHAMAN.restoration.items[252561] == 1,
         "Data/WowheadBiS.lua loaded: Living Crown is resto shaman BiS")
    local keepWH = NS.WowheadBiS
    NS.WowheadBiS = { SHAMAN = {
        restoration = { role = "HEALER", items = { [777] = 1 } },
        elemental = { role = "DAMAGER", items = { [777] = 3 } },
        enhancement = { role = "DAMAGER", items = {} } } }
    local function whLine(lines) for _, l in ipairs(lines) do if l[1] == "Wowhead" then return l end end end
    local ent = { candidates = { ["Alice"] = { response = 1, class = "SHAMAN", role = "HEALER" },
                                 ["Nosims"] = { response = 1, class = "SHAMAN", role = "NONE" },
                                 ["Bob"] = { response = 1, class = "SHAMAN", role = "TANK" },
                                 ["Carl"] = { response = 1, class = "MAGE" } } }
    local wl = whLine(CN.Lines("Alice", 777, ent))
    H.ok(wl and wl[2] == "BiS Restoration" and wl[3] == "good", "a healer shaman: only the healing spec's word, BiS",
         wl and wl[2])
    wl = whLine(CN.Lines("Nosims", 777, ent))
    H.ok(wl and wl[2] == "Good Elemental, BiS Restoration" and wl[3] == "good",
         "no role and no sims: every spec that lists it, under 'no sims for this raider'", wl and wl[2])
    wl = whLine(CN.Lines("Bob", 777, ent))
    H.ok(wl == nil, "no shaman spec tanks: no line")
    H.ok(whLine(CN.Lines("Carl", 777, ent)) == nil, "a class with no list: no line")
    NS.WowheadBiS.SHAMAN.restoration.items = {}
    wl = whLine(CN.Lines("Alice", 777, ent))
    H.ok(wl and wl[2] == "not on Restoration's list" and wl[3] == "muted", "not listed: said, muted", wl and wl[2])
    NS.WowheadBiS = keepWH
    -- a HEALER's box (22 Dec): healing points against the best healer asking, no raid DPS line
    local alice = SM.Data().raiders.Alice
    alice.score = "heal"
    local hl, hg, hraid = CN.Lines("Alice", 777, ent), nil, false
    for _, l in ipairs(hl) do
        if l[1] == "Healing gain" then hg = l[2] end
        if l[1] == "Raid DPS" or l[1] == "Sim gain" then hraid = true end
    end
    alice.score = nil
    H.ok(hg and hg:find("healing (best healer +", 1, true) and not hg:find("DPS", 1, true),
         "a healer's box says healing, against the best healer", hg)
    H.ok(not hraid, "and has no DPS lines")
    local said, keepChat = {}, _G.DEFAULT_CHAT_FRAME
    _G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) said[#said + 1] = m end }
    _G.SlashCmdList.BISGUILD("council why")
    _G.DEFAULT_CHAT_FRAME = keepChat
    local why = table.concat(said, "\n")
    H.ok(#CN.Why() >= 10 and why:find("the box was drawn: ", 1, true) and why:find("our hook on it", 1, true) and why:find("voting frame is open", 1, true),
         "/bisg council why prints every gate", why)
    local allYes = true
    for _, l in ipairs(CN.Why()) do if not l[2] then allYes = false end end
    H.ok(allYes, "with the box showing, every gate says yes", why)
    _G.SlashCmdList.BISGUILD("council pots 90")
    H.eq(SM.ConsW().pot, 90, "/bisg council pots 90: this officer's pots worth 90")
    H.ok(SM.ConsPart(_G.BiSGuildSims.raiders.Alice) ~= partBefore, "and Alice's consumes part moves with it")
    H.eq(SM.SetConsW("flask", 500), 100, "points stop at 100")
    H.eq(SM.SetConsW("flask", -3), 0, "and at 0")
    H.eq(SM.SetConsW("flask", nil), 100, "nil = back to the default")
    SM.SetConsW("pot", nil)
    H.eq(SM.SetConsW("wine", 5), nil, "an unknown consume is refused")
    local rowsOf = {}
    for _, r in ipairs(NS.Opt.Rows()) do rowsOf[r.key] = r end
    H.ok(rowsOf.council and rowsOf.council.get() == true, "the switch in the options window")
    H.ok(rowsOf.cons_flask and rowsOf.cons_flask.kind == "step" and rowsOf.cons_flask.show() == "100"
         and rowsOf.cons_elixir.show() == "60" and rowsOf.cons_pot.show() == "30", "three steppers, the defaults")
    rowsOf.cons_elixir.set(nil, 40)
    H.eq(SM.ConsW().elixir, 40, "a stepper sets this officer's own points")
    H.eq(db.consW.elixir, 40, "saved in this PC's BiS Guild save")
    SM.SetConsW("elixir", nil)

    -- the wire: shares travel with the sims, and a 1.4.0 copy still takes the text
    local text14
    do
        local d = SM.Data()
        text14 = SM.Encode(d)
        local back = SM.Decode(text14, d.at)
        H.ok(back and back.raiders.Alice.use and back.raiders.Alice.use.pot == 50 and back.raiders.Bob.use == nil,
             "consume shares encode and decode (and only for who has them)")
        H.eq(SM.Encode(back), text14, "the same text again from what was decoded")
        H.ok(text14:find("#UAlice/100/0/50", 1, true), "they ride at the end: " .. text14:sub(-30))
        -- SM.Decode's pattern as released in 1.4.0 (Core/Sims.lua at v1.4.0), verbatim
        local function decode140(s)
            local from, body = s:match("^([^#]*)#(.*)$")
            if not from then return nil end
            local n = 0
            for entry in body:gmatch("[^;]+") do
                local name, _, _, _, _, _, _, _, has =
                    entry:match("^([^:]+):(%u*)%.(%d+)%.(%d+)%.([fen])%.(%d+)%.([lmsn]):([^:]*):([^:]*)$")
                if not name or name:find("[:;#,%.|/=~]") then return nil end
                for _ in has:gmatch("(%d+)=([pg])") do end
                n = n + 1
            end
            return n
        end
        H.eq(decode140(text14), 4, "a 1.4.0 guildmate still takes the copy, all 4 raiders")
        H.eq(SM.Decode(text14:gsub("/50$", "/150"), d.at), nil, "a share over 100% spoils the copy")
        H.eq(SM.Decode(text14 .. "~Ghost/1/1/1", d.at), nil, "a share for a raider not in the copy spoils it")
    end

    -- no numbers at all: said, never made up for real candidates
    NS.Books().sims, SM._imported, _G.BiSGuildSims = nil, nil, nil
    vf:UpdateMoreInfo(1, data)
    L = text(tip)
    H.ok(tip:IsShown() and find(L, "no sims yet"), "no box numbers yet: the box says so (test names are not real candidates)")

    -- what it costs: nothing with no row hovered, almost nothing with Shift up
    local Cost = dofile("../_bisdev/dev/cost.lua")
    vf:UpdateMoreInfo()
    local n0 = Cost.Count(function() for _ = 1, 20 do fire("MODIFIER_STATE_CHANGED", "LCTRL", 1) end end)
    H.ok(n0 == 0, "20 modifier presses with no row hovered: " .. n0 .. " client calls")
    shift = false
    local n1 = Cost.Count(function() for _ = 1, 20 do vf:UpdateMoreInfo(1, data) end end)
    H.ok(n1 <= 400, "20 row hovers, the short box each time: " .. n1 .. " client calls")
    shift = true
    _G.BiSGuildSims = { v = 1, at = 1796900001, from = "aigen", raiders = { Alice = { class = "MAGE", attend = { 6, 6 },
        cons = "flask", ench = 0, gap = "small", items = { [777] = { 30, 45 } } } } }
    local n2, by2 = Cost.Count(function() vf:UpdateMoreInfo(1, data) end)
    H.say(("   cost: one Shift box = %d calls (%s)"):format(n2, Cost.Top(by2, 3)))
    H.ok(n2 <= 120, "one Shift box stays small: " .. n2, Cost.Top(by2, 4))

    vf:UpdateMoreInfo()
    _G.hooksecurefunc, _G.CreateFrame, _G.IsShiftKeyDown = keep.hsf, keep.CF, keep.shift
    _G.RCLootCouncil, _G.GetNumGroupMembers = keep.RC, keep.N
    _G.GetNumGuildMembers, _G.GetGuildRosterInfo, _G.BiSGuildSims = keep.num, keep.info, keep.sims
    lib._guildDirty, X._ranksDirty = true, true
    NS.Books().sims, SM._imported = nil, nil
    db.council, db.consW = nil, nil
end

H.section("BIS CHECK: is it really BiS - the marks, the hover, the strip (22 Dec)")
do
    local CN, BC, SM, RD, db = NS.Council, NS.BisCheck, NS.Sims, NS.Raids, NS.DB()
    local keep = { hsf = _G.hooksecurefunc, RC = rawget(_G, "RCLootCouncil"), sims = _G.BiSGuildSims, raids = _G.BiSGuildRaids,
                   wh = NS.WowheadBiS, CI = _G.C_Item, CT = _G.C_Timer, shift = _G.IsShiftKeyDown, N = _G.GetNumGroupMembers }
    _G.hooksecurefunc = function(t, key, fn)
        if type(t) ~= "table" then t, key, fn = _G, t, key end
        local orig = t[key]
        if type(orig) ~= "function" then error("hooksecurefunc(): " .. tostring(key) .. " is not a function", 2) end
        t[key] = function(...) local r = { orig(...) } fn(...) return unpack(r) end
    end
    local later = {}
    _G.C_Timer = { After = function(t, fn) later[#later + 1] = fn end }
    local function drain() while #later > 0 do table.remove(later, 1)() end end
    _G.IsShiftKeyDown = function() return false end
    _G.GetNumGroupMembers = function() return 0 end

    -- the client's instant item facts: only the slot matters here; a token is no gear
    local SLOT = { [278218] = "INVTYPE_WEAPON", [278300] = "INVTYPE_WEAPON", [278301] = "INVTYPE_WEAPONMAINHAND",
                   [278400] = "INVTYPE_HEAD", [278401] = "INVTYPE_HEAD", [279028] = "",
                   [280897] = "INVTYPE_SHOULDER", [280893] = "INVTYPE_CHEST", [280898] = "INVTYPE_HEAD" }
    _G.C_Item = { GetItemInfoInstant = function(id) return id, "", "", SLOT[id] or "", 0, 4, 0 end,
                  GetItemInfo = function(id) return id == 278300 and "Deathbringer" or nil end }
    BC._slot, BC.strip, BC.hooked, CN.hooked, CN.hover, CN.tip = {}, nil, nil, nil, nil, nil
    BC._queued = false                           -- the COUNCIL section left one queued on the kit's own timer
    H.eq(BC.Slot(278301), "WEAPON", "a main hand counts as a one-hander")
    H.eq(BC.Slot(279028), nil, "a token has no slot")

    -- guides: Combat and Fury know the raids; Survival's was written before them
    local function guide(role, items, old)
        local t = { role = role, items = {} }
        if not old then for i = 1, 6 do t.items[279500 + i] = 3 end end
        for k, v in pairs(items) do t.items[k] = v end
        return t
    end
    NS.WowheadBiS = {
        ROGUE = { combat = guide("DAMAGER", { [278218] = 1 }), assassination = guide("DAMAGER", {}) },
        WARRIOR = { fury = guide("DAMAGER", { [278218] = 3 }), arms = guide("DAMAGER", { [278218] = 1 }),
                    protection = guide("TANK", {}) },
        HUNTER = { survival = guide("DAMAGER", { [11111] = 1 }, true), marksmanship = guide("DAMAGER", { [280897] = 1 }) },
    }
    H.ok(BC.GuideKnows(NS.WowheadBiS.ROGUE.combat) and not BC.GuideKnows(NS.WowheadBiS.HUNTER.survival),
         "a guide with no raid items in it is known to be old")

    local function card(cls, spec, second)
        return { cls = cls, spec = spec, talents = {}, talents2 = second and { { name = second, pts = 34 }, { name = "Other", pts = 17 } } or nil }
    end
    local function raider(att, items) return { class = "X", attend = { att, 8 }, cons = "flask", ench = 0, gap = "none", items = items } end
    NS.Books().sims, NS.Books().raids, SM._imported, RD._imported = nil, nil, nil, nil
    _G.BiSGuildRaids = { v = 1, at = 1797000000, from = "aigen", phases = {}, trees = {}, mvp = {},
        nights = { { id = "b", day = "2026-12-20", players = { { name = "Ann Blade", parse = 90 }, { name = "Tom Twin", parse = 40 } } },
                   { id = "a", day = "2026-12-19", players = { { name = "Ann Blade", parse = 70 }, { name = "Tom Twin" } } } },
        armory = { ["Ann Blade"] = card("Rogue", "Combat"), ["Max Axe"] = card("Warrior", "Fury"), ["Tom Twin"] = card("Warrior", "Fury", "Arms"),
                   ["Lou Trap"] = card("Hunter", "Survival"), ["Bea Bow"] = card("Hunter", "Survival"),
                   ["Hal Wall"] = card("Warrior", "Protection"), ["Gus Shot"] = card("Hunter", "Marksmanship") } }
    _G.BiSGuildSims = { v = 1, at = 1797000000, from = "aigen", raiders = {
        ["Ann Blade"] = raider(8, { [278218] = { 14, 14 }, [278300] = { 9, 9 } }),
        ["Max Axe"] = raider(8, { [278218] = { 3, 3 }, [278300] = { 20, 20 }, [278301] = { 12, 12 } }),
        ["Bea Bow"] = raider(6, { [278218] = { 6, 6 } }),
        ["Tom Twin"] = raider(4, { [278218] = { 14, 14 } }),
        ["Hal Wall"] = raider(8, { [278400] = { 5, 5 } }),
    } }
    H.eq(SM.ParseOf("Ann Blade"), 80, "parses: the average over the raid nights")
    H.ok(SM.ParseOf("Tom Twin") == 40 and SM.ParseOf("Max Axe") == nil, "a night without a parse is not a zero")

    local entry = { link = "|cnIQ4:|Hitem:278218::::::::60|h[Rumination]|h|r", equipLoc = "INVTYPE_WEAPON", candidates = {
        ["Ann Blade"] = { class = "ROGUE", role = "DAMAGER", response = 1 },
        ["Max Axe"] = { class = "WARRIOR", role = "DAMAGER", response = 1 },
        ["Tom Twin"] = { class = "WARRIOR", role = "DAMAGER", response = 1 },
        ["Bea Bow"] = { class = "HUNTER", role = "DAMAGER", response = 2 },
        ["Lou Trap"] = { class = "HUNTER", role = "DAMAGER", response = 1 },
        ["Hal Wall"] = { class = "WARRIOR", role = "TANK", response = "PASS" } } }
    local function V(n) return BC.Verdict(n, 278218, entry.candidates[n]) end
    H.ok(V("Ann Blade").v == "yes" and V("Ann Blade").guideSays == "BiS for Combat" and V("Ann Blade").sims == "yes",
         "a rogue: BiS by the guide and by the sims")
    local cc = V("Max Axe")
    H.ok(cc.v == "no" and cc.guideSays == "Good for Fury, not BiS", "a Fury warrior's BiS that is only Good: NO", cc.guideSays)
    H.eq(cc.simsSay, "+3 DPS, #3 for this slot - best is Deathbringer (+20)", "and the sims say what is better")
    H.ok(V("Tom Twin").guideSays == "BiS for Arms", "dual spec: both specs are asked", V("Tom Twin").guideSays)
    H.ok(V("Bea Bow").v == "yes" and V("Bea Bow").guide == nil, "an old guide cannot answer, the sims can: YES")
    H.ok(V("Lou Trap").v == "?" and V("Lou Trap").guideSays:find("no raid items yet", 1, true) and V("Lou Trap").simsSay == "not simmed",
         "an old guide and no sims: ?, never a guess")
    local hd = V("Hal Wall")
    H.ok(hd.v == "no" and hd.sims == "no" and hd.simsSay:find("no gain", 1, true), "simmed, the item helps others and not him: no gain", hd.simsSay)
    H.ok(BC.Verdict("Max Axe", 278301, entry.candidates["Max Axe"]).sims == "yes", "a dual wielder's second best one-hander is a yes")
    H.ok(#BC.Specs("Nobody", "WARRIOR", "TANK") == 1 and #BC.Specs("Nobody", "WARRIOR", "NONE") == 3, "no Armory card: RCLC's role, else every spec")
    H.eq(table.concat(BC.Specs("Max Axe", "WARRIOR", "TANK"), ","), "fury,protection", "a role their talents do not play: both are asked")

    -- a tier token: the hunter's own shoulders
    local items, isToken = BC.Items(279028, "HUNTER")
    H.ok(isToken and #items == 1 and items[1] == 280897, "a token is the class's piece for its slot")
    H.eq(BC.Verdict("Gus Shot", 279028, { class = "HUNTER", role = "DAMAGER", response = 1 }).v, "yes", "and BiS when the piece is")
    H.eq(BC.Verdict("Gus Shot", 279040, { class = "HUNTER", role = "NONE" }).v, "?",
         "a token whose pieces the client does not know yet: ?")

    -- RCLC: its table as lib-st keeps it (rows of cells, filtered + offset), its Update and the table's Refresh
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:Show()
    frame.moreInfo = CreateFrame("Frame", nil, frame)
    local names = { "Max Axe", "Ann Blade", "Tom Twin", "Bea Bow", "Lou Trap", "Hal Wall" }
    local function newTable()
        local st = { cols = { { colName = "name" }, { colName = "response" } }, rows = {}, data = {}, filtered = {}, offset = 0 }
        for i = 1, 5 do
            local row = CreateFrame("Button", nil, frame)
            row.cols = { CreateFrame("Button", nil, row), CreateFrame("Button", nil, row) }
            st.rows[i] = row
        end
        for i, n in ipairs(names) do st.data[i] = { name = n } st.filtered[i] = i end
        function st:Refresh() end
        return st
    end
    frame.st = newTable()
    local lt = { entry }
    local vf = { frame = frame }
    function vf:UpdateMoreInfo() end
    function vf:Update() self.frame.st:Refresh() end
    function vf:GetLootTable() return lt end
    function vf:GetCurrentSession() return 1 end
    local RC = { isCouncil = true }
    function RC:GetModule() return vf end
    local WORDS = { { text = "BiS" }, { text = "Upgrade" }, { text = "Not bistro" } }
    function RC:GetResponse(kind, id) return WORDS[id] end
    _G.RCLootCouncil = RC
    db.council = true
    H.ok(BC.SaidBiS(RC, entry, { response = 1 }) and not BC.SaidBiS(RC, entry, { response = 2 })
         and not BC.SaidBiS(RC, entry, { response = 3 }) and not BC.SaidBiS(RC, entry, { response = "PASS" }), "BiS is read off the button's words")
    H.ok(BC.SaidBiS(RC, entry, { response = "AWARDED", real_response = 1 }), "an awarded raider keeps what they had pressed")
    H.ok(CN.Hook() and BC.hooked, "hooked with the Shift box")
    vf:Update()
    drain()
    local function mark(i, st) local ch = BC.chips[(st or frame.st).rows[i].cols[2]] return ch and ch.v and ch.word:GetText() or nil end
    H.ok(mark(1) == "NO" and mark(2) == "YES" and mark(3) == "YES" and mark(5) == "?", "the marks: NO, YES, YES, ?",
         table.concat({ tostring(mark(1)), tostring(mark(2)), tostring(mark(3)), tostring(mark(5)) }, " "))
    H.eq(mark(4), nil, "an Upgrade answer gets no mark")
    local x1 = BC.chips[frame.st.rows[1].cols[2]].box
    local x2 = BC.chips[frame.st.rows[5].cols[2]].box
    H.ok(select(4, x1:GetPoint(1)) == select(4, x2:GetPoint(1)) and x1:GetWidth() == x2:GetWidth(), "all one size and lined up")

    -- the strip
    local s = BC.strip
    H.ok(s and s:IsShown() and s.title:GetText():find("REALLY BiS FOR 2", 1, true), "two true BiS answers: the strip", s and s.title:GetText())
    H.eq(s.rows[1].name:GetText(), "Ann Blade", "the strongest case first")
    H.ok(s.rows[1].why:GetText() == "8/8 nights, flask, parse 80, +14 DPS", "with why", s.rows[1].why:GetText())
    H.ok(s.rows[2].name:GetText() == "Tom Twin" and s.rows[3].name:GetText() == "", "then the other, and no more rows")
    H.eq(s.foot:GetText(), "said BiS but it is not: Max Axe  -  can't tell: Lou Trap", "the rest are named, never dropped silently")
    local by = CN.Scored(278218, entry)
    H.eq(s.rows[1].score:GetText(), tostring(by["Ann Blade"].score), "the strip's score is the Shift box's")
    local box = CN.Lines("Ann Blade", 278218, entry)
    H.ok(box[1][1]:find("score " .. by["Ann Blade"].score .. " ", 1, true), "word for word", box[1][1])
    local fits = true
    for i = 1, 2 do
        if s.rows[i].why:GetStringWidth() > s.rows[i].why._w or s.rows[i].name:GetStringWidth() > s.rows[i].name._w then fits = false end
    end
    H.ok(fits, "the strip's words fit their columns")

    -- scrolling, a new table, one queue per redraw
    frame.st.offset = 1
    frame.st:Refresh() frame.st:Refresh() frame.st:Refresh()
    H.eq(#later, 1, "RCLC redraws its table several times per update: one repaint of ours")
    drain()
    H.ok(mark(1) == "YES" and mark(3) == nil and mark(5) == nil, "scrolled by one: the marks move with their raiders")
    frame.st = newTable()
    vf:Update()
    drain()
    H.ok(mark(1) == "NO", "RCLC made a new table (its columns changed): marked too")

    entry.awarded = "Ann Blade"
    frame.st:Refresh() drain()
    H.ok(not s:IsShown() and mark(2) == "YES", "awarded: the strip goes, the marks stay")
    entry.awarded = nil
    frame.st:Refresh() drain()
    H.ok(s:IsShown(), "back while it is open")
    local Cost = dofile("../_bisdev/dev/cost.lua")
    local n, by3 = Cost.Count(function() frame.st:Refresh() drain() end)
    H.say(("   cost: one repaint of the marks and the strip = %d calls (%s)"):format(n, Cost.Top(by3, 3)))
    H.ok(n <= 90, "one repaint stays small: " .. n, Cost.Top(by3, 5))
    CN.SetOn(false) drain()
    H.ok(not s:IsShown() and mark(1) == nil and mark(2) == nil, "/bisg council off: marks and strip go at once")
    CN.SetOn(true) drain()
    H.ok(s:IsShown() and mark(1) == "NO", "and come back")
    RC.isCouncil = false
    frame.st:Refresh() drain()
    H.ok(not s:IsShown() and mark(1) == nil, "not on the council: nothing")

    -- the released guides, read as they are
    NS.WowheadBiS = keep.wh
    local old = {}
    for cls, specs in pairs(keep.wh) do for k, sp in pairs(specs) do if not BC.GuideKnows(sp) then old[#old + 1] = cls .. " " .. k end end end
    table.sort(old)
    H.say("   guides with no raid items yet: " .. table.concat(old, ", "))
    H.ok(BC.GuideKnows(keep.wh.ROGUE.combat) and BC.GuideKnows(keep.wh.WARRIOR.fury) and #old <= 6, "most guides know the raids")

    frame:Hide()
    _G.hooksecurefunc, _G.RCLootCouncil, _G.C_Item, _G.C_Timer = keep.hsf, keep.RC, keep.CI, keep.CT
    _G.IsShiftKeyDown, _G.GetNumGroupMembers = keep.shift, keep.N
    _G.BiSGuildSims, _G.BiSGuildRaids = keep.sims, keep.raids
    NS.Books().sims, NS.Books().raids, SM._imported, RD._imported = nil, nil, nil, nil
    BC._slot, BC._item, db.council, CN.hover = {}, nil, nil, nil
end

H.section("LOOK B: the banner, its numbers, SETTINGS as a page (22 Dec)")
do
    local K, LK, O, db = NS.K, NS.Look, NS.Opt, NS.DB()
    local keep = { raids = _G.BiSGuildRaids, roster = NS.Books().roster, sims = db.sims, logins = db.logins, Get = _G.GetTime }
    local clock = 100
    _G.GetTime = function() return clock end
    NS.Books().roster, NS.Books().raids, NS.Raids._imported = nil, nil, nil
    _G.BiSGuildRaids = { v = 1, at = 1797959911, from = "aigen", phases = {}, trees = {}, mvp = {}, armory = {},
        nights = { { id = "x", day = "2026-12-22", raid = "Onyxia's Lair", players = {} },
                   { id = "y", day = "2026-12-20", raid = "Hyjal Summit", players = {} } } }
    K.Hide()
    K.Show("raiders")
    local f = K.frame
    local b = f.banner
    H.eq(b.title:GetText(), "Last raid: Onyxia's Lair", "no roster for tonight: the banner names the last raid")
    H.ok(b.pic._texture:find("Banners\\249", 1, true), "with its painting", b.pic._texture)
    H.eq(b.boxes.signed.num:GetText(), "-", "no roster: SIGNED reads -, never 0")
    local nights = tonumber(b.boxes.nights.num:GetText())
    H.ok(nights and nights >= 2, "NIGHTS counts the bot's nights too", nights)
    H.eq(LK.Picture("Hyjal Summit"), "hyjal", "Hyjal has its own painting")
    H.eq(LK.Picture("The Barrow Deeps"), "barrow", "the Barrow Deeps too")
    H.eq(LK.Picture("Molten Core"), LK.ANY, "a raid with no painting: the guild hall")
    H.eq(LK.Picture(nil), LK.ANY, "no raid at all: the guild hall")
    for _, name in ipairs({ LK.ANY, LK.PICTURE.onyxia, LK.PICTURE.hyjal, LK.PICTURE.barrow }) do
        local fh = io.open("Media/Banners/" .. name .. ".blp", "rb")
        H.ok(fh, "the painting is in the addon: " .. name)
        if fh then fh:close() end
    end

    -- a number rolls to its new value, and then nothing runs
    b.boxes.nights.last = nights
    table.insert(_G.BiSGuildRaids.nights, { id = "z", day = "2026-12-19", raid = "Hyjal Summit", players = {} })
    for i = 1, 40 do table.insert(_G.BiSGuildRaids.nights, { id = "n" .. i, day = "2026-11-01", raid = "Hyjal Summit", players = {} }) end
    _G.BiSGuildRaids.at = _G.BiSGuildRaids.at + 1
    NS.Raids._imported = nil
    K.Paint()
    local want = #NS.Raids.Data().nights
    H.ok(want >= 40 and b.busy, "a new number: rolling", want)
    clock = clock + 0.1 LK.Beat(f)
    local mid = tonumber(b.boxes.nights.num:GetText())
    H.ok(mid and mid > nights and mid < want, "part of the way", mid)
    clock = clock + 1 LK.Beat(f)
    H.ok(tonumber(b.boxes.nights.num:GetText()) == want and not b.busy, "there, and still", b.boxes.nights.num:GetText())
    b.boxes.signed:Click()
    H.eq(K.page, "roster", "a number box is a door: SIGNED opens ROSTER")

    -- every word fits: the pills, the banner's boxes, both terminals
    db.sims = true
    for _, t in ipairs({ K.full, NS.GT.term }) do
        K.PlaceKeys(t)
        local last, bad = -1, {}
        for _, key in ipairs(K.TAB_ORDER) do
            local p = t.keys[key]
            local x = p:OffsetFor("TOPLEFT")
            if x < last or p.fs:GetStringWidth() > p:GetWidth() - 6 then bad[#bad + 1] = key end
            last = x + p:GetWidth()
        end
        H.ok(#bad == 0 and last <= t.W - 6, t.W .. " wide: eight pills, no two touching, each word inside its own", table.concat(bad, " ") .. " " .. last)
        for _, n in pairs(t.banner.boxes) do
            H.ok(n.label:GetStringWidth() <= n:GetWidth() - 4, "a number box holds its word")
        end
    end

    -- SETTINGS
    f.keys.settings:Click()
    local p = f.pages.settings
    H.ok(K.page == "settings" and p:IsShown(), "the SETTINGS pill opens the page")
    H.eq(#p.cards, #O.Rows(), "every row of the options window is a card")
    for _, t in ipairs({ K.full, NS.GT.term }) do
        H.ok(t.pages.settings.bottom <= t.bodyH, t.W .. " wide: every card inside the page", t.pages.settings.bottom .. " of " .. t.bodyH)
    end
    local by = {}
    for _, c in ipairs(p.cards) do by[c.key] = c end
    O.SetLogins(false) K.Paint()
    H.eq(by.logins.pill.fs:GetText(), "OFF", "a switch says its state in a word")
    by.logins:Click()
    H.ok(db.logins == true and by.logins.pill.fs:GetText() == "ON", "the card pressed: on, and it says so at once")
    by.logins.pill:Click()
    H.ok(db.logins == false and by.logins.pill.fs:GetText() == "OFF", "the pill pressed: off")
    local before = NS.Sims.ConsW().flask
    by.cons_flask.less:Click()
    H.ok(NS.Sims.ConsW().flask == before - 10 and by.cons_flask.value:GetText() == tostring(before - 10), "a stepper steps", by.cons_flask.value:GetText())
    by.cons_flask.more:Click()
    H.eq(NS.Sims.ConsW().flask, before, "and back")
    H.eq((K.Parse("settings", {}, {})), "settings", "typed: settings")

    local Cost = dofile("../_bisdev/dev/cost.lua")
    local n = Cost.Count(function() for _ = 1, 60 do LK.Beat(f) end end)
    H.eq(n, 0, "sixty frames with nothing rolling: no client calls")
    local n1 = Cost.Count(function() K.PaintGlance() end)
    H.ok(n1 <= 20, "one banner repaint: " .. n1 .. " client calls")

    K.Hide()
    _G.GetTime, _G.BiSGuildRaids = keep.Get, keep.raids
    NS.Books().roster, NS.Books().raids, NS.Raids._imported = keep.roster, nil, nil
    db.sims, db.logins, db.consW = keep.sims, keep.logins, nil
    K.page = "raiders"
end

H.section("LOOT: the loot tab by night and boss - RCLootCouncil's history, shared (11 Dec)")
do
    local LT, LX, K, X, lib = NS.Loot, NS.LootTab, NS.K, NS.X, _G.LibBiSComm
    local keep = { RC = rawget(_G, "RCLootCouncil"), num = _G.GetNumGuildMembers, info = _G.GetGuildRosterInfo,
                   date = rawget(_G, "date"), tip = _G.GameTooltip }
    _G.date = keep.date or os.date               -- the client has date(); the harness does not
    local ROSTER = { { "Kumlust-Dreamscythe", 1, "SHAMAN" }, { "Bigboss", 0, "WARRIOR" }, { "Memberguy", 4, "MAGE" },
                     { "Rai Shanks", 4, "ROGUE" }, { "Chainheal Ryangosling", 4, "SHAMAN" } }
    _G.GetNumGuildMembers = function() return #ROSTER end
    _G.GetGuildRosterInfo = function(i)
        local r = ROSTER[i]
        if not r then return nil end
        return r[1], "rank", r[2], 60, r[3], "", "", "", false, 0, r[3]
    end
    lib._guildDirty, X._ranksDirty, K._guildDirty = true, true, true
    LT.ledgers, NS.Books().loot = {}, nil
    -- RCLC's history as its saved variables keep it (Arn's PC, 10 Dec, Hyjal), through RCLootCouncil:GetHistoryDB()
    local function award(id, item, boss, resp, note)
        return { id = id, lootWon = "|cnIQ4:|Hitem:" .. item .. "::::::::60:1491:::::::::|h[Item " .. item .. "]|h|r",
                 boss = boss, response = resp, note = note, instance = "Hyjal Summit-20 Player", date = "2026/12/10",
                 time = "22:00:00", class = "ROGUE", votes = 3, isAwardReason = false }
    end
    local HIST = {
        ["Rai Shanks"] = { award("1796961604-1", 278215, "Bandalar, Summit Guardian", "Upgrade") },
        ["Bloodbow Whk"] = { award("1796962000-3", 278511, "Ancient of Decay", "Minor Upgrade",
            "idk like maybe good for me but not sure") },
        ["Tzedek Heltain"] = { award("1796961990-2", 278240, "Ancient of Decay", "BiS") },
        ["Chainheal Ryangosling"] = { award("1796961593-0", 278206, "Bandalar, Summit Guardian", "Upgrade") },
    }
    _G.RCLootCouncil = { GetHistoryDB = function(self) return HIST end }

    local f1 = LX.FromRC("Rai Shanks", HIST["Rai Shanks"][1])
    H.ok(f1 and f1.raid == "Hyjal Summit" and f1.t == 1796961604 and f1.ref == "1796961604-1"
         and f1.boss == "Bandalar, Summit Guardian" and f1.by == "rclc",
         "an RCLC award as ledger fields: the raid without its size, the time from RCLC's own id, the id kept")
    H.eq(LX.FromRC("Rai Shanks", { boss = "x" }), nil, "an entry with no item is not an award")
    H.eq(LX.ImportRC(), 4, "RCLC's four awards go into the ledger")
    H.eq(LX.ImportRC(), 0, "read again: nothing doubles")
    H.ok(LT.Ledger():Verify().ok, "and the ledger's chains stay whole")
    local nights = LX.Nights()
    local n = nights[1]
    H.ok(#nights == 1 and n.day == "2026-12-10" and n.raid == "Hyjal Summit" and n.count == 4,
         "one night: 2026-12-10, Hyjal Summit, 4 awards", n and (n.day .. " " .. n.raid .. " " .. n.count))
    H.ok(#n.bosses == 2 and n.bosses[1].name == "Bandalar, Summit Guardian" and n.bosses[2].name == "Ancient of Decay",
         "two bosses, in the order they fell")
    H.eq(n.bosses[1].awards[1].who, "Chainheal Ryangosling", "each boss's awards in the order they were made")
    LT.Ledger():Add("Bigboss", LX.FromRC("Rai Shanks", HIST["Rai Shanks"][1]))
    H.eq(LX.Nights()[1].count, 4, "the same RCLC award taken in by a second officer is shown once")
    H.eq(LX.RespColour("BiS"), "good", "BiS reads green")
    H.eq(LX.RespColour("Minor Upgrade"), "ink2", "anything else plain")

    -- THE PAGE
    local f = K.Show()
    H.ok(f.keys.loot ~= nil and f.keys.log == nil, "a LOOT tab where LOG was")
    f.keys.loot:Click()
    local p = f.pages.loot
    H.eq(K.page, "loot", "LOOT opens its page")
    local rows = p.grid.rows
    H.ok(rows[1].cells[1]:GetText() == "10 Dec   Hyjal Summit" and rows[1].cells[2]:GetText() == "4 awards", "the night's line first",
         rows[1].cells[1]:GetText())
    H.ok(#rows[1].cells == 5, "no council numbers: item, winner, response, boss, note")
    H.ok(rows[2].cells[1]:GetText():find("Item 278206", 1, true) and rows[2].cells[2]:GetText() == "Chainheal Ryangosling"
         and rows[2].cells[3]:GetText() == "Upgrade" and rows[2].cells[4]:GetText() == "Bandalar, Summit Guardian",
         "then each award: the item, its winner, the response, the boss")
    local noted
    for i, r in ipairs(rows) do if r:IsShown() and r.cells[5]:GetText():find("idk like maybe", 1, true) then noted = i end end
    H.ok(noted and rows[noted].cells[2]:GetText() == "Bloodbow Whk", "a council note is on its award's row")
    H.ok(p.panel.right:GetText():find("4 awards, 1 night", 1, true), "the corner counts them", p.panel.right:GetText())
    H.ok(not p.panel.hint:IsShown(), "no hint over the rows")
    -- hovering an award shows the item; a note shows itself whole
    local shown
    _G.GameTooltip = { SetOwner = function() end, Show = function() end, Hide = function() end,
                       SetHyperlink = function(_, l) shown = l end, SetText = function(_, t) shown = t end }
    local said = {}
    _G.GameTooltip.AddLine = function(_, t) said[#said + 1] = t end
    rows[2]:Fire("OnEnter")
    H.ok(shown and shown:find("^item:278206") ~= nil, "hovering an award shows the item's tooltip", shown)
    rows[noted].zones[3]:Fire("OnEnter")
    H.ok(said[1] == "idk like maybe good for me but not sure", "hovering a note shows it whole", said[1])
    said = {}
    rows[2].zones[2]:Fire("OnEnter")
    H.ok(shown:find("Bandalar", 1, true) and #said == 2, "hovering a boss: everything it dropped that night", #said)
    rows[2].zones[1]:Click()
    H.eq(K.key, "Chainheal Ryangosling", "a click on a winner opens their page")
    f.keys.loot:Click()
    -- a night's word: that night alone; EVERY NIGHT is the first
    p.nightPills[2]:Click()
    H.ok(LX.day == "2026-12-10" and rows[2]:IsShown(), "a night's word shows that night")
    p.nightPills[1]:Click()
    H.eq(LX.day, nil, "EVERY NIGHT shows them all")
    _G.GameTooltip = keep.tip
    -- empty: says where loot comes from
    LT.ledgers, NS.Books().loot = {}, nil
    _G.RCLootCouncil = nil
    K.Paint()
    H.ok(p.panel.hint:IsShown() and p.panel.hint:GetText():find("RCLootCouncil", 1, true), "no loot: the hint says where it comes from")
    _G.RCLootCouncil = { GetHistoryDB = function(self) return HIST end }
    f.keys.loot:Click()
    H.ok(p.panel.right:GetText():find("4 awards", 1, true), "opening the tab reads RCLC's history again")
    local Cost = dofile("../_bisdev/dev/cost.lua")
    local nP, byP = Cost.Count(function() K.Paint() end)
    H.say(("   cost: one LOOT repaint with 4 awards = %d calls (%s)"):format(nP, Cost.Top(byP, 3)))
    H.ok(nP <= 400, "one LOOT repaint stays small: " .. nP, Cost.Top(byP, 4))

    -- SHARING: officers offer, the rest ask, one officer answers line by line
    local function drain() for _ = 1, 60 do H.clock = H.clock + 3 H.RunTimers() end end
    local function ours(cmd)
        local out = {}
        for _, w in ipairs(H.wire) do
            if w.channel == "GUILD" and w.msg:find("|GLOG|" .. cmd .. "|", 1, true) then out[#out + 1] = w end
        end
        return out
    end
    local function hear(sender, w) lib:OnMessage("BiS", w.msg, "GUILD", sender) end
    drain()
    H.wire = {}
    X.Announce()
    drain()
    local lhave = ours("LHAVE")
    H.ok(lhave[1] and lhave[1].msg:find("Kumlust=4", 1, true), "an officer offers its ledger: each author's newest line",
         lhave[1] and lhave[1].msg)
    local full = LT.Ledger():Lines()
    -- a member with an empty ledger
    LT.ledgers, NS.Books().loot, LX.asked, LX.want = {}, nil, {}, {}
    _G.RCLootCouncil = nil
    H.wire = {}
    hear("Memberguy", lhave[1])
    drain()
    H.eq(#ours("LWANT"), 0, "a member's offer is not worth asking about")
    hear("Bigboss", lhave[1])
    hear("Bigboss", lhave[1])
    drain()
    local lwant = ours("LWANT")
    H.ok(#lwant == 1 and lwant[1].msg:find("|LWANT|Kumlust|1", 1, true), "an officer's longer chain is asked for, once",
         lwant[1] and lwant[1].msg)
    -- the officer's side: answers from its own ledger
    LT.ledgers, NS.Books().loot = {}, nil
    local L = LT.Ledger()
    for _, line in ipairs(full) do L:Accept(line, "file") end
    H.wire = {}
    X.handlers.LWANT("Memberguy", "Kumlust", "1")
    drain()
    local parts = ours("LLINE")
    local longest = 0
    for _, w in ipairs(parts) do longest = math.max(longest, #w.msg) end
    H.ok(#parts >= 4 and longest <= 250, ("4 lines go out in %d part(s), the longest %d characters"):format(#parts, longest))
    -- the member takes them in - from an officer only, and only whole
    LT.ledgers, NS.Books().loot, LX.inbox = {}, nil, {}
    for _, w in ipairs(parts) do hear("Memberguy", w) end
    H.eq(LT.Ledger():Head("Kumlust"), 0, "lines from a member are not taken")
    local bad = {}
    for i, w in ipairs(parts) do bad[i] = { channel = w.channel, msg = w.msg } end
    bad[1].msg = bad[1].msg:gsub("Item 278", "Item 279")
    for _, w in ipairs(bad) do hear("Bigboss", w) end
    H.eq(LT.Ledger():Head("Kumlust"), 0, "a line altered on the way fails its sum and the chain stops there")
    LT.ledgers, NS.Books().loot, LX.inbox = {}, nil, {}
    for _, w in ipairs(parts) do hear("Bigboss", w) end
    drain()
    H.eq(LT.Ledger():Head("Kumlust"), 4, "an officer's lines are taken, the item links' | intact")
    H.eq(LX.Nights()[1].count, 4, "and the member's LOOT tab shows the same night")
    H.ok(NS.Books().loot and #NS.Books().loot.lines == 4, "saved into the guild's books")

    _G.RCLootCouncil, _G.GetNumGuildMembers, _G.GetGuildRosterInfo, _G.date = keep.RC, keep.num, keep.info, keep.date
    lib._guildDirty, X._ranksDirty, K._guildDirty = true, true, true
    LT.ledgers, NS.Books().loot, LX.asked, LX.want, LX.inbox = {}, nil, {}, {}, {}
    K.Go("raiders")
end

H.section("THE COUNCIL PAGE IN THE GAME: RAIDERS, a raider, BOSSES, LOOT, NEW GEAR (23 Dec)")
do
    local K, TM, LX, X, RD, lib = NS.K, NS.Team, NS.LootTab, NS.X, NS.Raids, _G.LibBiSComm
    local keep = { num = _G.GetNumGuildMembers, info = _G.GetGuildRosterInfo, raids = _G.BiSGuildRaids, council = _G.BiSGuildCouncil,
                   date = rawget(_G, "date"), loot = NS.Books().loot, tip = _G.GameTooltip }
    _G.date = keep.date or os.date
    local MYRANK = 1
    local ROSTER = { { "Kumlust-Dreamscythe", nil, "SHAMAN" }, { "Tanky Mctest", 3, "WARRIOR" }, { "Healy Mctest", 3, "PRIEST" },
                     { "Zappy Mctest", 2, "MAGE" }, { "Benchy Mctest", 4, "ROGUE" } }
    _G.GetNumGuildMembers = function() return #ROSTER end
    _G.GetGuildRosterInfo = function(i)
        local r = ROSTER[i]
        if not r then return nil end
        local rank = r[2] or MYRANK
        return r[1], "rank" .. rank, rank, 60, r[3], "", "", "", false, 0, r[3]
    end
    local function p(name, cls, role, parses, o)
        o = o or {}
        local n, sum = 0, 0
        for _, v in pairs(parses) do n, sum = n + 1, sum + v end
        return { name = name, cls = cls, role = role, parses = parses, parse = n > 0 and math.floor(sum / n + 0.5) or nil,
                 flask = o.flask or 1, elixir = o.elixir or 0, pot = o.pot or 0, kills = o.kills or 1, deaths = o.deaths or 0, ff = o.ff or 0,
                 deathList = {}, ffSp = {}, ffOn = {} }
    end
    -- one 20-man night (sixteen people) and two ten-man nights in ONE raid week: two raid slots
    local big = { p("Tanky Mctest", "Warrior", "tank", { ["Big Tree"] = 40 }), p("Healy Mctest", "Priest", "healer", { ["Big Tree"] = 80 }),
                  p("Zappy Mctest", "Mage", "dps", { ["Big Tree"] = 10, ["Small Tree"] = 20 }, { flask = 0, elixir = 1, deaths = 20, ff = 30, kills = 2 }) }
    for i = 1, 13 do big[#big + 1] = p("Pug" .. i .. " Mctest", "Rogue", "dps", {}, { kills = 0 }) end
    local function raids()
        return { v = 1, at = 7000, from = "aigen", phases = {}, trees = {}, mvp = { from = "2026-12-08" },
            armory = { ["Tanky Mctest"] = { at = 1797998828, slots = { HEAD = { id = 11, il = 60, q = 4 }, CHEST = { id = 12, il = 61, q = 4 } } } },
            nights = {
                { day = "2026-12-22", raid = "Tree Hill", kills = 2, wipes = 1, players = big, awards = {}, pulls = {
                    { boss = "Big Tree", kill = false, pct = 12.5, dur = 100 }, { boss = "Big Tree", kill = true, dur = 125 },
                    { boss = "Small Tree", kill = true, dur = 61 } } },
                { day = "2026-12-19", raid = "The Hole", kills = 0, wipes = 1, awards = {}, players = { p("Zappy Mctest", "Mage", "dps", {}, { kills = 0 }) },
                  pulls = { { boss = "Hole King", kill = false, pct = 40, dur = 50 } } },
                { day = "2026-12-16", raid = "The Hole", kills = 0, wipes = 1, awards = {}, players = { p("Tanky Mctest", "Warrior", "tank", {}, { kills = 0 }) },
                  pulls = { { boss = "Hole King", kill = false, pct = 30, dur = 50 } } } } }
    end
    local function council()
        local function row(name, cls, role, o)
            local r = { name = name, cls = cls, role = role, n = 2, att = 2, of = 2, flask = 2, fe = 2, pot = 1, deaths = 4, ff = 2, parse = 50,
                        nights = { { day = "2026-12-16", raid = "The Hole", f = 1, e = 0, p = 0, kills = 0, of = 0, deaths = 1, ff = 0 },
                                   { day = "2026-12-22", raid = "Tree Hill", f = 1, e = 0, p = 1, kills = 2, of = 2, parse = 50, deaths = 3, ff = 2 } },
                        kitBad = {}, kitGood = {}, loot = {}, lootBis = 0, gearNew = {} }
            for k, v in pairs(o or {}) do r[k] = v end
            return r
        end
        return { v = 1, at = 7000, phase = "Phase 1", nights = 3, bosses = {}, tips = {},
            improve = { { head = "Flasks", line = "Bring **more** flasks" } },
            roster = { row("Tanky Mctest", "Warrior", "tank", { kitBad = { "No enchant on: **Back**" }, lootBis = 1,
                           loot = { { night = "2026-12-22", id = 77, item = "Tree Hat", response = "BiS" } },
                           sim = { dps = 500, spec = "Fury", ups = { { id = 78, item = "Tree Axe", gain = 31.4 } } },
                           gearNew = { { night = "2026-12-22", items = { { 77, "Tree Hat", 4, 60, "HEAD" }, { 79, "Grey Sock", 1, 1, "FEET" } } } } }),
                       row("Healy Mctest", "Priest", "healer", { kitGood = { "ok" }, sim = { heal = true, dps = 9, ups = {} } }),
                       row("Zappy Mctest", "Mage", "dps", { parse = 20, sim = { dps = 900, ups = {} } }),
                       row("Pug1 Mctest", "Rogue", nil, { n = 1, att = 1 }) },
            loot = { { night = "2026-12-22", t = 1797998828, id = 77, item = "Tree Hat", who = "Tanky Mctest", cls = "Warrior", boss = "Big Tree",
                       raid = "Tree Hill", response = "BiS", votes = 3, note = "secret words", replaced = "Old Hat", replacedId = 70,
                       tier = { item = "Hat of Glory" } } },
            gearNights = { { day = "2026-12-22", raid = "Tree Hill", rows = { { name = "Tanky Mctest", cls = "Warrior",
                t = { { 77, "Tree Hat", 4, 60, "HEAD" }, { 79, "Grey Sock", 1, 1, "FEET" } }, b = {}, a = { { 80, "Tree Belt", 3, 60, "WAIST" }, { 81, "Tree Ring", 3, 60, "FINGER" } } } } } } }
    end
    local function fresh(rank)
        MYRANK = rank
        lib._guildDirty, X._ranksDirty, K._guildDirty = true, true, true
        NS.Books().raids, NS.Books().council, RD._imported = nil, nil, nil
        _G.BiSGuildRaids, _G.BiSGuildCouncil = raids(), council()
        RD.Data() RD.Council()
    end
    local f = K.Show()
    local function rowOf(grid, key) for _, r in ipairs(grid.rows) do if r:IsShown() and r.key == key then return r end end end
    local function texts(row) local o = {} for i, c in ipairs(row.cells) do o[i] = tostring(c:GetText()) end return table.concat(o, "|") end
    --- every word on show anywhere in the terminal
    local function words()
        local o = {}
        for _, fs in ipairs(H.labels) do
            local u, on = fs._parent, fs._shown ~= false
            while u and u ~= f do if u._shown == false then on = false end u = u._parent end
            if on and u == f then o[#o + 1] = tostring(fs:GetText() or "") end
        end
        return table.concat(o, "\n")
    end

    -- AN OFFICER: the council's table
    fresh(1)
    K.Go("raiders")
    local pg = f.pages.raiders
    H.eq(pg.mode, "council", "an officer reads the council's numbers")
    H.ok(pg.grid.rows[1].cells[2]:GetText() == "TANKS   1" and pg.grid.rows[3].cells[2]:GetText() == "HEALERS   1"
         and pg.grid.rows[5].cells[2]:GetText() == "DPS   1", "tanks, healers, DPS, each with a count")
    H.eq(texts(rowOf(pg.grid, "Tanky Mctest")), "|Tanky Mctest|50|rank3|2/2|100%|100%|50%|2|1|1 issue|500|1  (1 BiS)", "a raider's row, column by column")
    H.eq(rowOf(pg.grid, "Healy Mctest").cells[12]:GetText(), "heal", "a healer has no DPS sim")
    H.ok(words():find("NOT IN THE GUILD   1", 1, true) and words():find("NO RAIDS YET   2", 1, true), "pugs and members with no raids, apart")
    H.ok(rowOf(pg.grid, "Tanky Mctest").box:IsShown() and not rowOf(pg.grid, "Benchy Mctest").box:IsShown(), "a parse box only where there is a parse")
    -- their page
    rowOf(pg.grid, "Tanky Mctest"):Click()
    local pp = f.pages.person
    H.ok(K.page == "raider" and pp:IsShown() and not f.pages.raider:IsShown(), "a raider the bot knows opens on their raids")
    H.eq(pp.grid.rows[1].cells[1]:GetText(), "22 Dec", "their newest night first")
    local w = words()
    H.ok(w:find("No enchant on: Back", 1, true) and w:find("+31 DPS", 1, true) and w:find("Tree Hat", 1, true) and not w:find("Grey Sock", 1, true),
         "gear notes without the web's marks, sim upgrades, loot, and no grey gear")
    f.subs[2]:Click()
    H.ok(f.pages.raider:IsShown() and f.pages.raider.gear.rows[1].cells[3]:GetText() == "60", "ARMORY: the card, from the Armory's copy")
    f.subs[1]:Click()
    pp.grid.rows[2]:Click()
    H.ok(K.page == "raids" and NS.RaidsTab.shown.night.day == "2026-12-16", "a click on a night opens it on RAIDS")
    -- LOOT and NEW GEAR
    K.Go("loot")
    H.ok(#f.pages.loot.grid.rows[2].cells == 7 and words():find("Hat of Glory", 1, true) and words():find("Old Hat", 1, true),
         "the council's loot: votes, what it replaced, the tier piece a token turns into")
    H.eq(#LX.Awards(), 1, "one award")
    NS.Loot.ledgers = {}
    NS.Books().loot = nil
    local link = "|cnIQ4:|Hitem:77::::|h[Tree Hat]|h|r"
    NS.Loot.Ledger():Add("Kumlust", { kind = "award", who = "Tanky Mctest", item = link, resp = "BiS", raid = "Tree Hill", boss = "Big Tree", ref = "a", t = 1797998800 })
    H.eq(#LX.Awards(), 1, "the same award in RCLC's history is not counted twice")
    NS.Loot.Ledger():Add("Kumlust", { kind = "award", who = "Healy Mctest", item = link, resp = "Upgrade", raid = "Tree Hill", boss = "Big Tree", ref = "b", t = 1797998900 })
    H.eq(#LX.Awards(), 2, "tonight's award, not in the bot's list yet, shows all the same")
    f.subs[2]:Click()
    local ng = f.pages.newgear
    H.eq(K.page, "newgear", "NEW GEAR, inside LOOT")
    H.eq(texts(ng.grid.rows[1]), "Tanky Mctest|Tree Hat||Tree Belt", "a raider's new gear side by side")
    H.eq(texts(ng.grid.rows[2]), "|||Tree Ring", "an item a line, the name once, no grey sock")
    -- BOSSES
    K.Go("bosses")
    local bp = f.pages.bosses
    H.ok(bp.tips[1]:IsShown() and bp.tips[1].body:GetText() == "Bring more flasks", "officers see where the raid can improve")
    H.ok(words():find("1 kill   2 pulls   fastest 2:05", 1, true) and words():find("0 kills   2 pulls   best 30%", 1, true), "a boss that is down, and one that is not")
    K.Go("Hole King <boss>")
    H.ok(words():find("best try     30%", 1, true), "its page says the best try")
    K.Go("Small Tree <boss>")
    H.ok(rowOf(f.pages.boss.grid, "Zappy Mctest") and not rowOf(f.pages.boss.grid, "Pug1 Mctest"), "who was there for the kill, not who was not")

    -- NOT AN OFFICER: the same pages from the raid nights, and nothing of the council's
    fresh(4)
    K.Go("raiders")
    H.eq(pg.mode, "bot", "a raider's table is counted from the raid nights")
    H.eq(texts(rowOf(pg.grid, "Tanky Mctest")), "|Tanky Mctest|40|rank3|2/2|100%|100%|0%|0|0|1  (1 BiS)", "their numbers, no gear notes, no sims")
    H.eq(rowOf(pg.grid, "Zappy Mctest").cells[3]:GetText(), "15", "the parse is the average over every kill")
    H.eq(rowOf(pg.grid, "Zappy Mctest").cells[5]:GetText(), "2/2", "two ten-man nights in one week are one raid")
    local leaks = {}
    local function look(where)
        local t = words()
        for _, s in ipairs({ "secret words", "Old Hat", "Hat of Glory", "Bring more", "No enchant on", "+31", "NEW GEAR", "Tree Belt" }) do
            if t:find(s, 1, true) then leaks[#leaks + 1] = where .. ": " .. s end
        end
    end
    for _, go in ipairs({ "raiders", "Tanky Mctest <raider>", "bosses", "loot", "newgear", "raids" }) do K.Go(go) look(go) end
    H.ok(#leaks == 0, "nothing of the council's on any page for a raider", table.concat(leaks, ", "))
    H.eq(K.page ~= "newgear" and LX.GearNights(), nil, "typed, NEW GEAR opens the loot instead")

    -- what a repaint costs, with a real roster's worth
    fresh(1)
    local Cost = dofile("../_bisdev/dev/cost.lua")
    for _, go in ipairs({ "raiders", "Tanky Mctest <raider>", "bosses", "loot", "newgear" }) do
        K.Go(go)
        local n, by = Cost.Count(function() K.Paint() end)
        H.say(("   cost: one repaint of %s = %d calls (%s)"):format(go, n, Cost.Top(by, 3)))
        H.ok(n <= 160, "a repaint of " .. go .. " stays small: " .. n, Cost.Top(by, 4))
    end

    NS.Books().raids, NS.Books().council, RD._imported = nil, nil, nil
    _G.BiSGuildRaids, _G.BiSGuildCouncil, _G.date = keep.raids, keep.council, keep.date
    _G.GetNumGuildMembers, _G.GetGuildRosterInfo = keep.num, keep.info
    lib._guildDirty, X._ranksDirty, K._guildDirty = true, true, true
    NS.Loot.ledgers, NS.Books().loot, TM.card = {}, keep.loot, "raids"
    K.Go("raiders")
end

H.section("THE CLA AND RPB SHEETS IN THE GAME (23 Dec)")
do
    local K, SH, RT = NS.K, NS.Sheets, NS.RaidsTab
    local keep = { raids = _G.BiSGuildRaids, sheets = _G.BiSGuildSheets, enc = _G.C_EncodingUtil, book = NS.Books().raids, tip = _G.GameTooltip,
                   cur = _G.GetCursorPosition, shift = _G.IsShiftKeyDown }
    H.eq(SH.Any(), false, "the repository's own Data/Sheets.lua is empty")
    -- an invented sheet: 40 rows x 12 columns, one row and one column stay, a merged title, a merged cell, notes
    local function sheet(title)
        local t = { { { 2, title }, 1, 1 } }
        for c = 4, 12 do t[1][c] = { 2, "H" .. c } end
        for r = 2, 40 do
            t[r] = { { 1, "Raider " .. r } }
            for c = 2, 12 do t[r][c] = (r + c) % 3 == 0 and { 3, r .. "x" .. c } or 1 end
        end
        t[5][2] = { 3, "Hat", "Enchant 803 [15]\nFiery\nItem 77: Tree Hat" }
        t[6][2], t[6][3] = { 3, "tall" }, 1
        t[10][3], t[10][4], t[10][5] = { 1, "long words run on" }, 1, { 1, "stop" }
        local o = { f = { 1, 1 }, c = {}, r = {}, t = t, m = { { 1, 1, 1, 3 }, { 6, 2, 9, 2 } }, d = { { 700, 30, 60, 20, "b9a3ee", "= legend", 13.3 } },
                    s = { { b = "ffffff", c = "000000", z = 13.3 }, { b = "d9d9d9", c = "000000", z = 13.3, h = "c", v = "m", e = "000000" },
                          { b = "f8aaaa", c = "112233", z = 9.3, h = "r", w = 1 } } }
        for c = 1, 12 do o.c[c] = c == 1 and 150 or 100 end
        for r = 1, 40 do o.r[r] = 21 end
        return o
    end
    local opened = 0
    local BOOK = { ["{A}"] = "issues", ["{B}"] = "fights", ["{C}"] = "General", ["{D}"] = "Hyjal issues" }
    _G.C_EncodingUtil = {
        DecodeBase64 = function(z) if type(z) ~= "string" then error("base64 wants text") end return (z:gsub("^b64:", "zlib:")) end,
        DecompressString = function(z, how) if how ~= 1 then error("zlib is 1") end return (z:gsub("^zlib:", "")) end,
        DeserializeJSON = function(j) opened = opened + 1 if not BOOK[j] then error("not JSON") end return sheet(BOOK[j]) end,
    }
    local function one(z) return { { n = "gear issues", z = "b64:" .. z }, { n = "fights", z = "b64:{B}" }, { n = "torn", z = "b64:nonsense" } } end
    local rpb = { { n = "General", z = "b64:{C}" } }
    for i = 2, 10 do rpb[i] = { n = "Physical - casts", z = "b64:{C}" } end
    local function night(day, raid, code) return { day = day, raid = raid, report = "https://example.test/reports/" .. code, kills = 1, wipes = 0, pulls = {}, players = {}, awards = {} } end
    NS.Books().raids, NS.Raids._imported = nil, nil
    _G.BiSGuildRaids = { v = 1, at = 9999999999, from = "aigen", phases = {}, trees = {}, armory = {}, nights = {
        night("2026-12-22", "Tree Hill", "AAA"), night("2026-12-22", "The Hole", "AAA"), night("2026-12-20", "Tree Hill", "NONE"), night("2026-12-16", "The Hole", "BBB") } }
    _G.BiSGuildSheets = { v = 1, at = 1, guild = NS.GuildKey(), sets = {
        { code = "AAA", zone = "The Hole", made = 1, cla = one("{D}"), rpb = rpb }, { code = "AAA", zone = "Tree Hill", made = 1, cla = one("{A}"), rpb = rpb },
        { code = "BBB", zone = "", made = 1, cla = one("{B}"), rpb = rpb } } }
    RT.view.id = nil
    local f = K.Show()
    K.Go("raids")
    H.eq(f.subs[1].fs:GetText() .. f.subs[2].fs:GetText() .. f.subs[3].fs:GetText() .. f.subs[4].fs:GetText(), "NIGHTSBOSSESCLARPB", "CLA and RPB beside NIGHTS and BOSSES")
    H.eq(opened, 0, "nothing is unpacked until somebody looks")
    f.subs[3]:Click()
    local v = f.pages.sheets.view
    H.eq(K.page, "cla", "CLA opens")
    H.ok(f.pages.sheets:IsShown() and not f.pages.raids:IsShown(), "in the page's place")
    H.eq(f.status:GetText(), SH.CREDIT, "who made the sheets is said")
    --- every word drawn, with where it is
    local function find(text)
        for i, q in ipairs(v.quads) do if q:IsShown() then for _, c in ipairs(q.cells) do
            if c.fs and c.fs:IsShown() and c.fs:GetText() == text then return c, i end
        end end end
    end
    H.eq(select(2, find("issues")), 1, "the night's raid picks its sheet (one report, two raids), the title in the corner that stays")
    H.eq(select(2, find("Raider 2")), 3, "names on the left, staying")
    H.eq(select(2, find("H4")), 2, "heads on top, staying")
    local z = SH.Zoom(v)
    local red = find("Hat")
    H.ok(math.abs(red.bg._color[1] - 0xf8 / 255) < 0.001 and math.abs(red.fs._color[3] - 0x33 / 255) < 0.001, "the sheet's own colours")
    H.eq(red.fs._justH, "RIGHT", "and its alignment")
    H.ok(find("tall").bg._h > 3 * 21 * z, "a merged cell is as tall as its rows")
    H.ok(math.abs(find("long words run on").fs._w - (200 * z - 6)) < 0.01, "long words run over the empty cell, up to the next filled one")
    H.eq(opened, 1, "one sheet unpacked")
    H.ok(v.legend[1]:IsShown() and v.legend[1]._parent == v.quads[2] and v.legend[1].fs:GetText() == "= legend", "the legend lies on the rows that stay")
    K.Paint()
    H.eq(opened, 1, "once: a repaint reads the open one")

    -- the wheel: down, across with Shift, and it stops at the last row and column
    v.area:Fire("OnMouseWheel", -1)
    H.eq(SH.view.row, 3, "the wheel goes three rows down")
    H.ok(find("issues") and not find("Raider 2") and find("Raider 5"), "the head stays, the names move")
    H.eq(select(2, find("tall")), 4, "a merged cell half scrolled away is still there")
    v.area:Fire("OnMouseWheel", -1)
    H.eq(find("tall") ~= nil, true, "from its last rows too")
    _G.IsShiftKeyDown = function() return true end
    v.area:Fire("OnMouseWheel", -1)
    H.eq(SH.view.col, 1, "Shift + wheel goes a column across")
    for _ = 1, 40 do v.area:Fire("OnMouseWheel", -1) end
    _G.IsShiftKeyDown = function() return false end
    for _ = 1, 40 do v.area:Fire("OnMouseWheel", -1) end
    local last = find("40x11") or find("40x2")
    H.ok(find("Raider 40") ~= nil and last ~= nil, "to the last row")
    H.ok((v.sheet.Y[41] - v.sheet.Y[SH.view.row + 2]) * z <= v.ah - 21 * z + 0.01, "and it is whole")
    H.ok((v.sheet.X[13] - v.sheet.X[SH.view.col + 2]) * z <= v.aw - 150 * z + 0.01, "as is the last column")
    for _ = 1, 40 do v.area:Fire("OnMouseWheel", 1) end
    H.eq(SH.view.row, 0, "and back to the top")
    SH.view.col = 0
    -- the drag: only while the button is down
    local cx, cy = 500, 500
    _G.GetCursorPosition = function() return cx, cy end
    H.eq(v.area:GetScript("OnUpdate"), nil, "nothing runs while the hand is off")
    v.area:Fire("OnMouseDown")
    cy = 500 + 21 * z * 5
    v.area:Fire("OnUpdate")
    H.eq(SH.view.row, 5, "pulled up five rows, it shows five rows further down")
    v.area:Fire("OnMouseUp")
    H.eq(v.area:GetScript("OnUpdate"), nil, "let go, it stops")
    SH.Home() K.Paint()
    -- a staying column with next to nothing in it is folded in the tab, whole in the big window
    local whole = v.sheet
    H.ok(whole.slim[2] == 150 and whole.X[2] == 150, "the names' column is never folded")
    BOOK["{E}"] = "wide"
    _G.BiSGuildSheets.sets[2].cla[4] = { n = "wide", z = "b64:{E}" }
    local make = _G.C_EncodingUtil.DeserializeJSON
    _G.C_EncodingUtil.DeserializeJSON = function(j) local o = make(j) if j == "{E}" then o.f[2] = 2 for k = 2, 40 do o.t[k][2], o.t[k][1] = o.t[k][1], 1 end o.m = {} end return o end
    v.tabs[4]:Hide() SH.view.tab.cla = 4 K.Paint()
    H.ok(v.sheet.slim[2] == 0 and v.sheet.X[2] == 150, "an empty one is")
    H.eq(select(2, find("Raider 2")), 3, "and the names still stay on the left")
    SH.view.tab.cla = 1 SH.Home() K.Paint()

    -- a note, and the game's own item tooltip with the enchant
    local said = {}
    _G.GameTooltip = { SetOwner = function() end, SetHyperlink = function(_, l) said[#said + 1] = l end, AddLine = function(_, l) said[#said + 1] = l end,
                       Show = function() end, Hide = function() said.hid = true end }
    local hit
    for _, b in ipairs(v.notes) do if b:IsShown() then hit = b end end
    hit:Fire("OnEnter")
    H.eq(said[1], "item:77:803", "hover an item: the game's tooltip with the enchant they wear")
    H.eq(said[4], "Fiery", "and the sheet's own note under it")
    H.ok(v.glow:IsShown(), "the row lights up")
    hit:Fire("OnLeave")
    H.ok(said.hid and not v.glow:IsShown(), "until the mouse leaves")

    -- tabs, zoom, RPB, nights
    v.tabs[2]:Click()
    H.ok(find("fights") and SH.view.tab.cla == 2, "the sheet's tabs along the bottom")
    v.tabs[3]:Click()
    H.ok(v.hint:IsShown() and v.hint:GetText():find("could not be unpacked", 1, true) and not v.quads[4]:IsShown(), "a torn sheet says so and breaks nothing")
    v.tabs[1]:Click()
    v.plus:Click()
    H.ok(SH.Zoom(v) > z and v.zoomFs:GetText() == "90%", "+ makes it bigger, and it is remembered", v.zoomFs:GetText())
    v.minus:Click()
    f.subs[4]:Click()
    H.ok(K.page == "rpb" and find("General"), "RPB")
    local edge = 0
    for _, b in ipairs(v.tabs) do edge = math.max(edge, (b:OffsetFor("BOTTOMLEFT")) + b._w) end
    H.ok(edge <= v.W, "all ten tabs of the RPB fit", edge)
    f.subs[3]:Click()
    v.older:Click()
    H.ok(find("Hyjal issues"), "> is the next raid: the other half of the same report")
    v.older:Click()
    H.ok(find("fights") and v.night:GetText():find("The Hole", 1, true), "and past the night without sheets to the one that has them")
    RT.view.id = "2026-12-20|Tree Hill"
    K.Paint()
    H.ok(v.hint:IsShown() and v.hint:GetText():find("No sheets for this raid yet", 1, true), "a night without sheets says when they come")
    RT.view.id = nil
    K.Paint()

    -- the big window
    v.open:Click()
    local big = SH.frame
    H.ok(big:IsShown() and math.abs(big._w / big._h - 1.43) < 0.01, "BIG WINDOW, 1.43 : 1")
    big.view.kinds.rpb:Click()
    H.eq(SH.view.kind, "rpb", "with its own CLA and RPB")
    big:Hide()

    -- what drawing costs
    local Cost = dofile("../_bisdev/dev/cost.lua")
    K.Go("cla")
    local cells = 0
    for _, q in ipairs(v.quads) do for _, c in ipairs(q.cells) do if c.bg:IsShown() then cells = cells + 1 end end end
    local n = Cost.Count(function() SH.Scroll(v, 1, 0) end)
    H.say(("   cost: one turn of the wheel draws %d cells, %d client calls beside them"):format(cells, n))
    H.ok(cells > 50 and cells <= 400 and n <= 10, "only the cells on show are drawn: " .. cells .. " of " .. 40 * 12)
    local frames = #H.frames
    for _ = 1, 20 do SH.Scroll(v, 1, 0) SH.Scroll(v, -1, 0) end
    H.eq(#H.frames, frames, "and scrolling makes no new frames")

    -- another guild's file, an old client, no file
    _G.BiSGuildSheets.guild = "Other People"
    K.Go("raids")
    H.ok(not f.subs[3]:IsShown() and SH.Any() == false, "another guild's sheets are never shown")
    _G.BiSGuildSheets.guild = NS.GuildKey()
    _G.C_EncodingUtil, SH.got = nil, nil
    K.Go("cla")
    H.ok(v.hint:IsShown() and v.hint:GetText():find("cannot unpack", 1, true), "a client without the unpacker says so")
    _G.BiSGuildSheets = nil
    H.eq(K.Go("cla"), "raids", "no file: typed, CLA opens the raids")

    _G.BiSGuildRaids, _G.BiSGuildSheets, _G.C_EncodingUtil, _G.GameTooltip = keep.raids, keep.sheets, keep.enc, keep.tip
    _G.GetCursorPosition, _G.IsShiftKeyDown = keep.cur, keep.shift
    NS.Books().raids, NS.Raids._imported, BiSGuildDB.sheetZoom, RT.view.id = keep.book, nil, nil, nil
    K.Go("raiders")
end

dofile(HERE .. "/deckapp.lua")(H, NS)

H.report()
