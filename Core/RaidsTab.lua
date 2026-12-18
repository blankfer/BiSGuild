--[[
  BiSGuild :: Core/RaidsTab.lua - the terminal's RAIDS tab: the guild bot's raider page, in the game (17 Dec 2026).

  Step 3 of ../handoff-raidpages-to-bisguild.md. Arn: "How it works here is how I want it to work in bis guild ...
  ui as close as possible" (here = the bot's raider page). From three sketches he picked B, 17 Dec: "Nights and MVP in
  a left column like loot".

  THE PAGE (look B):
    left column   PHASE MVP (the board's top three, the week of the phase) and NIGHTS (a card a night, newest first;
                  a click picks it, the wheel scrolls them)
    right side    six tiles (kills, wipes, flask, deaths, hits on others, raiders - each with the page's tooltip),
                  the night's awards on one line, a pill a pull, then RAIDERS: the grid with the PARSE BOXES LINED UP
                  IN ONE COLUMN (Arn asked twice), sort buttons, and a click on a raider opens their night under the row
                  (deaths by what, hits on others "With: <mechanic>", parses by boss)

  TWO SOURCES, ONE LOOK. The bot's numbers (ns.Raids.Data(): the book's copy of Data/Raids.lua, or what officers
  shared) when this guild has them. Every other guild - BiS Guild is public - gets its own nights from the combat log
  (Core/Store.lua's record), drawn the same way: what only the bot knows (parses, hits on others, awards, the MVP
  board) reads "-", and the status line says once that it comes with a guild bot. Never a banner.

  CHEAP: built once with the terminal; painted on open, on a click, on the wheel and when a new copy arrives
  (RD.OnChange) - nothing runs per frame. Own nights are converted only for the night on show.
]]
local ADDON, ns = ...

local K = ns.K
local RT = {}
ns.RaidsTab = RT

RT.RAIL_W = 200          -- the left column at the full size (a smaller terminal narrows it)
RT.CARD_H = 34           -- one night card
RT.PILL_W, RT.PILLS = 72, 16
RT.OWN_MAX = 20          -- own log nights listed (newest first)
RT.DETAIL_DEATHS = 8     -- deaths named in a tooltip
RT.view = { id = nil, by = "parse", open = nil, railOff = 0 }

local function T() return ns.T end
local function rgb(name) return T().rgb(name) end
local function Fill(region, name, a)
    local r, g, b = rgb(name)
    region:SetColorTexture(r, g, b, a or 1)
end
local function n0(v) return tonumber(v) or 0 end
local function plural(n, one, many) return n == 1 and one or (many or one .. "s") end

--------------------------------------------------------------------
-- colours: the class's own, and a parse in the game's item-quality colours (the page's grey .. gold)
--------------------------------------------------------------------

--- The class colour for "Warrior" (the bot's word) or "WARRIOR" (the roster's token), else nil.
function RT.ClassRGB(cls)
    local all = _G.RAID_CLASS_COLORS
    if type(cls) ~= "string" or not all then return nil end
    local c = all[cls:upper():gsub(" ", "")]
    if c then return { c.r, c.g, c.b } end
    return nil
end

local function hexOf(c) return ("%02x%02x%02x"):format(c[1] * 255 + 0.5, c[2] * 255 + 0.5, c[3] * 255 + 0.5) end
local function classText(cls, s)
    local c = RT.ClassRGB(cls)
    if not c then return s end
    return "|cff" .. hexOf(c) .. s .. "|r"
end

--- A parse's item quality: under 25 poor, 25 uncommon, 50 rare, 75 epic, 95 legendary, 99 artifact (Warcraft Logs').
function RT.ParseQuality(v)
    v = tonumber(v)
    if not v then return nil end
    if v >= 99 then return 6 elseif v >= 95 then return 5 elseif v >= 75 then return 4
    elseif v >= 50 then return 3 elseif v >= 25 then return 2 end
    return 0
end
local QUALITY_NAME = { [0] = "muted", [2] = "good", [3] = "accent", [4] = "accent", [5] = "gold", [6] = "gold" }
function RT.ParseRGB(v)
    local q = RT.ParseQuality(v)
    if not q then return nil end
    local qc = _G.ITEM_QUALITY_COLORS and _G.ITEM_QUALITY_COLORS[q]
    if qc and qc.r then return { qc.r, qc.g, qc.b } end
    return { rgb(QUALITY_NAME[q] or "ink") }
end

--------------------------------------------------------------------
-- the nights: the bot's, else the guild's own from the combat log
--------------------------------------------------------------------

local function classOf(name)
    local m = K.Member and K.Member(name)
    return m and m.class or nil
end

--- One raid from Core/Store.lua's record in the bot's night shape: what the log knows, nothing made up.
function RT.FromRecord(key, n)
    local S = ns.S
    local out = { id = key, day = S.DateOf(key), raid = (type(n.zone) == "string" and n.zone ~= "") and n.zone or "raid",
                  kills = 0, wipes = 0, pulls = {}, players = {}, awards = {}, own = true }
    local t0, t1
    for _, p in ipairs(type(n.pulls) == "table" and n.pulls or {}) do
        local kill = n0(p.k) == 1
        local ms = n0(p.ms)
        out.pulls[#out.pulls + 1] = { boss = tostring(p.b or "?"), kill = kill, dur = ms > 0 and math.floor(ms / 1000) or nil }
        if kill then out.kills = out.kills + 1 else out.wipes = out.wipes + 1 end
        local t = tonumber(p.t)
        if t then
            t0 = math.min(t0 or t, t)
            t1 = math.max(t1 or t, t + ms / 1000)
        end
    end
    if #out.pulls == 0 then out.kills = n0(n.kills) end           -- a whole-date night from before 17 Oct
    if t0 and t1 > t0 then out.minutes = math.floor((t1 - t0) / 60 + 0.5) end
    for name, r in pairs(type(n.raiders) == "table" and n.raiders or {}) do
        if type(r) == "table" and (n0(r.present) > 0 or n0(r.deaths) > 0) then
            out.players[#out.players + 1] = { name = name, cls = classOf(name),
                flask = n0(r.flask) > 0 and 1 or 0, elixir = n0(r.elixir) > 0 and 1 or 0, pot = n0(r.pots) > 0 and 1 or 0,
                kills = n0(r.present), deaths = n0(r.deaths) }
        end
    end
    return out
end

--- What the tab shows: { bot = true|false, nights = { night... } newest first, mvp = table|nil, from = "aigen" }.
--- Own nights are listed as keys and converted one at a time (RT.Night).
function RT.Source()
    local d = ns.Raids and ns.Raids.Data()
    if d and type(d.nights) == "table" and #d.nights > 0 then
        return { bot = true, nights = d.nights, mvp = d.mvp, from = d.from }
    end
    local list = {}
    for _, e in ipairs(ns.S.RaidList()) do
        if not e.archived and type(e.night) == "table" then
            list[#list + 1] = { id = e.key, ownKey = e.key, rec = e.night }
            if #list >= RT.OWN_MAX then break end
        end
    end
    return { bot = false, nights = list }
end

RT._conv = {}
--- The night in the bot's shape (an own night converted once, kept while its record table is the same).
function RT.Night(e)
    if not e or not e.ownKey then return e end
    local c = RT._conv[e.ownKey]
    if c and c.rec == e.rec then return c.night end
    local night = RT.FromRecord(e.ownKey, e.rec)
    RT._conv[e.ownKey] = { rec = e.rec, night = night }
    return night
end

local function nightId(e) return e and (e.id or ((e.day or "") .. "|" .. (e.raid or ""))) end

--- The index of the night on show (the one picked, if it is still there; else the newest).
function RT.Picked(src)
    for i, e in ipairs(src.nights) do
        if RT.view.id and nightId(e) == RT.view.id then return i end
    end
    return 1
end

--- `/bisg night 2026-12-15` and a typed "night 2026-12-15": that night (the first raid of the date).
function RT.PickDay(day)
    local src = RT.Source()
    for _, e in ipairs(src.nights) do
        local d = e.day or (e.ownKey and ns.S.DateOf(e.ownKey))
        if d == day then
            RT.view.id, RT.view.open = nightId(e), nil
            return true
        end
    end
    return false
end

--------------------------------------------------------------------
-- the numbers of a night: tiles, tooltips, the grid's lines
--------------------------------------------------------------------

local function topOf(counts, n)
    local list = {}
    for k, v in pairs(counts) do list[#list + 1] = { k, v } end
    table.sort(list, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
    local out = {}
    for i = 1, math.min(n, #list) do out[i] = list[i] end
    return out, list
end

--- The six tiles: { label, value, colour, tip = { title, { {text, colour}, ... } } }.
function RT.Tiles(night)
    local P = night.players or {}
    local tiles = {}
    -- KILLS
    local met, down, wipesOf = {}, {}, {}
    for _, p in ipairs(night.pulls or {}) do
        met[p.boss] = true
        if p.kill then down[p.boss] = true else wipesOf[p.boss] = (wipesOf[p.boss] or 0) + 1 end
    end
    local nMet, nDown = 0, 0
    for b in pairs(met) do nMet = nMet + 1 if down[b] then nDown = nDown + 1 end end
    local kt = {}
    if nMet > 0 then kt[#kt + 1] = { ("%d %s down of %d met"):format(nDown, plural(nDown, "boss", "bosses"), nMet), "gold" } end
    for b in pairs(met) do
        if not down[b] then kt[#kt + 1] = { ("%s: %d %s, no kill"):format(b, wipesOf[b], plural(wipesOf[b], "wipe")), "muted" } end
    end
    tiles[1] = { "Kills", n0(night.kills), "good", tip = { "Kills", kt } }
    -- WIPES
    local wt = {}
    local cl = night.closest
    if type(cl) == "table" and cl.boss then
        wt[#wt + 1] = { ("%d %s - closest %s at %s%%"):format(n0(night.wipes), plural(n0(night.wipes), "wipe"), cl.boss,
            tostring(cl.pct)), "gold" }
    else
        wt[#wt + 1] = { ("%d %s"):format(n0(night.wipes), plural(n0(night.wipes), "wipe")), "gold" }
    end
    local most = topOf(wipesOf, 1)[1]
    if most and most[2] > 1 then wt[#wt + 1] = { ("%s took %d tries"):format(most[1], most[2] + (down[most[1]] and 1 or 0)), "muted" } end
    tiles[2] = { "Wipes", n0(night.wipes), "warn", tip = { "Wipes", wt } }
    -- FLASK
    local flasked, none = 0, {}
    for _, p in ipairs(P) do if n0(p.flask) > 0 then flasked = flasked + 1 else none[#none + 1] = p.name end end
    table.sort(none)
    local ft = { { ("%d of %d raiders flasked"):format(flasked, #P), "gold" } }
    if #none > 0 then
        local shown = {}
        for i = 1, math.min(6, #none) do shown[i] = none[i] end
        ft[#ft + 1] = { "No flask: " .. table.concat(shown, ", ") .. (#none > 6 and (" and " .. (#none - 6) .. " more") or ""), "muted" }
    end
    tiles[3] = { "Flask", flasked .. "/" .. #P, "ink", tip = { "Flask", ft } }
    -- DEATHS
    local deaths, byName = 0, {}
    for _, p in ipairs(P) do deaths = deaths + n0(p.deaths) byName[p.name] = n0(p.deaths) end
    local dt = { { ("%d deaths in %d pulls"):format(deaths, #(night.pulls or {})), "gold" } }
    local _, all = topOf(byName, 0)
    if all[1] and all[1][2] > 0 then
        local names = {}
        for _, e in ipairs(all) do if e[2] == all[1][2] and #names < 3 then names[#names + 1] = e[1] end end
        dt[#dt + 1] = { ("Most: %s (%d)"):format(table.concat(names, ", "), all[1][2]), "muted" }
    end
    tiles[4] = { "Deaths", deaths, "ink", tip = { "Deaths", dt } }
    -- HITS ON OTHERS (the bot only)
    if night.own then
        tiles[5] = { "Hits on others", "-", "muted", tip = { "Hits on others", { { "comes with the guild bot's numbers", "muted" } } } }
    else
        local ff, mech, who = 0, {}, {}
        for _, p in ipairs(P) do
            ff = ff + n0(p.ff)
            who[p.name] = n0(p.ff)
            for m, c in pairs(type(p.ffSp) == "table" and p.ffSp or {}) do mech[m] = (mech[m] or 0) + n0(c) end
        end
        local ht = { { ("%d hits on raiders"):format(ff), "gold" } }
        local m1 = topOf(mech, 1)[1]
        if m1 then ht[#ht + 1] = { ("Mostly %s (%d)"):format(m1[1], m1[2]), "muted" } end
        local w1 = topOf(who, 1)[1]
        if w1 and w1[2] > 0 then ht[#ht + 1] = { ("Most: %s %d"):format(w1[1], w1[2]), "muted" } end
        tiles[5] = { "Hits on others", ff, "ink", tip = { "Hits on others", ht } }
    end
    -- RAIDERS
    local roles = { tank = 0, healer = 0, dps = 0 }
    local known = false
    for _, p in ipairs(P) do if roles[p.role] then roles[p.role] = roles[p.role] + 1 known = true end end
    local rt = { { ("%d raiders"):format(#P), "gold" } }
    if known then
        rt[1] = { ("%d %s, %d %s, %d damage"):format(roles.tank, plural(roles.tank, "tank"), roles.healer,
            plural(roles.healer, "healer"), roles.dps), "gold" }
    end
    if night.minutes then rt[#rt + 1] = { ("%d min"):format(night.minutes), "muted" } end
    tiles[6] = { "Raiders", #P, "ink", tip = { "Raiders", rt } }
    return tiles
end

--- The raiders, sorted the way the sort buttons say.
RT.SORTS = {
    parse = function(a, b)
        local pa, pb = tonumber(a.parse) or -1, tonumber(b.parse) or -1
        if pa ~= pb then return pa > pb end
        return a.name < b.name
    end,
    cons = function(a, b)
        local ca = n0(a.flask) + n0(a.elixir) + n0(a.pot)
        local cb = n0(b.flask) + n0(b.elixir) + n0(b.pot)
        if ca ~= cb then return ca > cb end
        return RT.SORTS.parse(a, b)
    end,
    deaths = function(a, b)
        if n0(a.deaths) ~= n0(b.deaths) then return n0(a.deaths) > n0(b.deaths) end
        return a.name < b.name
    end,
    ff = function(a, b)
        if n0(a.ff) ~= n0(b.ff) then return n0(a.ff) > n0(b.ff) end
        return a.name < b.name
    end,
    name = function(a, b) return a.name < b.name end,
}

--- What opens under a raider's row: up to three lines (deaths, hits on others, parses).
function RT.Detail(p, own)
    local out = {}
    if type(p.deathList) == "table" and #p.deathList > 0 then
        local by, order = {}, {}
        for _, d in ipairs(p.deathList) do
            local w = tostring(d.by or "?")
            if not by[w] then by[w] = 0 order[#order + 1] = w end
            by[w] = by[w] + 1
        end
        table.sort(order, function(a, b) if by[a] ~= by[b] then return by[a] > by[b] end return a < b end)
        local parts = {}
        for _, w in ipairs(order) do parts[#parts + 1] = w .. (by[w] > 1 and (" x" .. by[w]) or "") end
        out[#out + 1] = { "Deaths: " .. table.concat(parts, ", "), "warn" }
    else
        out[#out + 1] = { n0(p.deaths) > 0 and ("Deaths: " .. n0(p.deaths)) or "Deaths: none", n0(p.deaths) > 0 and "warn" or "good" }
    end
    if own then
        out[#out + 1] = { "Parses and hits on others come with the guild bot's numbers", "muted" }
        return out
    end
    local sp = {}
    for m, c in pairs(type(p.ffSp) == "table" and p.ffSp or {}) do sp[#sp + 1] = { m, n0(c) } end
    table.sort(sp, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
    local hits = {}
    for _, e in ipairs(sp) do hits[#hits + 1] = ("With: %s (%d)"):format(e[1], e[2]) end
    out[#out + 1] = { "Hits on others: " .. (#hits > 0 and table.concat(hits, ", ") or "none"), #hits > 0 and "gold" or "good" }
    local ps = {}
    for b, v in pairs(type(p.parses) == "table" and p.parses or {}) do ps[#ps + 1] = { b, n0(v) } end
    table.sort(ps, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
    if #ps > 0 or p.parse then
        local list = {}
        for _, e in ipairs(ps) do list[#list + 1] = ("%s %d"):format(e[1], e[2]) end
        out[#out + 1] = { ("Parse %s average over the night's kills%s"):format(p.parse and tostring(p.parse) or "-",
            #list > 0 and (": " .. table.concat(list, ", ")) or ""), "ink" }
    end
    return out
end

--- The grid's lines: a raider, then (opened) their detail lines.
function RT.Lines(night)
    local list = {}
    for _, p in ipairs(night.players or {}) do list[#list + 1] = p end
    table.sort(list, RT.SORTS[RT.view.by] or RT.SORTS.parse)
    local out = {}
    for _, p in ipairs(list) do
        out[#out + 1] = { kind = "p", p = p }
        if RT.view.open == p.name then
            for _, l in ipairs(RT.Detail(p, night.own)) do out[#out + 1] = { kind = "d", text = l[1], colour = l[2] } end
        end
    end
    return out
end

--- The MVP box: { title, week, lines = { {name, cls, total} }, tip = { title, lines } } - nil without the bot's board.
function RT.Mvp(mvp)
    if type(mvp) ~= "table" or type(mvp.board) ~= "table" then return nil end
    local out = { title = ((mvp.phase and tostring(mvp.phase) or "Phase") .. " MVP"):upper(), lines = {} }
    for i = 1, math.min(3, #mvp.board) do
        local b = mvp.board[i]
        out.lines[i] = { b.name, b.cls, b.total }
    end
    local time = rawget(_G, "time")
    local function at(s)
        local y, m, d = tostring(s or ""):match("^(%d+)%-(%d+)%-(%d+)")
        if not (y and time) then return nil end
        return time({ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 12 })
    end
    local from, ends, now = at(mvp.from), at(mvp.ends), time and time()
    if from and ends and now and ends > from then
        local wk = 7 * 24 * 3600
        out.week = ("wk %d/%d"):format(math.max(1, math.min(math.ceil((ends - from) / wk), math.floor((now - from) / wk) + 1)),
            math.ceil((ends - from) / wk))
    end
    local tl = {}
    for _, title in ipairs({ "Phase MVP", "MVP tank", "MVP healer", "MVP damage" }) do
        local names = type(mvp.running) == "table" and mvp.running[title]
        if type(names) == "table" and names[1] then tl[#tl + 1] = { title .. ": " .. table.concat(names, ", "), "gold" } end
    end
    for i = 1, math.min(6, #mvp.board) do
        local b = mvp.board[i]
        tl[#tl + 1] = { ("%d. %s  %s  (%s %s)"):format(i, tostring(b.name), tostring(b.total), tostring(b.nights or "?"),
            plural(n0(b.nights), "night")), "ink" }
    end
    if mvp.ends then
        tl[#tl + 1] = { ((mvp.guess and "ends around " or "ends ") .. tostring(mvp.ends))
            .. (mvp.gate and ("  -  %d nights to count"):format(n0(mvp.gate)) or "") .. "  -  sealed until the phase ends", "muted" }
    end
    out.tip = { out.title, tl }
    return out
end

--------------------------------------------------------------------
-- the page
--------------------------------------------------------------------

local function Tip(owner, tip)
    local G = _G.GameTooltip
    if not (G and tip) then return end
    G:SetOwner(owner, "ANCHOR_RIGHT")
    G:SetText(tip[1], 1, 1, 1)
    for _, l in ipairs(tip[2] or {}) do
        local c = type(l[2]) == "table" and l[2] or { rgb(l[2] or "ink") }
        G:AddLine(l[1], c[1], c[2], c[3], true)
    end
    G:Show()
end
local function Untip() if _G.GameTooltip then _G.GameTooltip:Hide() end end
RT.Tip = Tip

local function Hover(b)
    b:SetScript("OnEnter", function(self) Tip(self, self.tip) end)
    b:SetScript("OnLeave", Untip)
end

--- A small framed button with words on it (tiles, night cards, pills).
local function Box(parent, w, h)
    local ui = K.ui
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    Fill(b.bg, "sunken")
    K.Pop(b)
    Hover(b)
    b.ui = ui
    return b
end

local SORT_KEYS = { { "PARSE", "parse", 48 }, { "CONSUMES", "cons", 70 }, { "DEATHS", "deaths", 54 },
                    { "HITS", "ff", 40 }, { "NAME", "name", 44 } }

function K.BuildRaids(page, bodyH, width)
    local ui = K.ui
    local W = width or K.W
    local railW = math.min(RT.RAIL_W, math.floor(W * 0.24))
    page.railW = railW

    -- LEFT: the phase's MVP, then the nights
    local mvpH = 76
    page.mvp = ui.Panel(page, "PHASE MVP", 8, 0, railW, mvpH)
    page.mvpLines = {}
    for i = 1, 3 do
        local name = ui.Text(page.mvp, 12, "ink")
        name:SetPoint("TOPLEFT", 8, -6 - i * 17)
        name:SetWidth(railW - 60)
        local total = ui.Text(page.mvp, 12, "gold", "RIGHT")
        total:SetPoint("TOPRIGHT", -8, -6 - i * 17)
        total:SetWidth(44)
        page.mvpLines[i] = { name, total }
    end
    page.mvpHit = CreateFrame("Button", nil, page.mvp)
    page.mvpHit:SetPoint("TOPLEFT", 0, -18)
    page.mvpHit:SetSize(railW, mvpH - 18)
    Hover(page.mvpHit)

    local nightsY = mvpH + 6
    local nightsH = bodyH - 4 - nightsY
    page.rail = ui.Panel(page, "NIGHTS", 8, nightsY, railW, nightsH)
    page.rail:EnableMouseWheel(true)
    page.rail:SetScript("OnMouseWheel", function(_, delta)
        RT.view.railOff = math.max(0, (RT.view.railOff or 0) - (delta or 0))
        K.Paint()
    end)
    page.cards = {}
    for i = 1, math.max(1, math.floor((nightsH - 22) / (RT.CARD_H + 2))) do
        local c = Box(page.rail, railW - 8, RT.CARD_H)
        c:SetPoint("TOPLEFT", 4, -20 - (i - 1) * (RT.CARD_H + 2))
        c.top = ui.Text(c, 12, "ink")
        c.top:SetPoint("TOPLEFT", 6, -3)
        c.top:SetWidth(railW - 20)
        c.sub = ui.Text(c, 11, "muted")
        c.sub:SetPoint("TOPLEFT", 6, -18)
        c.sub:SetWidth(railW - 20)
        c:SetScript("OnClick", function(self)
            if not self.id then return end
            RT.view.id, RT.view.open = self.id, nil
            if page.grid then page.grid.offset = 0 end
            K.Paint()
        end)
        page.cards[i] = c
    end

    -- RIGHT: tiles, awards, pulls, the raiders
    local x0 = railW + 16
    local mw = W - x0 - 8
    page.tiles = {}
    local tw = math.floor((mw - 5 * 6) / 6)
    for i = 1, 6 do
        local t = Box(page, tw, 40)
        t:SetPoint("TOPLEFT", x0 + (i - 1) * (tw + 6), 0)
        t.label = ui.Text(t, 10, "muted")
        t.label:SetPoint("TOPLEFT", 6, -4)
        t.label:SetWidth(tw - 12)
        t.value = ui.Text(t, 16, "ink")
        t.value:SetPoint("TOPLEFT", 6, -18)
        t.value:SetWidth(tw - 12)
        page.tiles[i] = t
    end

    page.awards = Box(page, mw, 18)
    page.awards:SetPoint("TOPLEFT", x0, -46)
    page.awards.fs = ui.Text(page.awards, 12, "ink")
    page.awards.fs:SetPoint("TOPLEFT", 6, -3)
    page.awards.fs:SetWidth(mw - 12)

    page.pills = {}
    local perRow = math.max(1, math.floor((mw + 4) / (RT.PILL_W + 4)))
    local pw = math.floor((mw + 4) / perRow) - 4
    for i = 1, math.min(RT.PILLS, perRow * 2) do
        local pl = Box(page, pw, 16)
        local r, c = math.floor((i - 1) / perRow), (i - 1) % perRow
        pl:SetPoint("TOPLEFT", x0 + c * (pw + 4), -(68 + r * 18))
        pl.fs = ui.Text(pl, 11, "ink", "CENTER")
        pl.fs:SetPoint("CENTER", 0, 0)
        pl.fs:SetWidth(pw - 4)
        page.pills[i] = pl
    end

    local gy = 108
    local panel = ui.Panel(page, "RAIDERS", x0, gy, mw, bodyH - 4 - gy)
    page.panel = panel
    page.sorts = {}
    local sx = 62
    for _, s in ipairs(SORT_KEYS) do
        local b = CreateFrame("Button", nil, panel)
        b:SetPoint("TOPLEFT", sx, -1)
        b:SetSize(s[3], 16)
        b.bg = b:CreateTexture(nil, "BACKGROUND")
        b.bg:SetAllPoints()
        Fill(b.bg, "sunken")
        K.Pop(b)
        b.fs = ui.Text(b, 10, "ink", "CENTER")
        b.fs:SetPoint("CENTER", 0, 0)
        b.fs:SetText(s[1])
        b.by = s[2]
        b:SetScript("OnClick", function() RT.view.by = s[2] page.grid.offset = 0 K.Paint() end)
        page.sorts[#page.sorts + 1] = b
        sx = sx + s[3] + 4
    end
    -- the corner's note stays pinned to the title's end (the family rule) and right-justified: "20 raiders" sits at the
    -- right edge, clear of the sort buttons

    local function by(key) return function() RT.view.by = key K.Paint() end end
    page.grid = ui.Grid(panel, { "NAME", "PARSE", "FLASK", "ELIXIR", "POT", "KILLS", "DEATHS", "HITS ON OTHERS" },
        { { 178, "LEFT" }, { 40, "CENTER" }, { 38, "CENTER" }, { 42, "CENTER" }, { 32, "CENTER" },
          { 38, "RIGHT" }, { 46, "RIGHT" }, { 100, "RIGHT" } },
        K.LIST_ROWS, 22,
        function(name)
            RT.view.open = RT.view.open ~= name and name or nil
            K.Paint()
        end,
        { [1] = by("name"), [2] = by("parse"), [3] = by("cons"), [7] = by("deaths"), [8] = by("ff") })
    -- THE PARSE BOXES, IN ONE COLUMN (Arn asked twice): a box of the same size behind every number, centred on the
    -- column, so they line up whatever the number's width
    for _, row in ipairs(page.grid.rows) do
        row.box = row:CreateTexture(nil, "ARTWORK")
        row.box:SetPoint("CENTER", row.cells[2], "CENTER", 0, 0)
        row.box:SetSize(30, 14)
        row.box:Hide()
        row.wide = ui.Text(row, 11, "ink")
        row.wide:SetPoint("TOPLEFT", 22, -2)
        row.wide:SetWidth(mw - 40)
        row.wide:Hide()
        row:HookScript("OnEnter", function(self) Tip(self, self.tip) end)
        row:HookScript("OnLeave", Untip)
    end
    page.hint = ui.Text(panel, 13, "ink2")
    page.hint:SetPoint("TOPLEFT", 16, -44)
    page.hint:SetWidth(mw - 32)
    if page.hint.SetWordWrap then page.hint:SetWordWrap(true) end
    page.hint:SetText(RT.EMPTY)
    return page
end

RT.EMPTY = "No raid nights yet.\n\nAfter a raid, IMPORT LOG on RAIDERS reads your combat log and the night shows here. "
    .. "A guild with the BiS guild bot gets its raid pages here too - parses, hits on others, awards and the phase MVP - "
    .. "shared by the officers."

--- A raider's row tooltip: their night in a few lines.
function RT.RowTip(p, own)
    local lines = {}
    local c = RT.ParseRGB(p.parse)
    if p.parse then lines[#lines + 1] = { ("Parse %s"):format(tostring(p.parse)), c or "ink" } end
    for _, l in ipairs(RT.Detail(p, own)) do lines[#lines + 1] = l end
    if type(p.deathList) == "table" then
        for i = 1, math.min(RT.DETAIL_DEATHS, #p.deathList) do
            local d = p.deathList[i]
            lines[#lines + 1] = { ("  %s: %s%s"):format(tostring(d.boss or "?"), tostring(d.by or "?"),
                d.src and d.src ~= d.boss and (" (" .. tostring(d.src) .. ")") or ""), "muted" }
        end
    end
    lines[#lines + 1] = { "click: open their night here", "muted" }
    return { classText(p.cls, p.name), lines }
end

local function yes(v) return n0(v) > 0 and "yes" or "-" end
local function yesC(v) return n0(v) > 0 and "good" or "muted" end

function K.PaintRaids(p)
    local ui = K.ui
    local src = RT.Source()
    local idx = RT.Picked(src)
    local night = RT.Night(src.nights[idx])
    RT.shown = { src = src, night = night }

    -- MVP
    local m = src.bot and RT.Mvp(src.mvp)
    p.mvp.title:SetText(m and m.title or "PHASE MVP")
    p.mvp.right:SetText(m and m.week or "")
    for i, l in ipairs(p.mvpLines) do
        local e = m and m.lines[i]
        if e then
            l[1]:SetText(classText(e[2], tostring(e[1])))
            l[2]:SetText(tostring(e[3] or ""))
        else
            l[1]:SetText(i == 1 and T().text("muted", m and "" or "comes with the guild bot") or "")
            l[2]:SetText("")
        end
    end
    p.mvpHit.tip = m and m.tip or { "Phase MVP", { { "The guild bot's phase board: who leads the phase, by part.", "muted" } } }

    -- NIGHTS
    local cards = p.cards
    local most = math.max(0, #src.nights - #cards)
    RT.view.railOff = math.max(0, math.min(RT.view.railOff or 0, most))
    for i, c in ipairs(cards) do
        local j = i + RT.view.railOff
        local e = src.nights[j]
        if e then
            local n = e.ownKey and { day = ns.S.DateOf(e.ownKey), raid = e.rec.zone, kills = e.rec.kills } or e
            local nn = (e.ownKey and RT.Night(e)) or e
            c.id = nightId(e)
            c.top:SetText(T().text("gold", tostring(n.day or "?"):sub(6)) .. "  " .. tostring(n.raid or "raid"))
            c.sub:SetText(("%d %s - %d %s - %d raiders"):format(n0(nn.kills), plural(n0(nn.kills), "kill"), n0(nn.wipes),
                plural(n0(nn.wipes), "wipe"), #(nn.players or {})))
            Fill(c.bg, j == idx and "accentSoft" or "sunken")
            local tl = { { tostring(n.day) .. " - " .. tostring(n.raid or "raid"), "gold" } }
            if nn.minutes then tl[#tl + 1] = { nn.minutes .. " min", "muted" } end
            if type(nn.closest) == "table" and nn.closest.boss then
                tl[#tl + 1] = { ("closest wipe: %s at %s%%"):format(nn.closest.boss, tostring(nn.closest.pct)), "muted" }
            end
            c.tip = { "Night", tl }
            c:Show()
        else
            c.id, c.tip = nil, nil
            c:Hide()
        end
    end
    p.rail.right:SetText(#src.nights > #cards and (("%d-%d of %d"):format(RT.view.railOff + 1,
        math.min(#src.nights, RT.view.railOff + #cards), #src.nights)) or tostring(#src.nights))

    -- nothing at all: the hint says where nights come from
    if not night then
        for _, t in ipairs(p.tiles) do t:Hide() end
        for _, pl in ipairs(p.pills) do pl:Hide() end
        p.awards:Hide()
        for _, row in ipairs(p.grid.rows) do ui.SetRow(row, nil, {}) row.box:Hide() row.wide:Hide() end
        p.panel.right:SetText("")
        p.hint:Show()
        return
    end
    p.hint:Hide()

    -- TILES
    for i, t in ipairs(RT.Tiles(night)) do
        local tile = p.tiles[i]
        tile.label:SetText(t[1])
        tile.value:SetText(tostring(t[2]))
        tile.value:SetTextColor(rgb(t[3]))
        tile.tip = t.tip
        tile:Show()
    end

    -- AWARDS: as many as fit the line, every one in the tooltip
    local aw = type(night.awards) == "table" and night.awards or {}
    if #aw > 0 then
        local parts, tl = { T().text("gold", "AWARDS") }, {}
        local show = math.min(#aw, 4)
        for i = 1, show do
            local a = aw[i]
            parts[#parts + 1] = T().text("muted", tostring(a.tag or "")) .. " " .. classText(a.cls, tostring(a.who or "?"))
        end
        if #aw > show then parts[#parts + 1] = T().text("muted", ("+%d more"):format(#aw - show)) end
        for _, a in ipairs(aw) do
            tl[#tl + 1] = { ("%s: %s - %s"):format(tostring(a.title or a.tag), tostring(a.who), tostring(a.line or "")), "ink" }
        end
        p.awards.fs:SetText(table.concat(parts, "   "))
        p.awards.tip = { "Awards of the night", tl }
    else
        p.awards.fs:SetText(T().text("gold", "AWARDS") .. "   " .. T().text("muted",
            night.own and "come with the guild bot" or "none this night"))
        p.awards.tip = nil
    end
    p.awards:Show()

    -- PULLS: a pill a pull, in order; past the room, the last pill holds the rest
    local pulls = night.pulls or {}
    for i, pl in ipairs(p.pills) do
        local q = pulls[i]
        local rest = #pulls > #p.pills and i == #p.pills
        if rest then
            local tl = {}
            for j = i, #pulls do
                local r = pulls[j]
                tl[#tl + 1] = { ("%d. %s - %s"):format(j, r.boss, r.kill and "kill" or "wipe"), r.kill and "good" or "warn" }
            end
            pl.fs:SetText(("+%d more"):format(#pulls - i + 1))
            pl.fs:SetTextColor(rgb("muted"))
            pl.tip = { "More pulls", tl }
            pl:Show()
        elseif q then
            local word = tostring(q.boss):match("^([^%s,]+)") or tostring(q.boss)
            local pct = tonumber(q.pct)
            pl.fs:SetText(word .. (q.kill and "" or (pct and pct > 0 and (" " .. math.floor(pct + 0.5) .. "%") or " x")))
            pl.fs:SetTextColor(rgb(q.kill and "good" or "warn"))
            local d = tonumber(q.dur)
            pl.tip = { q.boss, { { q.kill and "Kill" or ("Wipe" .. (pct and pct > 0 and (" at " .. pct .. "%") or "")), q.kill and "good" or "gold" },
                                 { ("Pull %d%s"):format(i, d and ("  -  %d:%02d"):format(math.floor(d / 60), d % 60) or ""), "muted" } } }
            pl:Show()
        else
            pl.tip = nil
            pl:Hide()
        end
    end

    -- THE RAIDERS
    for _, s in ipairs(p.sorts) do
        Fill(s.bg, s.by == RT.view.by and "accentSoft" or "sunken")
        s.fs:SetTextColor(rgb(s.by == RT.view.by and "gold" or "ink"))
    end
    local lines = RT.Lines(night)
    local g = p.grid
    local off = ui.Scroll(g, #lines)
    for i, row in ipairs(g.rows) do
        local l = lines[i + off]
        row.tip = nil
        if not l then
            ui.SetRow(row, nil, {})
            row.box:Hide()
            row.wide:Hide()
        elseif l.kind == "p" then
            local q = l.p
            local role = (q.role == "tank" or q.role == "healer") and ("  " .. T().text("muted", q.role)) or ""
            local own = night.own
            ui.SetRow(row, q.name,
                { tostring(q.name) .. role, q.parse and tostring(math.floor(n0(q.parse) + 0.5)) or "-",
                  yes(q.flask), yes(q.elixir), yes(q.pot), q.kills ~= nil and tostring(q.kills) or "-",
                  tostring(n0(q.deaths)), own and "-" or tostring(n0(q.ff)) },
                { RT.ClassRGB(q.cls) or "ink", q.parse and { 0.06, 0.05, 0.09 } or "muted", yesC(q.flask), yesC(q.elixir),
                  yesC(q.pot), "ink", n0(q.deaths) > 0 and "warn" or "muted", "ink" })
            row.who = q.name
            local pc = RT.ParseRGB(q.parse)
            if pc then
                row.box:SetColorTexture(pc[1], pc[2], pc[3], 1)
                row.box:Show()
            else
                row.box:Hide()
            end
            row.wide:Hide()
            row.tip = RT.RowTip(q, own)
        else
            ui.SetRow(row, "", {})
            row.key = nil
            row.box:Hide()
            row.wide:SetText(l.text)
            row.wide:SetTextColor(rgb(l.colour or "ink"))
            row.wide:Show()
            row:Show()
        end
    end
    p.panel.right:SetText(("%d raiders"):format(#(night.players or {})) .. ui.Showing(g))
end

--- The status line when the tab opens: where the numbers come from, said once (never a banner over the rows).
function RT.SayLine()
    local src = RT.Source()
    if src.bot then
        return ("the guild bot's raid pages (from %s), %d nights - pick a night on the left, click a raider for their night")
            :format(tostring(src.from or "the bot"), #src.nights)
    end
    if #src.nights == 0 then return "no raid nights yet - after a raid, IMPORT LOG on RAIDERS reads your combat log" end
    return "your own nights from the combat log - parses, hits on others, awards and the MVP come with a guild bot"
end

-- a new copy of the raid pages arrived (an officer's share): the open tab shows it
if ns.Raids then
    local before = ns.Raids.OnChange
    ns.Raids.OnChange = function()
        if before then before() end
        local f = K.frame
        if K.page == "raids" and f and f.IsShown and f:IsShown() then K.Paint() end
    end
end
