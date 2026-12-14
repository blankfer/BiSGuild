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
    * THE PAGE (K.BuildLoot / K.PaintLoot): LT.Nights() - awards grouped by night (date + raid) and boss,
      newest night first; one grid, four kinds of line: night, boss, award, note.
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

--- The page as lines: { kind = "night"|"boss"|"award"|"note", ... }.
function LX.Lines(nights)
    local out = {}
    for _, n in ipairs(nights) do
        out[#out + 1] = { kind = "night", text = ("%s  -  %s  -  %d award%s"):format(n.day,
            n.raid ~= "" and n.raid or "raid", n.count, n.count == 1 and "" or "s") }
        for _, b in ipairs(n.bosses) do
            out[#out + 1] = { kind = "boss", text = b.name }
            for _, a in ipairs(b.awards) do
                out[#out + 1] = { kind = "award", item = a.item, who = a.who, resp = a.resp }
                if a.note ~= "" then out[#out + 1] = { kind = "note", text = a.note, who = a.who } end
            end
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

local function Tip(row)
    local l = row.line
    if not (l and GameTooltip) then return end
    if l.kind == "award" and type(l.item) == "string" and l.item:find("|H", 1, true) then
        GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
        pcall(GameTooltip.SetHyperlink, GameTooltip, l.item:match("|H(.-)|h") or l.item)
        GameTooltip:Show()
    elseif l.kind == "note" then
        GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
        GameTooltip:SetText(l.text, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end
end

function K.BuildLoot(page, bodyH, width)
    local ui = K.ui
    width = width or K.W
    local panel = ui.Panel(page, "LOOT", 8, 0, width - 16, bodyH - 4)
    panel.hint = ui.Text(panel, 13, "ink2")
    panel.hint:SetPoint("TOPLEFT", 16, -44)
    panel.hint:SetWidth(width - 64)
    if panel.hint.SetWordWrap then panel.hint:SetWordWrap(true) end
    panel.hint:SetText(LX.EMPTY)
    page.grid = ui.Grid(panel, { "NIGHT / BOSS / ITEM", "WINNER", "RESPONSE" },
        { { 360, "LEFT" }, { 200, "LEFT" }, { 180, "LEFT" } },
        K.LIST_ROWS, 22, function(name) K.Go(name .. " <raider>") end)
    for _, row in ipairs(page.grid.rows) do
        row:HookScript("OnEnter", Tip)
        row:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    end
    page.panel = panel
    return page
end

function K.PaintLoot(p)
    local ui = K.ui
    if not LX._readThisOpen then
        LX._readThisOpen = true                       -- once per opening of the tab, not on every repaint
        LX.ImportRC()
    end
    local nights = LX.Nights()
    local lines = LX.Lines(nights)
    local total = 0
    for _, n in ipairs(nights) do total = total + n.count end
    local g = p.grid
    local off = ui.Scroll(g, #lines)
    local colours = _G.RAID_CLASS_COLORS
    for i, row in ipairs(g.rows) do
        local l = lines[i + off]
        row.line = l
        if not l then
            ui.SetRow(row, nil, {})
        elseif l.kind == "night" then
            ui.SetRow(row, "", { l.text }, { "gold" })
            row.key = nil
        elseif l.kind == "boss" then
            ui.SetRow(row, "", { "   " .. l.text }, { "ink" })
            row.key = nil
        elseif l.kind == "award" then
            local m = K.Member(l.who)
            local cc = m and m.class and colours and colours[m.class]
            ui.SetRow(row, K.NameKey(l.who) ~= "" and l.who:match("^(%S+)") or nil,
                { "      " .. tostring(l.item or ""), l.who, l.resp },
                { "ink", cc and { cc.r, cc.g, cc.b } or "ink", LX.RespColour(l.resp) })
            row.who = l.who
        else
            ui.SetRow(row, "", { "         \"" .. l.text .. "\"" }, { "muted" })
            row.key = nil
        end
        if l and not row:IsShown() then row:Show() end
    end
    p.panel.right:SetText(("%d award%s, %d night%s"):format(total, total == 1 and "" or "s", #nights,
        #nights == 1 and "" or "s") .. ui.Showing(g))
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
