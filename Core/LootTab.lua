--[[
  BiSGuild :: Core/LootTab.lua - the terminal's LOOT tab (11 Dec 2026).

  Arn: "we can get rid of the log tab and put a loot tab like rclc history". He picked, from three sketches:
  C, BY NIGHT AND BOSS (each night, each boss, what dropped and who got it, notes under the award);
  RCLC + SHARE IT (RCLootCouncil's history read into our ledger, which officers share, so every officer sees
  every award, even on a night they missed); everyone in the guild sees it. LOG left the row the same day:
  the paste window is the RAIDERS bar's IMPORT LOG button now (and still `/bisg paste`, and typing "log").

  THREE PARTS:
    * RCLC -> LEDGER (LT.ImportRC): RCLootCouncil's own history, through its own RCLootCouncil:GetHistoryDB()
      (the client's faction-realm table: name -> list of awards). RCLC keeps it only on the master looter's
      and the council's PCs. Each award goes into this guild's ledger (Core/Loot.lua, LibBiSLedger) ONCE, as
      kind "award", by "rclc", ref = RCLC's own award id (the same id on every council PC, so two officers who
      both took it in are one award on the page). Read at login and whenever the tab opens.
    * THE PAGE (K.BuildLoot / K.PaintLoot), since 23 Dec 2026 the loot council web page's table (Arn: "make it like the
      lc webpage we made"): a line per night, then an award a row - item, winner, response, boss, note, and for officers
      in a guild with the bot the votes and what it replaced (Data/Council.lua, through ns.Raids.Council()). LX.Awards()
      is both sources as one list. NEW GEAR (K.BuildNewGear), officers only, is the page's gear by night.
    * SHARING (Share's MOD "GLOG", officers believed, like the nights):
        LHAVE |<author>=<seq>;...           an officer, with its other HAVE lines (X.Announce), and after an import
        LWANT |<author>|<from seq>          anyone whose copy of that author's chain is shorter
        LLINE |<author>|<seq>|i|n|<part>    one officer answers, one ledger line at a time (LT.MAX_SEND a turn),
                                            the line escaped (% | tab) - its checksum is the ledger's own
      A line is taken in through L:Accept, so a damaged or forged line fails its sum or its chain - never repaired.
]]
local ADDON, ns = ...

local LT = ns.Loot
local K = ns.K
local LX = {}
ns.LootTab = LX

LX.NIGHT_SHIFT = 6 * 3600     -- an award before 06:00 belongs to the night before (raids run past midnight)
LX.MAX_SEND = 40              -- ledger lines one officer sends for one LWANT
LX.MAX_HAVE = 220             -- characters of one LHAVE line
LX.asked = {}                 -- [author] = GetTime() somebody asked for it
LX.started = {}               -- [author] = GetTime() somebody's first part went past
LX.want = {}                  -- [author] = the head an officer said it holds
LX.inbox = {}

local function Now() return GetTime and GetTime() or 0 end
local function After(t, fn) if C_Timer and C_Timer.After then C_Timer.After(t, fn) end end
local function X() return ns.X end
local function plain(v)
    if issecretvalue then
        local ok, s = pcall(issecretvalue, v)
        if not ok or s then return nil end
    end
    return v
end

--------------------------------------------------------------------
-- RCLootCouncil's history -> the ledger
--------------------------------------------------------------------

--- RCLC's history table (name -> { award, ... }) or nil: only through RCLC's own accessor.
function LX.RCHistory()
    local A = rawget(_G, "RCLootCouncil")
    if type(A) ~= "table" or type(A.GetHistoryDB) ~= "function" then return nil end
    local ok, db = pcall(A.GetHistoryDB, A)
    if ok and type(db) == "table" then return db end
    return nil
end

local function str(v) return type(v) == "string" and v or "" end

--- One RCLC history entry as ledger fields, or nil. "Hyjal Summit-20 Player" -> "Hyjal Summit".
function LX.FromRC(name, e)
    if type(name) ~= "string" or name == "" or type(e) ~= "table" then return nil end
    local item = str(e.lootWon)
    if item == "" then return nil end
    local id = str(e.id)
    local t = tonumber(id:match("^(%d+)"))
    if not t and time then
        local y, mo, d = str(e.date):match("^(%d+)/(%d+)/(%d+)$")
        local h, mi, s = str(e.time):match("^(%d+):(%d+):(%d+)$")
        if y then
            t = time({ year = tonumber(y), month = tonumber(mo), day = tonumber(d),
                       hour = tonumber(h) or 20, min = tonumber(mi) or 0, sec = tonumber(s) or 0 })
        end
    end
    if not t then return nil end
    local inst = str(e.instance)
    local raid = inst:match("^(.-)%-%d+ Player$") or inst
    return { kind = "award", who = name:match("^([^%-]+)") or name, item = item, resp = str(e.response),
             note = str(e.note), boss = str(e.boss), raid = raid, by = "rclc",
             ref = id ~= "" and id or (name .. "|" .. item .. "|" .. t), t = t }
end

--- Every RCLC award not yet in the ledger goes in, under our name. Returns how many were new.
function LX.ImportRC()
    local L = LT and LT.Ledger()
    local db = LX.RCHistory()
    if not (L and db) then return 0 end
    local have = {}
    for _, ev in pairs(L.byId) do
        if ev.kind == "award" and ev.ref ~= "" then have[ev.ref] = true end
    end
    local me = (UnitName and UnitName("player")) or "?"
    local new = 0
    -- oldest first, so the chain reads in the order the awards were made
    local list = {}
    for name, entries in pairs(db) do
        if type(entries) == "table" then
            for _, e in ipairs(entries) do
                local f = LX.FromRC(name, e)
                if f and not have[f.ref] then have[f.ref] = true list[#list + 1] = f end
            end
        end
    end
    table.sort(list, function(a, b) if a.t ~= b.t then return a.t < b.t end return a.ref < b.ref end)
    for _, f in ipairs(list) do
        if L:Add(me, f) then new = new + 1 end
    end
    if new > 0 then
        LT.Save()
        local x = X()
        if x and x.IsOfficer(x.Me()) then
            local line = LX.HaveLine()
            if line ~= "" then x.Send("LHAVE", line) end
        end
    end
    return new
end

--------------------------------------------------------------------
-- the page's shape: nights -> bosses -> awards
--------------------------------------------------------------------

--- Awards grouped by night (date + raid) and boss, newest night first; inside a night, bosses and awards in the
--- order they happened. The same RCLC award taken in by two officers (same ref) is one award.
function LX.Nights()
    local L = LT and LT.Ledger()
    if not L then return {} end
    local evs = L:Events(function(ev) return ev.kind == "award" end)
    local seen, nights, byKey = {}, {}, {}
    for i = #evs, 1, -1 do
        local ev = evs[i]
        local dk = ev.ref ~= "" and ev.ref or (ev.author .. "#" .. ev.seq)
        if not seen[dk] then
            seen[dk] = true
            local day = date("%Y-%m-%d", (tonumber(ev.t) or 0) - LX.NIGHT_SHIFT)
            local key = day .. "|" .. ev.raid
            local n = byKey[key]
            if not n then
                n = { day = day, raid = ev.raid, bosses = {}, bossBy = {}, count = 0 }
                byKey[key] = n
                nights[#nights + 1] = n
            end
            local bname = ev.boss ~= "" and ev.boss or "other loot"
            local b = n.bossBy[bname]
            if not b then
                b = { name = bname, awards = {} }
                n.bossBy[bname] = b
                n.bosses[#n.bosses + 1] = b
            end
            b.awards[#b.awards + 1] = { item = ev.item, who = ev.who, resp = ev.resp, note = ev.note, t = ev.t }
            n.count = n.count + 1
        end
    end
    table.sort(nights, function(a, b) if a.day ~= b.day then return a.day > b.day end return a.raid < b.raid end)
    return nights
end

--- The council's loot list (officers in a guild with the bot), or nil.
local function CouncilLoot()
    local c = ns.Raids and ns.Raids.Council()
    return c and type(c.loot) == "table" and c.loot or nil
end

LX.SAME = 300            -- one award in both sources: the same winner and item, this many seconds apart at most

--- Every award, newest first: { t, day, raid, boss, item, id, who, cls, resp, note, votes, replaced, replacedId, tier }.
--- The ledger is up to the minute (tonight's awards are in it before the bot has read them) and the council's list knows
--- more about each, so an award in both is the council's.
function LX.Awards()
    local out, by = {}, {}
    for _, e in ipairs(CouncilLoot() or {}) do
        local a = { t = tonumber(e.t) or 0, day = e.night, raid = str(e.raid), boss = str(e.boss), item = e.item, id = tonumber(e.id),
                    who = str(e.who), cls = e.cls, resp = str(e.response), note = str(e.note), votes = tonumber(e.votes),
                    replaced = e.replaced, replacedId = tonumber(e.replacedId), tier = type(e.tier) == "table" and e.tier or nil }
        out[#out + 1] = a
        local k = a.who:lower() .. "|" .. tostring(a.id)
        by[k] = by[k] or {}
        table.insert(by[k], a)
    end
    for _, n in ipairs(LX.Nights()) do
        for _, b in ipairs(n.bosses) do
            for _, e in ipairs(b.awards) do
                local id = tonumber(e.item) or tonumber(tostring(e.item):match("item:(%d+)"))
                local t, twin = tonumber(e.t) or 0, false
                for _, a in ipairs(by[str(e.who):lower() .. "|" .. tostring(id)] or {}) do
                    if not a.taken and math.abs(a.t - t) <= LX.SAME then a.taken, twin = true, true break end
                end
                if not twin then
                    out[#out + 1] = { t = t, day = n.day, raid = n.raid, boss = b.name, item = e.item, id = id, who = str(e.who),
                                      resp = str(e.resp), note = str(e.note) }
                end
            end
        end
    end
    for i, a in ipairs(out) do a.i = i end
    table.sort(out, function(a, b)
        if a.day ~= b.day then return tostring(a.day) > tostring(b.day) end
        if a.raid ~= b.raid then return a.raid < b.raid end
        if a.t ~= b.t then return a.t < b.t end
        return a.i < b.i
    end)
    return out
end

--- The page as lines: { kind = "night" } then its { kind = "award", a = award }. day: only that night.
function LX.Lines(awards, day)
    local out, head = {}, nil
    for _, a in ipairs(awards) do
        if not day or a.day == day then
            if not head or head.day ~= a.day or head.raid ~= a.raid then
                head = { kind = "night", day = a.day, raid = a.raid, n = 0 }
                out[#out + 1] = head
            end
            head.n = head.n + 1
            out[#out + 1] = { kind = "award", a = a }
        end
    end
    return out
end

local RESP = { bis = "good", ["best in slot"] = "good", upgrade = "gold" }
function LX.RespColour(resp)
    return RESP[tostring(resp or ""):lower()] or "ink2"
end

--------------------------------------------------------------------
-- the page
--------------------------------------------------------------------

LX.EMPTY = "No loot on record yet.\n\nThe loot council's RCLootCouncil history is read in by itself - at login and "
    .. "whenever this tab opens - on every PC that has it (the master looter's and the council's). Officers share "
    .. "it with the guild, so everyone's tab fills in once an officer who has it is online."
LX.day = nil             -- LOOT's night, nil = every night
LX.gearDay = 1           -- NEW GEAR's night, by its place in the list

--- A row of night pills, as many as fit. p.nightPills[i].at is what the painter hung on it.
local function NightPills(parent, width, first, w, pick)
    local out, x = {}, 6
    if first then
        out[1] = ns.Team.Pill(parent, first, x, 23, 74, function() pick(nil) end)
        x = x + 78
    end
    while x + w <= width - 6 do
        local b
        b = ns.Team.Pill(parent, "", x, 23, w, function() pick(b.at) end)
        out[#out + 1] = b
        x = x + w + 4
    end
    return out
end

--- The class of a winner: the list's own word, else the guild roster's.
local function classRGB(a)
    local m = not a.cls and K.Member(a.who)
    return ns.RaidsTab.ClassRGB(a.cls or (m and m.class))
end

--- An item's words and quality: the client's once it knows the item, else what the list wrote.
local function itemWords(a)
    if a.id and a.item and not tostring(a.item):find("|H", 1, true) then
        local known, q = K.Item(a.id)
        if q then return known, q end
    end
    return tostring(a.item or "?"), nil
end

--- A winner's tooltip: what they won this phase, how often they come, how they parse.
function LX.WinnerTip(a)
    local lines = {}
    local r = ns.Team.Person(a.who)
    if r then
        lines[1] = { ("%d of %d raids%s"):format(tonumber(r.att) or 0, tonumber(r.of) or 0, r.parse and ("   parse " .. r.parse) or ""), "ink2" }
    end
    local mine = ns.Team.LootBy()(a.who)
    for i, w in ipairs(mine and mine.awards or {}) do
        if i > 12 then lines[#lines + 1] = { ("and %d more"):format(#mine.awards - 12), "muted" } break end
        lines[#lines + 1] = { ("%s  %s  -  %s"):format(ns.Team.Day(w.day), (itemWords(w)), w.resp), LX.RespColour(w.resp) }
    end
    lines[#lines + 1] = { "click: their page", "muted" }
    return { a.who, lines }
end

--- A boss's tooltip: everything it dropped that night.
function LX.BossTip(a)
    local lines = {}
    for _, w in ipairs(LX.Awards()) do
        if w.day == a.day and w.boss == a.boss then
            lines[#lines + 1] = { ("%s  -  %s  (%s)"):format((itemWords(w)), w.who, w.resp), LX.RespColour(w.resp) }
        end
    end
    return { a.boss .. "  " .. ns.Team.Day(a.day), lines }
end

LX.COLS = {
    council = { { "ITEM", 276, "LEFT" }, { "WINNER", 118, "LEFT" }, { "RESPONSE", 68, "LEFT" }, { "VOTES", 36, "RIGHT" },
                { "BOSS", 132, "LEFT" }, { "REPLACED", 116, "LEFT" }, { "NOTE", 100, "LEFT" } },
    plain = { { "ITEM", 270, "LEFT" }, { "WINNER", 160, "LEFT" }, { "RESPONSE", 100, "LEFT" }, { "BOSS", 170, "LEFT" },
              { "NOTE", 160, "LEFT" } },
}

function K.BuildLoot(page, bodyH, width)
    local ui = K.ui
    width = width or K.W
    local panel = ui.Panel(page, "LOOT", 8, 0, width - 16, bodyH - 4)
    panel.hint = ui.Text(panel, 13, "ink2")
    panel.hint:SetPoint("TOPLEFT", 16, -62)
    panel.hint:SetWidth(width - 64)
    if panel.hint.SetWordWrap then panel.hint:SetWordWrap(true) end
    panel.hint:SetText(LX.EMPTY)
    page.panel, page.tables = panel, {}
    page.nightPills = NightPills(panel, width - 16, "EVERY NIGHT", 52, function(day)
        LX.day = day
        if page.grid then page.grid.offset = 0 end
        K.Paint()
    end)
    --- The table with or without the council's columns, built the first time it shows.
    function page:Table(kind)
        local t = self.tables[kind]
        if t then return t end
        t = CreateFrame("Frame", nil, panel)
        t:SetPoint("TOPLEFT", 0, -41)
        t:SetSize(width - 16, bodyH - 45)
        t.w, t.h = width - 16, bodyH - 45
        local heads, cols = {}, {}
        t.at = {}
        for i, c in ipairs(LX.COLS[kind]) do heads[i], cols[i], t.at[c[1]] = c[1], { c[2], c[3] }, i end
        t.grid = ui.Grid(t, heads, cols, K.LIST_ROWS, 0, function(name) K.Go(name .. " <raider>") end)
        for _, row in ipairs(t.grid.rows) do
            row:HookScript("OnEnter", function(self)
                local a = self.line
                if not a then return end
                ns.Team.ItemTip(self, a.id or a.item, a.tier and ("Turns into " .. tostring(a.tier.item)) or nil)
            end)
            row:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
            row.zones = { ns.Team.Zone(row, t.at.WINNER, LX.WinnerTip), ns.Team.Zone(row, t.at.BOSS, LX.BossTip),
                          ns.Team.Zone(row, t.at.NOTE, function(a) return a.note ~= "" and { a.who, { { a.note, "ink" } } } or nil end) }
            if t.at.REPLACED then
                row.zones[4] = ns.Team.Zone(row, t.at.REPLACED, function(a, z) ns.Team.ItemTip(z, a.replacedId) end)
            end
        end
        self.tables[kind] = t
        return t
    end
    return page
end

function K.PaintLoot(p)
    local ui = K.ui
    if not LX._readThisOpen then
        LX._readThisOpen = true                       -- once per opening of the tab, not on every repaint
        LX.ImportRC()
    end
    local awards = LX.Awards()
    local days, seen = {}, {}
    for _, a in ipairs(awards) do if not seen[a.day] then seen[a.day] = true days[#days + 1] = a.day end end
    if LX.day and not seen[LX.day] then LX.day = nil end
    for i, b in ipairs(p.nightPills) do
        local day = days[i - 1]
        if i == 1 then
            b:Lit(LX.day == nil)
        elseif day then
            b.at = day
            b.fs:SetText(ns.Team.Day(day))
            b:Lit(LX.day == day)
            b:Show()
        else
            b.at = nil
            b:Hide()
        end
    end
    local kind = CouncilLoot() and "council" or "plain"
    local t = p:Table(kind)
    for k, o in pairs(p.tables) do if k == kind then o:Show() else o:Hide() end end
    local g, at = t.grid, t.at
    p.grid = g
    local lines = LX.Lines(awards, LX.day)
    local off = ui.Scroll(g, #lines)
    for i, row in ipairs(g.rows) do
        local l = lines[i + off]
        row.line = nil
        if l and l.kind == "award" then
            local a = l.a
            local words, q = itemWords(a)
            if a.tier then words = words .. ns.T.text("muted", "  > ") .. ns.T.text("gold", tostring(a.tier.item or "")) end
            local say = { [at.ITEM] = words, [at.WINNER] = a.who, [at.RESPONSE] = a.resp, [at.BOSS] = a.boss, [at.NOTE] = a.note }
            local tone = { [at.ITEM] = ns.Team.QualityRGB(q) or "ink", [at.WINNER] = classRGB(a) or "ink",
                           [at.RESPONSE] = LX.RespColour(a.resp), [at.BOSS] = "ink2", [at.NOTE] = "muted" }
            if at.VOTES then
                say[at.VOTES], tone[at.VOTES] = a.votes or "-", "ink2"
                say[at.REPLACED], tone[at.REPLACED] = a.replaced or "-", "muted"
            end
            ui.SetRow(row, a.who, say, tone)
            row.who, row.line = a.who, a
        else
            ui.SetRow(row, nil, l and { ("%s   %s"):format(ns.Team.Day(l.day), l.raid ~= "" and l.raid or "raid"),
                ("%d award%s"):format(l.n, l.n == 1 and "" or "s") } or {}, { "gold", "muted" })
            if l then row:Show() end
        end
        for _, z in ipairs(row.zones) do if row.line then z:Show() else z:Hide() end end
    end
    p.panel.right:SetText(("%d award%s, %d night%s"):format(#awards, #awards == 1 and "" or "s", #days,
        #days == 1 and "" or "s") .. ui.Showing(g))
    if #lines == 0 then p.panel.hint:Show() else p.panel.hint:Hide() end
end

--------------------------------------------------------------------
-- NEW GEAR: what each raider put on, night by night (the council page's table; officers)
--------------------------------------------------------------------

function LX.GearNights()
    local c = ns.Raids and ns.Raids.Council()
    return c and type(c.gearNights) == "table" and #c.gearNights > 0 and c.gearNights or nil
end

--- A night's rows: a raider's three lists side by side, an item a line, rare or better.
function LX.GearLines(night)
    local out = {}
    for _, r in ipairs(type(night.rows) == "table" and night.rows or {}) do
        local lists, most = {}, 0
        for k, key in ipairs({ "t", "b", "a" }) do
            lists[k] = {}
            for _, i in ipairs(type(r[key]) == "table" and r[key] or {}) do
                if (tonumber(i[3]) or 0) >= 3 then lists[k][#lists[k] + 1] = i end
            end
            most = math.max(most, #lists[k])
        end
        for n = 1, most do
            out[#out + 1] = { name = r.name, cls = r.cls, first = n == 1, [1] = lists[1][n], [2] = lists[2][n], [3] = lists[3][n] }
        end
    end
    return out
end

function K.BuildNewGear(page, bodyH, width)
    local ui = K.ui
    width = width or K.W
    local panel = ui.Panel(page, "NEW GEAR", 8, 0, width - 16, bodyH - 4)
    page.panel = panel
    page.nightPills = NightPills(panel, width - 16, nil, 73, function(i)
        LX.gearDay = i or 1
        page.grid.offset = 0
        K.Paint()
    end)
    page.grid = ui.Grid(panel, { "RAIDER", "PUT ON DURING THE RAID", "NEW SINCE THEIR LAST RAID", "ON THE ARMORY AFTER" },
        { { 170, "LEFT" }, { 232, "LEFT" }, { 232, "LEFT" }, { 232, "LEFT" } }, K.LIST_ROWS, 41,
        function(name) K.Go(name .. " <raider>") end)
    for _, row in ipairs(page.grid.rows) do
        row.zones = {}
        for k = 1, 3 do
            row.zones[k] = ns.Team.Zone(row, k + 1, function(l, z) if l[k] then ns.Team.ItemTip(z, l[k][1]) end end)
        end
    end
    panel.hint = ui.Text(panel, 13, "ink2")
    panel.hint:SetPoint("TOPLEFT", 16, -66)
    panel.hint:SetText("Nobody put on anything new that night.")
    return page
end

function K.PaintNewGear(p)
    local ui = K.ui
    local nights = LX.GearNights() or {}
    if not nights[LX.gearDay] then LX.gearDay = 1 end
    for i, b in ipairs(p.nightPills) do
        local n = nights[i]
        if n then
            b.at = i
            -- two raids in one evening: the raid's first word tells them apart
            b.fs:SetText(ns.Team.Day(n.day) .. " " .. (tostring(n.raid or ""):gsub("^The ", ""):match("^%a+") or ""))
            b:Lit(i == LX.gearDay)
            b:Show()
        else
            b.at = nil
            b:Hide()
        end
    end
    local night = nights[LX.gearDay]
    local lines = night and LX.GearLines(night) or {}
    local g = p.grid
    local off = ui.Scroll(g, #lines)
    for i, row in ipairs(g.rows) do
        local l = lines[i + off]
        row.line = l
        if l then
            local say, tone = { (l.first or i == 1) and l.name or "" }, { ns.RaidsTab.ClassRGB(l.cls) or "ink" }
            for k = 1, 3 do
                local it = l[k]
                say[k + 1] = it and it[2] or ""
                tone[k + 1] = it and ns.Team.QualityRGB(it[3]) or "ink"
            end
            ui.SetRow(row, l.name, say, tone)
            row.who = l.name
        else
            ui.SetRow(row, nil, {})
        end
    end
    p.panel.right:SetText(night and (ns.Team.Day(night.day) .. "  " .. tostring(night.raid or "") .. ui.Showing(g)) or "")
    if #lines == 0 then p.panel.hint:Show() else p.panel.hint:Hide() end
end


--------------------------------------------------------------------
-- sharing over GLOG
--------------------------------------------------------------------

local function esc(s) return (s:gsub("%%", "%%25"):gsub("|", "%%7C"):gsub("\t", "%%09")) end
local function unesc(s) return (s:gsub("%%09", "\t"):gsub("%%7C", "|"):gsub("%%25", "%%")) end
LX.esc, LX.unesc = esc, unesc

local function okAuthor(a) return type(a) == "string" and a ~= "" and #a <= 48 and not a:find("[=;|]") end

--- "<author>=<seq>;..." for every author in our ledger, longest chains first, at most LX.MAX_HAVE characters.
function LX.HaveLine()
    local L = LT and LT.Ledger()
    if not L then return "" end
    local list = {}
    for author in pairs(L.chains) do
        local head = L:Head(author)
        if head > 0 and okAuthor(author) then list[#list + 1] = { author, head } end
    end
    table.sort(list, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
    local out, n = {}, 0
    for _, e in ipairs(list) do
        local s = e[1] .. "=" .. e[2]
        if n + #s + 1 > LX.MAX_HAVE then break end
        out[#out + 1] = s
        n = n + #s + 1
    end
    return table.concat(out, ";")
end

function LX.Ask(author)
    local L = LT and LT.Ledger()
    local x = X()
    if not (L and x) then return end
    local head = L:Head(author)
    if (LX.want[author] or 0) <= head then return end
    local a = LX.asked[author]
    if a and Now() - a < 90 then return end
    LX.asked[author] = Now()
    After(2 + math.random() * 4, function() x.Send("LWANT", author, head + 1) end)
end

local H = ns.X and ns.X.handlers
if H then
    H.LHAVE = function(sender, line)
        local x = X()
        if not x.IsOfficer(sender) or type(line) ~= "string" then return end
        local L = LT and LT.Ledger()
        if not L then return end
        for author, seq in line:gmatch("([^=;]+)=(%d+)") do
            seq = tonumber(seq)
            if okAuthor(author) and seq and seq > L:Head(author) then
                LX.want[author] = math.max(LX.want[author] or 0, seq)
                LX.Ask(author)
            end
        end
    end
    H.LWANT = function(sender, author, from)
        local x = X()
        from = tonumber(from)
        if not (okAuthor(author) and from and from >= 1) then return end
        LX.asked[author] = Now()                     -- somebody asked: the answer goes to all
        local L = LT and LT.Ledger()
        if not (L and x.IsOfficer(x.Me())) or L:Head(author) < from then return end
        local key = author .. "|" .. from
        LX.answering = LX.answering or {}
        if LX.answering[key] then return end
        LX.answering[key] = true
        local asked = Now()
        After(1 + math.random() * 3, function()
            LX.answering[key] = nil
            if (LX.started[author] or -1) >= asked then return end     -- another officer is on it
            local c = L.chains[author]
            if not c then return end
            for seq = from, math.min(c.head, from + LX.MAX_SEND - 1) do
                local ev = c.ev[seq]
                if ev then x.SendParts("LLINE", { author, seq }, esc(ev.line), x.MAX_GEAR_PARTS) end
            end
        end)
    end
    H.LLINE = function(sender, author, seq, i, n, part)
        local x = X()
        seq, i, n = tonumber(seq), tonumber(i), tonumber(n)
        if not (okAuthor(author) and seq and i and n and i >= 1 and i <= n and n <= x.MAX_GEAR_PARTS)
            or type(part) ~= "string" then return end
        if not x.IsOfficer(sender) then return end
        if i == 1 then LX.started[author] = Now() end
        local key = sender .. "|" .. author .. "|" .. seq
        local buf = LX.inbox[key]
        if not buf or buf.n ~= n then buf = { n = n, got = 0, parts = {} } LX.inbox[key] = buf end
        if not buf.parts[i] then buf.got = buf.got + 1 end
        buf.parts[i] = part
        if buf.got < n then return end
        LX.inbox[key] = nil
        local L = LT and LT.Ledger()
        if not L then return end
        local status = L:Accept(unesc(table.concat(buf.parts)), sender == author and "author" or "relay")
        if status ~= "new" then return end
        if not LX._saveArmed then
            LX._saveArmed = true
            After(3, function()
                LX._saveArmed = false
                LT.Save()
                if K.page == "loot" and K.frame and plain(K.frame:IsShown()) then K.Paint() end
            end)
        end
        -- the last of this answer: more to come from that author? ask for the next stretch
        if L:Head(author) == seq and (LX.want[author] or 0) > seq then
            LX.asked[author] = nil
            LX.Ask(author)
        end
    end
end

--------------------------------------------------------------------
-- wiring: RCLC's history read a little after login (the guild and RCLC both named by then)
--------------------------------------------------------------------

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:SetScript("OnEvent", function(_, _, isLogin, isReload)
    if isLogin or isReload then After(12, LX.ImportRC) end
end)
