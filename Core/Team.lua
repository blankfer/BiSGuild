--[[
  BiSGuild :: Core/Team.lua (ns.Team = TM) - the terminal's RAIDERS table and a raider's page, laid out like the guild
  bot's loot council web page (23 Dec 2026, Arn: "do all the other ones or see what we can consolidate ... make it like
  the lc webpage we made").

  THREE SOURCES, ONE TABLE (TM.Read):
    * "council"  the bot's Data/Council.lua, through ns.Raids.Council() - officers only, checked there every time
    * "bot"      everyone else in a guild with the bot: the same numbers counted here from the raid pages' nights
                 (no gear notes, no sims: those are the council's)
    * "own"      a guild with no bot: its own combat log nights (Core/Store.lua)
  Each source has its own columns (TM.MODES): a column a source can never fill is not drawn, so nobody reads a row of
  dashes. A panel per source is built the first time it is needed.

  A share is of the raider's own nights ("flask 100%" = a flask on every night they came), as on the web page.
  Attendance on the bot's numbers counts RAID SLOTS (raid_pages.py raid_slots): a 20-man night is a slot, and a raid week
  (Tuesday to Monday) with 10-man nights is one slot, whichever of them the raider went to.
]]
local ADDON, ns = ...

local K = ns.K
local TM = {}
ns.Team = TM

TM.by = "attend"                 -- the sort
TM.minN = 0                      -- only raiders with this many nights or more
TM.MIN_STEP, TM.MIN_MOST = 1, 9
TM.card = "raids"                -- which half of a raider's page: "raids" | "armory"

local function T() return ns.T end
local function rgb(name) return T().rgb(name) end
local function n0(v) return tonumber(v) or 0 end
local function lower(s) return tostring(s or ""):lower() end
local function list(t) return type(t) == "table" and t or {} end
local function plural(n, one, many) return n == 1 and one or (many or one .. "s") end

local MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }
--- "2026-12-22" (or a night's key starting so) -> "22 Dec".
function TM.Day(day)
    local m, d = tostring(day or ""):match("^%d+%-(%d+)%-(%d+)")
    if not m then return tostring(day or "?") end
    return tonumber(d) .. " " .. (MONTHS[tonumber(m)] or m)
end

--- The council's notes are written for a web page: bold and code marks off.
function TM.Clean(s) return (tostring(s or ""):gsub("%*%*", ""):gsub("`", "")) end

--------------------------------------------------------------------
-- the numbers
--------------------------------------------------------------------

--- Days since a fixed Monday, so a raid week (Tuesday first) is a whole division (no clock, no time zone).
local function dayNumber(day)
    local y, m, d = tostring(day or ""):match("^(%d+)%-(%d+)%-(%d+)")
    if not y then return 0 end
    y, m, d = tonumber(y), tonumber(m), tonumber(d)
    local a = math.floor((14 - m) / 12)
    local yy, mm = y + 4800 - a, m + 12 * a - 3
    return d + math.floor((153 * mm + 2) / 5) + 365 * yy + math.floor(yy / 4) - math.floor(yy / 100) + math.floor(yy / 400) - 32045
end

--- Every raid slot of these nights: how many, and { [day] = its slot }.
function TM.Slots(nights)
    local size, slot, every, n = {}, {}, {}, 0
    for _, e in ipairs(nights) do size[e.day] = math.max(size[e.day] or 0, #list(e.players)) end
    for day, k in pairs(size) do
        slot[day] = k > 15 and day or ("10|" .. math.floor((dayNumber(day) - 1) / 7))
        if not every[slot[day]] then every[slot[day]] = true n = n + 1 end
    end
    return n, slot
end

--- The bot's nights, raider by raider, in the council file's shape (Core/Raids.lua: newest night first).
function TM.FromNights(nights, from)
    local use = {}
    for _, e in ipairs(nights) do if not from or tostring(e.day) >= tostring(from) then use[#use + 1] = e end end
    local of, slot = TM.Slots(use)
    local by, out = {}, {}
    for _, e in ipairs(use) do
        for _, p in ipairs(list(e.players)) do
            local r = by[p.name]
            if not r then
                r = { name = p.name, cls = p.cls, n = 0, flask = 0, fe = 0, pot = 0, deaths = 0, ff = 0, of = of, nights = {},
                      went = {}, att = 0, roles = {}, sum = 0, parsed = 0 }
                by[p.name] = r
                out[#out + 1] = r
            end
            local f, x, po = n0(p.flask) > 0, n0(p.elixir) > 0, n0(p.pot) > 0
            r.n = r.n + 1
            r.flask = r.flask + (f and 1 or 0)
            r.fe = r.fe + ((f or x) and 1 or 0)
            r.pot = r.pot + (po and 1 or 0)
            r.deaths = r.deaths + n0(p.deaths)
            r.ff = r.ff + n0(p.ff)
            -- over every kill, as the web page counts it - not an average of the nights' averages
            for _, v in pairs(list(p.parses)) do r.sum = r.sum + n0(v) r.parsed = r.parsed + 1 end
            if p.role then r.roles[p.role] = (r.roles[p.role] or 0) + 1 end
            local s = slot[e.day]
            if not r.went[s] then r.went[s] = true r.att = r.att + 1 end
            r.nights[#r.nights + 1] = { day = e.day, raid = e.raid, f = f and 1 or 0, e = x and 1 or 0, p = po and 1 or 0,
                                        kills = p.kills, of = e.kills, parse = p.parse, deaths = n0(p.deaths), ff = n0(p.ff) }
        end
    end
    for _, r in ipairs(out) do
        if r.parsed > 0 then r.parse = math.floor(r.sum / r.parsed + 0.5) end
        local best = 0
        for _, role in ipairs({ "tank", "healer", "dps" }) do
            if (r.roles[role] or 0) > best then best, r.role = r.roles[role], role end
        end
    end
    return out
end

--- The guild's own log nights, raider by raider. Who is listed and in what group is K.Rows' rule.
function TM.FromRecord()
    local S = ns.S
    local dates, rec = S.Dates(), S.Record()
    local by = {}
    for i = #dates, 1, -1 do
        local night = rec.nights[dates[i]]
        for name, r in pairs(list(night.raiders)) do
            if type(r) == "table" and (n0(r.present) > 0 or n0(r.deaths) > 0) then
                local o = by[name]
                if not o then o = { n = 0, flask = 0, fe = 0, pot = 0 } by[name] = o end
                local f, x = n0(r.flask) > 0, n0(r.elixir) > 0
                o.n = o.n + 1
                o.flask = o.flask + (f and 1 or 0)
                o.fe = o.fe + ((f or x) and 1 or 0)
                o.pot = o.pot + (n0(r.pots) > 0 and 1 or 0)
            end
        end
    end
    local cards, out = S.Cards(), {}
    for _, k in ipairs(K.Rows(cards)) do
        local o = by[k.name] or {}
        out[#out + 1] = { name = k.name, cls = k.class, rank = k.rank, ri = k.ri, pug = k.pug, none = k.none, last = k.last,
                          n = n0(o.n), flask = n0(o.flask), fe = n0(o.fe), pot = n0(o.pot), deaths = k.deaths,
                          att = cards[k.name] and #cards[k.name].attended or 0, of = #dates,
                          geared = k.geared, issues = k.issues }
    end
    return out
end

--- What the table shows now: mode, rows. The bot's rows are counted once per copy of its numbers.
function TM.Read()
    local RD = ns.Raids
    local c = RD and RD.Council()
    if c and #list(c.roster) > 0 then
        if TM._cKey ~= c then
            local rows = {}
            for i, r in ipairs(c.roster) do
                -- the council's file has a raider's nights oldest first; every list here is newest first
                local nights = {}
                for k = #list(r.nights), 1, -1 do nights[#nights + 1] = r.nights[k] end
                rows[i] = setmetatable({ nights = nights }, { __index = r })
            end
            TM._cKey, TM._cRows = c, rows
        end
        return "council", TM._cRows, c
    end
    local d = RD and RD.Data()
    if d and #list(d.nights) > 0 then
        if TM._dKey ~= d then
            TM._dKey, TM._dRows = d, TM.FromNights(d.nights, type(d.mvp) == "table" and d.mvp.from or nil)
        end
        return "bot", TM._dRows, d
    end
    return "own", nil, nil
end

--- One raider of the bot's, by whole name (any case); nil without the bot.
function TM.Person(name)
    local mode, rows = TM.Read()
    if not rows or type(name) ~= "string" then return nil end
    local want = lower(name)
    for _, r in ipairs(rows) do if lower(r.name) == want then return r, mode end end
    return nil
end

--- Loot won by each raider: { [whole name, lower] = { n, bis, awards } }, and by first name for a log that keeps only that.
function TM.LootBy()
    local by, first = {}, {}
    for _, a in ipairs(ns.LootTab.Awards()) do
        local k = lower(a.who)
        local o = by[k]
        if not o then
            o = { n = 0, bis = 0, awards = {} }
            by[k] = o
            local f = K.NameKey(a.who)
            first[f] = first[f] == nil and o or false          -- two raiders share it: nobody's
        end
        o.n = o.n + 1
        if lower(a.resp) == "bis" then o.bis = o.bis + 1 end
        o.awards[#o.awards + 1] = a
    end
    return function(name)
        return by[lower(name)] or (not tostring(name):find(" ", 1, true) and first[K.NameKey(name)]) or nil
    end
end

--- Every row of the table: the source's raiders with their place in the guild, then the members with no raid yet.
function TM.Rows()
    local mode, rows = TM.Read()
    local loot = TM.LootBy()
    if mode == "own" then
        rows = TM.FromRecord()
        for _, r in ipairs(rows) do
            local l = loot(r.name)
            r.lootN, r.bisN = l and l.n or 0, l and l.bis or 0
        end
        return mode, rows
    end
    local guild = K.Guild()
    local out, matched = {}, {}
    for _, r in ipairs(rows) do
        local m = K.Member(r.name)
        if m then matched[m.key] = true end
        r.rank, r.ri = m and m.rank or (guild.complete and "pug" or "?"), m and m.ri or nil
        r.pug = m == nil and guild.complete or false
        if mode == "council" then
            r.lootN, r.bisN = #list(r.loot), n0(r.lootBis)
            local bad = #list(r.kitBad)
            r.issues, r.geared = bad, bad > 0 or #list(r.kitGood) > 0 or r.kitFrom ~= nil
        else
            local l = loot(r.name)
            r.lootN, r.bisN = l and l.n or 0, l and l.bis or 0
        end
        out[#out + 1] = r
    end
    -- every guild member (Arn, 18 Oct), below the raiders
    for key, m in pairs(guild.members) do
        if not matched[key] then
            out[#out + 1] = { name = m.name, cls = m.class, rank = m.rank or "?", ri = m.ri, none = true, n = 0, att = 0, of = 0 }
        end
    end
    return mode, out
end

--------------------------------------------------------------------
-- sorting and groups
--------------------------------------------------------------------

function TM.Stars()
    local b = ns.Books()
    if type(b.stars) ~= "table" then b.stars = {} end
    return b.stars
end
function TM.Star(name)
    local s = TM.Stars()
    if s[name] then s[name] = nil else s[name] = true end
    K.Paint()
end

local function share(v, r) return r.n > 0 and n0(v) / r.n or 0 end
--- What a sort looks at, biggest first.
TM.SORTS = {
    attend = function(r) return r.of > 0 and n0(r.att) / r.of or 0 end,
    parse = function(r) return tonumber(r.parse) or -1 end,
    cons = function(r) return share(r.flask, r) + share(r.fe, r) + share(r.pot, r) end,
    deaths = function(r) return share(r.deaths, r) end,
    ff = function(r) return share(r.ff, r) end,
    loot = function(r) return n0(r.lootN) end,
    gear = function(r) return n0(r.issues) end,
    sim = function(r) return type(r.sim) == "table" and not r.sim.heal and n0(r.sim.dps) or -1 end,
    rank = function(r) return -(r.ri or 99) end,                 -- the guild master is rank 0
    class = function(r) return -(K.CLASS_ORDER[tostring(r.cls or ""):upper():gsub(" ", "")] or 99) end,
    name = function() return 0 end,
}

TM.GROUPS = { { "tank", "TANKS" }, { "healer", "HEALERS" }, { "dps", "DPS" }, { "raider", "RAIDERS" },
              { "none", "IN THE GUILD, NO RAIDS YET" }, { "pug", "NOT IN THE GUILD" } }
function TM.GroupOf(r, mode)
    if r.pug then return "pug" elseif r.none then return "none" elseif mode == "own" then return "raider" end
    return (r.role == "tank" or r.role == "healer") and r.role or "dps"
end

--- The table's lines: a heading per group that has anybody, then its raiders - starred first, then by the sort.
function TM.Lines(mode, rows)
    local groups, stars = {}, TM.Stars()
    local by = TM.SORTS[TM.by] or TM.SORTS.attend
    for _, r in ipairs(rows) do
        local g = TM.GroupOf(r, mode)
        if TM.minN == 0 or (g ~= "none" and r.n >= TM.minN) then
            groups[g] = groups[g] or {}
            table.insert(groups[g], { r = r, star = stars[r.name] and 0 or 1,
                                      v = (r.none and TM.by ~= "rank" and TM.by ~= "name") and TM.SORTS.class(r) or by(r) })
        end
    end
    local out = {}
    for _, g in ipairs(TM.GROUPS) do
        local set = groups[g[1]]
        if set then
            table.sort(set, function(a, b)
                if a.star ~= b.star then return a.star < b.star end
                if a.v ~= b.v then return a.v > b.v end
                return a.r.name < b.r.name
            end)
            out[#out + 1] = { kind = "group", text = g[2], n = #set }
            for _, e in ipairs(set) do out[#out + 1] = { kind = "raider", r = e.r, star = e.star == 0, none = e.r.none } end
        end
    end
    return out
end

--------------------------------------------------------------------
-- the columns: what each says, its tone, what a click on its head sorts by, what hovering the head tells
--------------------------------------------------------------------

local function pct(v, r) return r.n > 0 and (math.floor(100 * n0(v) / r.n + 0.5) .. "%") or "-" end
local function tone(v, r, good, warn)
    if r.n == 0 then return "muted" end
    local p = 100 * n0(v) / r.n
    return p >= good and "good" or (p >= warn and "gold" or "warn")
end
local function perNight(v, r) return r.n > 0 and tostring(math.floor(n0(v) / r.n + 0.5)) or "-" end

TM.COLS = {
    star = { "", 14, "LEFT", say = function() return "" end },
    name = { "RAIDER", 150, "LEFT", sort = "name", tip = "Click to sort by name. Click a raider for their nights, gear and loot.",
             say = function(r) return r.name end },
    parse = { "PARSE", 42, "CENTER", sort = "parse", tip = "Average parse over the phase's kills.",
              say = function(r) return r.parse and tostring(math.floor(n0(r.parse) + 0.5)) or "-" end },
    rank = { "RANK", 84, "LEFT", sort = "rank", tip = "Guild rank, guild master first.",
             say = function(r) return r.rank or "?" end, tone = function() return "ink2" end },
    raids = { "RAIDS", 46, "RIGHT", sort = "attend",
              tip = "Raids they came to, of the raids they could. Two ten-man teams in one week count as one raid.",
              say = function(r) return ("%d/%d"):format(n0(r.att), n0(r.of)) end,
              tone = function(r)
                  local p = r.of > 0 and 100 * n0(r.att) / r.of or 0
                  return p >= 75 and "good" or (p >= 50 and "gold" or "warn")
              end },
    flask = { "FLASK", 44, "RIGHT", sort = "cons", tip = "Share of their nights with a flask up.",
              say = function(r) return pct(r.flask, r) end, tone = function(r) return tone(r.flask, r, 75, 40) end },
    fe = { "FLASK/ELIX", 64, "RIGHT", sort = "cons", tip = "Share of their nights with a flask or an elixir up.",
           say = function(r) return pct(r.fe, r) end, tone = function(r) return tone(r.fe, r, 90, 60) end },
    pot = { "POTION", 48, "RIGHT", sort = "cons", tip = "Share of their nights they drank a potion.",
            say = function(r) return pct(r.pot, r) end, tone = function(r) return tone(r.pot, r, 75, 40) end },
    deaths = { "DEATHS", 48, "RIGHT", sort = "deaths", tip = "Deaths per night.",
               say = function(r) return perNight(r.deaths, r) end,
               tone = function(r) return r.n > 0 and n0(r.deaths) / r.n > 8 and "warn" or "ink2" end },
    ff = { "HITS", 38, "RIGHT", sort = "ff", tip = "Hits on other raiders per night (boss mechanics passed on).",
           say = function(r) return perNight(r.ff, r) end,
           tone = function(r) return r.n > 0 and n0(r.ff) / r.n >= 15 and "warn" or "ink2" end },
    gear = { "GEAR", 76, "RIGHT", sort = "gear", tip = "Missing enchants and other gear notes. Click a raider to read them.",
             say = function(r)
                 if not r.geared then return "-" end
                 return n0(r.issues) > 0 and ("%d %s"):format(r.issues, plural(r.issues, "issue")) or "ok"
             end,
             tone = function(r) return not r.geared and "muted" or (n0(r.issues) > 0 and "warn" or "good") end },
    sim = { "SIM", 44, "RIGHT", sort = "sim", tip = "Simulated damage per second in the gear they wear. Healers have none.",
            say = function(r)
                if type(r.sim) ~= "table" then return "-" end
                return r.sim.heal and "heal" or tostring(math.floor(n0(r.sim.dps) + 0.5))
            end,
            tone = function(r) return type(r.sim) == "table" and not r.sim.heal and "ink" or "muted" end },
    loot = { "LOOT", 70, "RIGHT", sort = "loot", tip = "Items won, and how many of them were best in slot.",
             say = function(r)
                 return n0(r.lootN) == 0 and "-" or (r.lootN .. (n0(r.bisN) > 0 and ("  (" .. r.bisN .. " BiS)") or ""))
             end,
             tone = function(r) return n0(r.lootN) > 0 and "ink" or "muted" end },
    last = { "LAST RAID", 74, "RIGHT", say = function(r) return r.last or "-" end, tone = function() return "ink2" end },
}

TM.MODES = {
    council = { "star", "name", "parse", "rank", "raids", "flask", "fe", "pot", "deaths", "ff", "gear", "sim", "loot" },
    bot = { "star", "name", "parse", "rank", "raids", "flask", "fe", "pot", "deaths", "ff", "loot" },
    own = { "star", "name", "rank", "raids", "last", "flask", "fe", "pot", "deaths", "gear", "loot" },
}
local PILLS = { { "ATTENDANCE", "attend", 82 }, { "PARSE", "parse", 50 }, { "CONSUMES", "cons", 72 }, { "DEATHS", "deaths", 56 },
                { "LOOT", "loot", 46 }, { "RANK", "rank", 46 }, { "CLASS", "class", 50 }, { "NAME", "name", 48 } }

--------------------------------------------------------------------
-- shared pieces: pills, the parse boxes, a cell with a hover of its own
--------------------------------------------------------------------

local function Tip(owner, tip) ns.RaidsTab.Tip(owner, tip) end
local function Untip() if _G.GameTooltip then _G.GameTooltip:Hide() end end

--- A word pill. b:Lit(on) lights it.
function TM.Pill(parent, word, x, y, w, fn)
    local ui = K.ui
    local b = CreateFrame("Button", nil, parent)
    b:SetPoint("TOPLEFT", x, -y)
    b:SetSize(w, 16)
    b.bg = ui.Round(b, "BACKGROUND", 8)
    ui.Fill(b.bg, "sunken")
    K.Pop(b, 8)
    b.fs = ui.Text(b, 10, "ink", "CENTER")
    b.fs:SetPoint("CENTER", 0, 0)
    b.fs:SetText(word)
    b:SetScript("OnClick", fn)
    function b:Lit(on)
        ui.Fill(self.bg, on and "accentSoft" or "sunken")
        self.fs:SetTextColor(rgb(on and "gold" or "ink"))
    end
    return b
end

--- A box of one size behind a grid's parse column, centred on it, so the boxes line up whatever the number (Arn asked twice).
function TM.ParseBoxes(grid, col)
    for _, row in ipairs(grid.rows) do
        row.box = row:CreateTexture(nil, "ARTWORK")
        row.box:SetPoint("CENTER", row.cells[col], "CENTER", 0, 0)
        row.box:SetSize(30, 14)
        row.box:Hide()
    end
end
function TM.ParseBox(row, col, parse)
    local c = ns.RaidsTab.ParseRGB(parse)
    if c then
        row.box:SetColorTexture(c[1], c[2], c[3], 1)
        row.box:Show()
        row.cells[col]:SetTextColor(0.06, 0.05, 0.09)
    else
        row.box:Hide()
    end
end

--- A cell that answers the mouse by itself: tip(line) gives its tooltip, or shows one and answers nothing. The row
--- under it keeps its glow, and a click still goes to the row.
function TM.Zone(row, col, tip)
    local z = CreateFrame("Button", nil, row)
    z:SetPoint("TOPLEFT", row.cells[col], "TOPLEFT", 0, 2)
    z:SetPoint("BOTTOMRIGHT", row.cells[col], "TOPRIGHT", 0, 2 - K.ROW)
    if z.RegisterForClicks then z:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
    z:SetScript("OnEnter", function(self)
        if row.LockHighlight then row:LockHighlight() end
        if row.line then
            local t = tip(row.line, self)
            if t then Tip(self, t) end
        end
    end)
    z:SetScript("OnLeave", function()
        if row.UnlockHighlight then row:UnlockHighlight() end
        Untip()
    end)
    z:SetScript("OnClick", function(_, button) row:GetScript("OnClick")(row, button) end)
    return z
end

--- The game's own tooltip for an item id or link, with a line of ours under it.
function TM.ItemTip(owner, item, more)
    local G = _G.GameTooltip
    if not (G and item) then return end
    local link = tonumber(item) and ("item:" .. item) or tostring(item):match("|H(.-)|h") or tostring(item)
    G:SetOwner(owner, "ANCHOR_RIGHT")
    pcall(G.SetHyperlink, G, link)
    if more then G:AddLine(more, rgb("gold")) end
    G:Show()
end

--- An item's quality colour, or nil for the plain one.
function TM.QualityRGB(q)
    local c = tonumber(q) and _G.ITEM_QUALITY_COLORS and _G.ITEM_QUALITY_COLORS[tonumber(q)]
    return c and c.r and { c.r, c.g, c.b } or nil
end

--------------------------------------------------------------------
-- RAIDERS
--------------------------------------------------------------------

--- A raider's tooltip: the row in words, with the bands behind the colours.
function TM.RowTip(r, mode)
    if r.none then return { r.name, { { "In the guild, no raids with us yet.", "muted" }, { "click: their page", "muted" } } } end
    local l = {}
    local function add(col, word)
        local c = TM.COLS[col]
        local v = c.say(r)
        if v ~= "-" then l[#l + 1] = { word .. ": " .. v, c.tone and c.tone(r) or "ink" } end
    end
    if r.parse then l[1] = { "Parse: " .. r.parse, ns.RaidsTab.ParseRGB(r.parse) or "ink" } end
    add("raids", "Raids")
    add("flask", "Nights with a flask")
    add("fe", "Nights with a flask or elixir")
    add("pot", "Nights with a potion")
    add("deaths", "Deaths a night")
    if mode ~= "own" then add("ff", "Hits on others a night") end
    if mode == "council" then
        for i, s in ipairs(list(r.kitBad)) do if i <= 3 then l[#l + 1] = { TM.Clean(s), "warn" } end end
    end
    add("loot", "Loot")
    l[#l + 1] = { "click: their page   right-click: the player menu", "muted" }
    return { r.name, l }
end

local EMPTY = "No raid nights on record yet.\n\nAfter a raid, press IMPORT LOG above: its notebook reads your "
    .. "combat log, and you paste what it prints - the night is kept here and shared with the guild.\n\nOr wait: when "
    .. "an officer who has the nights is online, they arrive by themselves."

function K.BuildRaiders(page, bodyH, width)
    local ui = K.ui
    width = width or K.W
    local panel = ui.Panel(page, "RAIDERS", 8, 0, width - 16, bodyH - 4)
    page.panel = panel
    -- raid night's one button, the team by class, the paste window
    page.invite = K.BarButton(panel, "INVITE ONLINE", 110, "TOPLEFT", 74, function() if ns.Inv then ns.Inv.InviteOnline() end end)
    page.report = K.BarButton(panel, "RUN REPORT", 92, "TOPLEFT", 190, function() K.Go("report") end)
    page.importLog = K.BarButton(panel, "IMPORT LOG", 92, "TOPLEFT", 288, function() K.Go("log") end)
    panel.right:SetPoint("TOPLEFT", panel, "TOPLEFT", 390, -5)        -- the note starts after the buttons
    page.sorts = {}
    local x = 6
    for _, s in ipairs(PILLS) do
        local b = TM.Pill(panel, s[1], x, 23, s[3], function()
            TM.by = s[2]
            if page.grid then page.grid.offset = 0 end
            K.Paint()
        end)
        b.by = s[2]
        page.sorts[#page.sorts + 1] = b
        x = x + s[3] + 4
    end
    -- "2+ raids": the web page's slider, as two buttons
    local function step(by)
        return function()
            TM.minN = math.max(0, math.min(TM.MIN_MOST, TM.minN + by))
            if page.grid then page.grid.offset = 0 end
            K.Paint()
        end
    end
    x = width - 16 - 6 - 20
    page.more = TM.Pill(panel, "+", x, 23, 20, step(TM.MIN_STEP))
    page.minText = ui.Text(panel, 11, "ink2", "CENTER")
    page.minText:SetPoint("TOPLEFT", x - 78, -25)
    page.minText:SetWidth(76)
    page.less = TM.Pill(panel, "-", x - 100, 23, 20, step(-TM.MIN_STEP))

    panel.hint = ui.Text(panel, 13, "ink2")
    panel.hint:SetPoint("TOPLEFT", 16, -62)
    panel.hint:SetWidth(width - 64)
    if panel.hint.SetWordWrap then panel.hint:SetWordWrap(true) end
    panel.hint:SetText(EMPTY)

    page.tables = {}
    --- The table of one source, built the first time it shows.
    function page:Table(mode)
        local t = self.tables[mode]
        if t then return t end
        local keys = TM.MODES[mode]
        t = CreateFrame("Frame", nil, panel)
        t:SetPoint("TOPLEFT", 0, -41)
        t:SetSize(width - 16, bodyH - 45)
        t.w, t.h, t.keys = width - 16, bodyH - 45, keys
        local heads, cols, sorts, sum = {}, {}, {}, 6
        for i, key in ipairs(keys) do
            local c = TM.COLS[key]
            heads[i], cols[i], sum = c[1], { c[2], c[3] }, sum + c[2] + 6
            if key == "parse" then t.parse = i end
            if c.sort then
                sorts[i] = function() TM.by = c.sort K.Paint() end
            end
        end
        -- the room left over goes to the name and the rank, so the numbers stay together on the right
        local spare = t.w - 4 - sum
        if spare > 0 then
            for i, key in ipairs(keys) do
                if key == "name" then cols[i][1] = cols[i][1] + math.floor(spare * 0.6)
                elseif key == "rank" then cols[i][1] = cols[i][1] + math.floor(spare * 0.4) end
            end
        end
        t.grid = ui.Grid(t, heads, cols, K.LIST_ROWS, 0, function(name) K.Go(name .. " <raider>") end, sorts)
        for i, key in ipairs(keys) do
            local hb, c = t.grid.headButtons[i], TM.COLS[key]
            if hb and c.tip then
                hb:SetScript("OnEnter", function(self) Tip(self, { c[1], { { c.tip, "ink" } } }) end)
                hb:SetScript("OnLeave", Untip)
            end
        end
        if t.parse then TM.ParseBoxes(t.grid, t.parse) end
        for _, row in ipairs(t.grid.rows) do
            row:HookScript("OnEnter", function(self) Tip(self, self.tip) end)
            row:HookScript("OnLeave", Untip)
            -- THE STAR: the ones a council keeps an eye on, first in their group (kept in this guild's book, on this PC)
            local s = CreateFrame("Button", nil, row)
            s:SetPoint("TOPLEFT", 3, -1)
            s:SetSize(14, 14)
            s.tex = s:CreateTexture(nil, "ARTWORK")
            s.tex:SetPoint("CENTER", 0, 0)
            s.tex:SetSize(12, 12)
            s.tex:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")
            s:SetScript("OnClick", function() if row.key then TM.Star(row.key) end end)
            s:SetScript("OnEnter", function(self)
                self.tex:SetAlpha(1)
                Tip(self, { row.starred and "Starred" or "Star this raider", { { "Starred raiders come first in their group.", "ink" } } })
            end)
            s:SetScript("OnLeave", function(self) self.tex:SetAlpha(row.starred and 1 or 0.18) Untip() end)
            row.star = s
        end
        self.tables[mode] = t
        return t
    end
    return page
end

function K.PaintRaiders(p)
    local ui = K.ui
    local mode, rows = TM.Rows()
    local lines = TM.Lines(mode, rows)
    local t = p:Table(mode)
    for m, o in pairs(p.tables) do if m == mode then o:Show() else o:Hide() end end
    local g = t.grid
    p.grid, p.mode = g, mode
    local off = ui.Scroll(g, #lines)
    local raiders, pugs, none = 0, 0, 0
    for _, r in ipairs(rows) do
        if r.pug then pugs = pugs + 1 elseif r.none then none = none + 1 else raiders = raiders + 1 end
    end
    local d = mode ~= "own" and ns.Raids.Data()
    local nights = d and #list(d.nights) or #ns.S.Dates()
    p.panel.right:SetText(("%d raiders, %s%d pugs, %d nights"):format(raiders,
        none > 0 and (none .. " no raids, ") or "", pugs, nights) .. ui.Showing(g))
    -- the hint fills the panel only while the list is EMPTY: over listed rows it printed through the names (Arn, 5 Nov)
    if #rows == 0 then p.panel.hint:Show() else p.panel.hint:Hide() end
    for _, s in ipairs(p.sorts) do
        s:Lit(s.by == TM.by)
        if s.by == "parse" then if mode == "own" then s:Hide() else s:Show() end end      -- a log has no parses
    end
    p.minText:SetText(TM.minN == 0 and "all raiders" or (TM.minN .. "+ " .. plural(TM.minN, "raid")))
    p.minText:SetTextColor(rgb(TM.minN == 0 and "ink2" or "gold"))
    for i, key in ipairs(t.keys) do
        g.heads[i]:SetTextColor(rgb(TM.COLS[key].sort == TM.by and "gold" or "muted"))
    end
    for i, row in ipairs(g.rows) do
        local l = lines[i + off]
        row.tip, row.starred = nil, false
        if l and l.kind == "raider" then
            local r = l.r
            local say, tones = {}, {}
            local cc = ns.RaidsTab.ClassRGB(r.cls)
            for j, key in ipairs(t.keys) do
                local c = TM.COLS[key]
                if key == "name" then
                    say[j] = r.name
                    tones[j] = r.pug and "muted" or (cc and (r.none and { cc[1] * 0.6, cc[2] * 0.6, cc[3] * 0.6 } or cc)) or (r.none and "muted" or "ink")
                elseif key == "rank" then
                    say[j], tones[j] = c.say(r), (r.pug or r.none) and "muted" or "ink2"
                elseif r.none then
                    say[j], tones[j] = key == "star" and "" or "-", "muted"
                else
                    say[j], tones[j] = c.say(r), c.tone and c.tone(r) or "muted"
                end
            end
            ui.SetRow(row, r.name, say, tones)
            row.who = r.name
            row.tip = TM.RowTip(r, mode)
            row.starred = l.star
            row.star.tex:SetAlpha(l.star and 1 or 0.18)
            row.star:Show()
            if row.box then TM.ParseBox(row, t.parse, not r.none and r.parse or nil) end
        else
            ui.SetRow(row, nil, l and { [2] = l.text .. "   " .. l.n } or {}, { [2] = "gold" })
            row.star:Hide()
            if row.box then row.box:Hide() end
            if l then row:Show() end
        end
    end
end

--------------------------------------------------------------------
-- A RAIDER'S PAGE, on the bot's numbers: six boxes, night by night, and everything about their gear and loot
--------------------------------------------------------------------

--- The right-hand list: headings, then lines { text, colour, right, rightColour, item = id|link, tip = whole text }.
function TM.PersonLines(r, mode, awards)
    local out = {}
    local function head(s) out[#out + 1] = { head = true, text = s } end
    if mode == "council" then
        local bad, good = list(r.kitBad), list(r.kitGood)
        if #bad + #good > 0 then
            head("GEAR AND KIT")
            for _, s in ipairs(bad) do out[#out + 1] = { text = TM.Clean(s), colour = "warn", tip = TM.Clean(s) } end
            for _, s in ipairs(good) do out[#out + 1] = { text = TM.Clean(s), colour = "good", tip = TM.Clean(s) } end
        end
        local sim = type(r.sim) == "table" and r.sim or nil
        if sim and #list(sim.ups) > 0 then
            head("SIM UPGRADES   " .. tostring(sim.spec or "") .. (sim.heal and "" or ("  " .. math.floor(n0(sim.dps) + 0.5) .. " DPS now")))
            for _, u in ipairs(sim.ups) do
                out[#out + 1] = { text = u.item, colour = "ink", id = u.id, item = u.id,
                                  right = "+" .. math.floor(n0(u.gain) + 0.5) .. (sim.heal and " healing" or " DPS"), rightColour = "good" }
            end
        end
        local new, any = {}, false
        for _, g in ipairs(list(r.gearNew)) do
            for _, i in ipairs(list(g.items)) do
                if n0(i[3]) >= 3 then
                    new[#new + 1] = { text = i[2], q = i[3], item = i[1], colour = "ink", right = TM.Day(g.night), rightColour = "muted" }
                    any = true
                end
            end
        end
        if any then head("NEW GEAR THIS PHASE") for _, e in ipairs(new) do out[#out + 1] = e end end
    end
    head(("LOOT WON   %d"):format(#awards))
    for _, a in ipairs(awards) do
        out[#out + 1] = { text = a.item, id = a.id, item = a.id or a.item, colour = "ink", right = a.resp,
                          rightColour = ns.LootTab.RespColour(a.resp),
                          tip = a.note ~= "" and a.note or nil }
    end
    if #awards == 0 then out[#out + 1] = { text = "nothing yet", colour = "muted" } end
    return out
end

function K.BuildPerson(page, bodyH, width)
    local ui = K.ui
    width = width or K.W
    page.tiles = {}
    local tw = math.floor((width - 16 - 5 * 6) / 6)
    for i = 1, 6 do
        local t = CreateFrame("Frame", nil, page)
        t:SetPoint("TOPLEFT", 8 + (i - 1) * (tw + 6), 0)
        t:SetSize(tw, 40)
        ui.Fill(ui.Round(t, "BACKGROUND", 6), "sunken")
        t.label = ui.Text(t, 10, "muted")
        t.label:SetPoint("TOPLEFT", 8, -4)
        t.label:SetWidth(tw - 14)
        t.value = ui.Text(t, 16, "ink")
        t.value:SetPoint("TOPLEFT", 8, -18)
        t.value:SetWidth(tw - 14)
        page.tiles[i] = t
    end
    local h = bodyH - 4 - 46
    local leftW = math.floor((width - 24) * 0.55)
    page.left = ui.Panel(page, "NIGHT BY NIGHT", 8, 46, leftW, h)
    page.invite = K.BarButton(page.left, "INVITE", 60, "TOPRIGHT", -6, function() if ns.Inv and K.key then ns.Inv.One(K.key) end end)
    page.left.right:SetPoint("TOPRIGHT", -74, -5)
    page.grid = ui.Grid(page.left, { "NIGHT", "RAID", "PARSE", "FLASK", "ELIXIR", "POTION", "KILLS", "DIED", "HITS" },
        { { 46, "LEFT" }, { 124, "LEFT" }, { 42, "CENTER" }, { 40, "CENTER" }, { 42, "CENTER" }, { 46, "CENTER" }, { 40, "RIGHT" },
          { 34, "RIGHT" }, { 34, "RIGHT" } }, K.LIST_ROWS, 22, function(day) K.Go("night " .. day) end)
    TM.ParseBoxes(page.grid, 3)
    for _, row in ipairs(page.grid.rows) do
        row:HookScript("OnEnter", function(self) Tip(self, self.tip) end)
        row:HookScript("OnLeave", Untip)
    end
    local rw = width - leftW - 24
    page.side = ui.Panel(page, "GEAR AND LOOT", leftW + 16, 46, rw, h)
    page.list = ui.Grid(page.side, { "", "" }, { { rw - 120, "LEFT" }, { 96, "RIGHT" } }, K.LIST_ROWS, 6, nil)
    for _, row in ipairs(page.list.rows) do
        row:HookScript("OnEnter", function(self)
            local l = self.line
            if not l then return end
            if l.item then TM.ItemTip(self, l.item)
            elseif l.tip then Tip(self, { l.tip }) end
        end)
        row:HookScript("OnLeave", Untip)
    end
    return page
end

local function mark(v) return n0(v) > 0 and "yes" or "-" end
local function markC(v) return n0(v) > 0 and "good" or "muted" end

function K.PaintPerson(p, name)
    local ui = K.ui
    local r, mode = TM.Person(name)
    if not r then return false end
    local mine = TM.LootBy()(r.name)
    local awards = mine and mine.awards or {}
    local cc = ns.RaidsTab.ClassRGB(r.cls)
    local C = TM.COLS
    local boxes = {
        { "Raids", C.raids.say(r), C.raids.tone(r) },
        { "Parse", r.parse and tostring(r.parse) or "-", ns.RaidsTab.ParseRGB(r.parse) or "muted" },
        { "Nights with a flask", C.flask.say(r), C.flask.tone(r) },
        { "Deaths a night", C.deaths.say(r), C.deaths.tone(r) },
        { "Hits on others a night", C.ff.say(r), C.ff.tone(r) },
        { "Loot won", #awards == 0 and "0" or (#awards .. ((mine.bis > 0) and ("  (" .. mine.bis .. " BiS)") or "")), "ink" },
    }
    for i, b in ipairs(boxes) do
        local t = p.tiles[i]
        t.label:SetText(b[1])
        t.value:SetText(b[2])
        if type(b[3]) == "table" then t.value:SetTextColor(b[3][1], b[3][2], b[3][3]) else t.value:SetTextColor(rgb(b[3])) end
    end
    p.left.title:SetText(r.name:upper())
    if cc then p.left.title:SetTextColor(cc[1], cc[2], cc[3]) else p.left.title:SetTextColor(rgb("gold")) end
    local nights = list(r.nights)
    local off = ui.Scroll(p.grid, #nights)
    p.left.right:SetText((r.role == "dps" and "DPS" or r.role or tostring(r.cls or "")) .. ui.Showing(p.grid))
    for i, row in ipairs(p.grid.rows) do
        local e = nights[i + off]
        row.tip = nil
        if e then
            ui.SetRow(row, e.day, { TM.Day(e.day), e.raid, e.parse and tostring(math.floor(n0(e.parse) + 0.5)) or "-", mark(e.f), mark(e.e),
                mark(e.p), ("%s/%s"):format(tostring(e.kills or "?"), tostring(e.of or "?")), n0(e.deaths), n0(e.ff) },
                { "gold", "ink", "muted", markC(e.f), markC(e.e), markC(e.p), "ink", n0(e.deaths) > 0 and "warn" or "muted", "ink2" })
            TM.ParseBox(row, 3, e.parse)
            row.tip = { TM.Day(e.day) .. "  " .. tostring(e.raid or ""), { { "click: that night on RAIDS", "muted" } } }
        else
            ui.SetRow(row, nil, {})
            row.box:Hide()
        end
    end
    local lines = TM.PersonLines(r, mode, awards)
    local g = p.list
    off = ui.Scroll(g, #lines)
    p.side.right:SetText(ui.Showing(g))
    for i, row in ipairs(g.rows) do
        local l = lines[i + off]
        row.line = l
        if not l then
            ui.SetRow(row, nil, {})
        elseif l.head then
            ui.SetRow(row, nil, { l.text }, { "gold" })
            row:Show()
        else
            local text, q = l.text, l.q
            if l.id then
                local known, kq = K.Item(l.id)
                if kq then text, q = known, kq end
            end
            ui.SetRow(row, nil, { text, l.right or "" }, { TM.QualityRGB(q) or l.colour, l.rightColour or "ink2" })
            row:Show()
        end
    end
    return true
end

--------------------------------------------------------------------
-- the armory card (Core/Terminal.lua) for a raider only the bot has seen
--------------------------------------------------------------------

local SLOT_OF = { head = "HEAD", neck = "NECK", shoulder = "SHOULDER", shirt = "SHIRT", chest = "CHEST", waist = "WAIST", legs = "LEGS",
                  feet = "FEET", wrist = "WRIST", hands = "HANDS", finger1 = "FINGER_1", finger2 = "FINGER_2", trinket1 = "TRINKET_1",
                  trinket2 = "TRINKET_2", back = "BACK", mainhand = "MAIN_HAND", offhand = "OFF_HAND", ranged = "RANGED", tabard = "TABARD" }

--- The Armory's gear as a combat log would have it ({ id, item level, enchant } a slot), and the day it was read.
function TM.BotGear(name)
    local d = ns.Raids and ns.Raids.Data()
    local a = d and type(d.armory) == "table" and d.armory[name]
    if type(a) ~= "table" or type(a.slots) ~= "table" then return nil end
    local gear = {}
    for i, slot in ipairs(ns.S.SLOTS) do
        local g = a.slots[SLOT_OF[slot]]
        gear[i] = type(g) == "table" and { n0(g.id), n0(g.il), n0(g.e) } or { 0, 0, 0 }
    end
    return gear, tonumber(a.at) and date and date("%Y-%m-%d", tonumber(a.at)) or nil
end

--- A card for PaintRaider from the bot's numbers alone: { card, nights, strip }.
function TM.BotCard(name)
    local r = TM.Person(name)
    if not r then return nil end
    local gear, day = TM.BotGear(r.name)
    local strip = {}
    for i = math.min(K.STRIP, #list(r.nights)), 1, -1 do strip[#strip + 1] = { date = r.nights[i].day, earned = true } end
    return { deaths = n0(r.deaths), pots = 0, attended = {}, gear = gear, gearDate = day, issues = ns.S.Issues(gear),
             bot = r, strip = strip,
             lines = { { "flask      " .. pct(r.flask, r) .. " of nights", tone(r.flask, r, 75, 40) },
                       { "or elixir  " .. pct(r.fe, r) .. " of nights", tone(r.fe, r, 90, 60) },
                       { "potion     " .. pct(r.pot, r) .. " of nights", tone(r.pot, r, 75, 40) },
                       { ("deaths     %d on record"):format(n0(r.deaths)), n0(r.deaths) > 0 and "warn" or "good" } } }
end
