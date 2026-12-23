--[[
  BiSGuild :: Core/Sims.lua - the SIMS tab (7 Dec 2026, step 3 of 3, TEST NUMBERS first).

  Arn, 7 Dec: "Sims tab, only when bisg sims tab is open, when loot council hovers over an item it says what raider in
  the raid will give most dps and most raid dps" - and the secret sauce: the score also weighs attendance, consumes,
  enchants and the gear gap, so an item does not go to the raider who misses nights and never flasks. "go build the tab
  with test numbers". Mockup: https://claude.ai/code/artifact/a7cf2aa5-9ab4-4577-89d9-b4b9e1173025 (Main + Tooltip).

    the page     the item (the last one hovered anywhere while this page shows), BEST DPS and BEST RAID DPS as number
                 boxes, and every raider ranked: # RAIDER SCORE SIM ATTEND CONSUMES ENCHANTS · GAP
    the tooltip  only while this page shows: an equippable item's tooltip gets the top raiders, the most raid DPS, and
                 who already has it from a pug (never counted against them). Shift = every raider.

  THE SCORE EXPLAINS, IT NEVER PICKS (Arn: loot council decides). Five parts, each 0..1, weighted (SM.WEIGHTS, 25 each
  until the officers' WEIGHTS page): sim = this raider's gain / the best gain for the item; attend = nights / of;
  consumes = flask 1, elixirs 0.6, none 0, less a quarter per missing enchant; gap = large 1, medium 0.6, small 0.3;
  parse = the average parse on the bot's raid nights (22 Dec), left out for a raider without one.

  WHERE THE NUMBERS COME FROM: `BiSGuildSims` (Data/Sims.lua, written by the box's script - steps 1 and 2, not built).
  Until it exists the page shows TEST NUMBERS from SM.TEST_RAID, and says so in its status line and every tooltip.
  The shape it reads (version 1):
      BiSGuildSims = { v = 1, at = <server time>, from = "<who sent it>",
        raiders = { ["<whole name>"] = { class = "WARRIOR", attend = { 6, 6 }, cons = "flask" | "elixir" | "none",
                                         ench = <missing enchants>, gap = "large" | "medium" | "small" | "none",
                                         items = { [<item id>] = { <dps gain>, <raid dps gain> } },
                                         has = { [<item id>] = "pug" | "guild" },
                                         use = { flask = 0..100, elixir = 0..100, pot = 0..100 },
                                         score = "heal" } } }
      `use` (optional, 10 Dec): the share of nights with a flask, elixirs, and potions in boss fights. Without it the
      one `cons` word counts and pots are left out. Each officer weighs them with their own steppers (SM.CONS_W).
      `score = "heal"` (optional, 22 Dec): a HEALER. The sim only measures damage, so the box scores a healer's items in
      healing power points instead (Arn: "add healers too") - +30 = worth 30 more healing power, never DPS. Healers are
      ranked against healers and DPS against DPS (SM.Rank: each its own best), say "healing" wherever a DPS raider says
      "DPS", and never count for the most raid DPS.

  Off by default (`/bisg sims on`, the options window): off, the tab is not in the terminal and no tooltip is touched.
]]
local _, ns = ...
local K = ns.K

local SM = {}
ns.Sims = SM

SM.SAMPLE_ITEM = 18404                -- Onyxia Tooth Pendant: the page's item until one is hovered
SM.WEIGHTS = { sim = 25, att = 25, con = 25, gap = 25, parse = 25 }
SM.CONS = { flask = 1, elixir = 0.6, none = 0 }
SM.CONS_WORD = { flask = "flask", elixir = "elixirs", none = "none" }
SM.GAP = { large = 1, medium = 0.6, small = 0.3, none = 0 }
SM.TIP_ROWS = 4                       -- raiders in a tooltip; Shift shows them all
SM.LOW_ATTEND = 0.5                   -- under this share of nights a tooltip row says why instead of the DPS
SM.ROWS = 25
-- CONSUMES, each officer's own steppers (Arn, 6 Dec: "flask counts most, elixirs a bit less, in-combat consumes a bit
-- less again"; 10 Dec: "each officer's own"). Points for a consume used on every night; saved only once changed.
SM.CONS_W = { flask = 100, elixir = 60, pot = 30 }

--- A healer's numbers are healing power points, not DPS (the box's `score = "heal"`).
function SM.IsHeal(r) return type(r) == "table" and r.score == "heal" end
--- The word after a gain: "DPS", or "healing" for a healer.
function SM.Unit(r) return SM.IsHeal(r) and "healing" or "DPS" end

-- the mockup's raid, so the test numbers read like a real night (the names are made up)
SM.TEST_RAID = {
    { name = "Forge Hammer", class = "WARRIOR", attend = { 6, 6 }, cons = "flask", ench = 0, gap = "large" },
    { name = "Old Magus", class = "MAGE", attend = { 6, 6 }, cons = "flask", ench = 0, gap = "small", lift = 1.68 },
    { name = "Quick Knives", class = "ROGUE", attend = { 5, 6 }, cons = "elixir", ench = 0, gap = "medium" },
    { name = "Long Shot", class = "HUNTER", attend = { 6, 6 }, cons = "elixir", ench = 1, gap = "small" },
    { name = "Berry Great", class = "DRUID", attend = { 2, 6 }, cons = "none", ench = 1, gap = "large" },
    { name = "Holy Light", class = "PALADIN", attend = { 4, 6 }, cons = "flask", ench = 0, gap = "medium" },
    { name = "Shadow Bolt", class = "WARLOCK", attend = { 6, 6 }, cons = "elixir", ench = 0, gap = "medium", lift = 1.4 },
    { name = "Pug Earner", class = "SHAMAN", attend = { 3, 6 }, cons = "flask", ench = 0, gap = "small", pug = true },
}

local function DB() return ns.DB() end

local function plain(v)
    if v == nil then return nil end
    if issecretvalue then
        local ok, secret = pcall(issecretvalue, v)
        if not ok or secret then return nil end
    end
    return v
end

--- Off unless switched on.
function SM.On() return DB().sims == true end

--- `/bisg sims on|off`, the options window. Off: the tab leaves the terminal (and the page, if it shows).
function SM.SetOn(on)
    DB().sims = on and true or false
    local f = K.frame
    if f then
        if K.PlaceKeys then K.PlaceKeys(f) end
        if not on and K.page == "sims" and f:IsShown() then K.Go("raiders") end
    end
    return SM.On()
end

--- A sims table we can read: version 1, a time, raiders.
function SM.Valid(d)
    return type(d) == "table" and d.v == 1 and type(d.raiders) == "table" and type(tonumber(d.at)) == "number"
end

--- This guild's book, or nil when the client has not named a guild (sims are kept per guild, never guildless).
local function Book()
    if not (IsInGuild and IsInGuild()) then return nil end
    local key = ns.GuildKey()
    if not key or key:sub(1, 2) == "-|" then return nil end
    return ns.Books()
end

--- THE FILE IS AN IMPORT, THE BOOK IS THE COPY: Data/Sims.lua is written into the game folder by the box's script and is
--- wiped by every update of the addon (a CurseForge update replaces the folder), so the first time it is newer than the
--- guild's book it goes INTO the book, and the book is what everything reads. Answers whether it was taken.
function SM.Import()
    local file = _G.BiSGuildSims
    if file == nil or SM._imported == file then return false end
    local b = Book()
    if not (SM.Valid(file) and b) then return false end
    SM._imported = file                                -- looked at once a session, not on every tooltip
    local have = b.sims
    if SM.Valid(have) and tonumber(have.at) >= tonumber(file.at) then return false end
    b.sims = file
    if not file.from or file.from == "" then file.from = ns.X and ns.X.Me() or "?" end
    return true
end

--- The numbers: the guild's book (from the file or from an officer over the guild channel), else a valid file on its
--- own (not in a guild), else nil - then the page shows test numbers.
function SM.Data()
    SM.Import()
    local b = Book()
    if b and SM.Valid(b.sims) then return b.sims end
    local file = _G.BiSGuildSims
    if not b and SM.Valid(file) then return file end
    return nil
end

--- A number that stays the same for the same name and item, so a test raider's gain does not jump between looks.
function SM.Hash(s)
    local h = 5381
    for i = 1, #s do h = (h * 33 + s:byte(i)) % 2147483647 end
    return h
end

--- The test raid's numbers for one item: each raider's gain 10..49 DPS, raid gain lifted for a raider whose buff or
--- debuff helps the group (Improved Shadow Bolt, a mage's crit buff - the "most raid DPS" line). The pug has it.
function SM.TestRaid(item)
    local out = {}
    for _, t in ipairs(SM.TEST_RAID) do
        local gain = 10 + SM.Hash(t.name .. ":" .. tostring(item)) % 40
        local r = { class = t.class, attend = t.attend, cons = t.cons, ench = t.ench, gap = t.gap,
                    items = { [item] = { gain, math.floor(gain * (t.lift or 1.05) + 0.5) } }, has = {} }
        if t.pug then r.has[item] = "pug" r.items[item] = { 0, 0 } end
        out[t.name] = r
    end
    return out
end

--- Who is in your raid right now, by whole name (plain names only), or nil when you are in no group - then every
--- raider with numbers is ranked.
function SM.InRaid()
    local n = GetNumGroupMembers and plain(GetNumGroupMembers()) or 0
    if not n or n == 0 then return nil end
    local set = {}
    local raid = IsInRaid and plain(IsInRaid())
    for i = 1, n do
        local unit = raid and ("raid" .. i) or (i == 1 and "player" or ("party" .. (i - 1)))
        local ok, name = pcall(GetUnitName or UnitName, unit, true)
        name = ok and plain(name) or nil
        if type(name) == "string" then set[name] = true end
    end
    return set
end

--- This officer's consume points: flask, elixir, pot (0..100 each, the defaults until changed).
function SM.ConsW()
    local mine = DB().consW
    local out = {}
    for k, v in pairs(SM.CONS_W) do
        local m = type(mine) == "table" and tonumber(mine[k])
        out[k] = m and math.max(0, math.min(100, m)) or v
    end
    return out
end

--- `/bisg council flask 80`, the options window's steppers. nil = back to the default.
function SM.SetConsW(key, v)
    if SM.CONS_W[key] == nil then return nil end
    local db = DB()
    db.consW = type(db.consW) == "table" and db.consW or {}
    v = tonumber(v)
    db.consW[key] = v and math.max(0, math.min(100, math.floor(v + 0.5))) or nil
    return SM.ConsW()[key]
end

--- How much of every night this raider had each consume, 0..100: the box's `use` when it sent one, else from the one
--- word (a flask or elixirs every night; pots unknown, so they are left out of the sum instead of counted as none).
function SM.Use(r)
    local u = type(r.use) == "table" and r.use
    if u then
        local function pc(v) return math.max(0, math.min(100, tonumber(v) or 0)) end
        return { flask = pc(u.flask), elixir = pc(u.elixir), pot = pc(u.pot) }, true
    end
    return { flask = r.cons == "flask" and 100 or 0, elixir = r.cons == "elixir" and 100 or 0 }, false
end

--- The consumes part, 0..1 before enchants: a flask night earns the flask's points, an elixir night (only where no
--- flask) the elixir's, pots their own on top, over the most a raider could earn. With the default points and only the
--- one word, flask = 1 and elixirs = 0.6, the same as before the steppers.
function SM.ConsPart(r, w)
    w = w or SM.ConsW()
    local u, pots = SM.Use(r)
    local top = math.max(w.flask, w.elixir) + (pots and w.pot or 0)
    if top <= 0 then return 0 end
    local fl = u.flask
    local el = math.min(u.elixir, 100 - fl)
    local got = fl * w.flask + el * w.elixir + (pots and u.pot * w.pot or 0)
    return math.max(0, math.min(1, got / (100 * top)))
end

--- A raider's average parse over the bot's raid nights, 0..100, or nil when there is none (Arn, 22 Dec: "attendance
--- consuming parses etc"). Counted once per copy of the raid pages.
function SM.ParseOf(name, d)
    d = d or (ns.Raids and ns.Raids.Data())
    if not d then return nil end
    if SM._parseFrom ~= d then
        local sum, n = {}, {}
        for _, night in ipairs(type(d.nights) == "table" and d.nights or {}) do
            for _, p in ipairs(type(night.players) == "table" and night.players or {}) do
                local v = tonumber(p.parse)
                if v and p.name then sum[p.name], n[p.name] = (sum[p.name] or 0) + v, (n[p.name] or 0) + 1 end
            end
        end
        for k, v in pairs(sum) do sum[k] = v / n[k] end
        SM._parseFrom, SM._parses = d, sum
    end
    return SM._parses[name]
end

--- One raider's parts and the score, 0..100. `parse` (0..100) is the fifth part; a raider without one is scored on the
--- other four - no logs is not a bad parse.
function SM.Score(r, gain, best, w, parse)
    w = w or SM.WEIGHTS
    local at = r.attend or {}
    local parts = {
        sim = best > 0 and math.max(0, gain) / best or 0,
        att = (tonumber(at[2]) or 0) > 0 and math.min(1, (tonumber(at[1]) or 0) / at[2]) or 0,
        con = SM.ConsPart(r) * math.max(0, 1 - 0.25 * (tonumber(r.ench) or 0)),
        gap = SM.GAP[r.gap] or 0,
        parse = parse and math.max(0, math.min(1, parse / 100)) or nil,
    }
    local sum, total = 0, 0
    for k, wt in pairs(w) do
        if parts[k] then
            sum = sum + wt * parts[k]
            total = total + wt
        end
    end
    return total > 0 and math.floor(100 * sum / total + 0.5) or 0, parts
end

--- Every raider for one item, best score first. Returns rows, the source ("test" or "sims"), the best DPS row, the
--- best raid DPS row and the best healer row. A raider who already has it from a pug is listed last, never ranked and
--- never scored. A healer's gain is scored against the best HEALER's gain, a DPS raider's against the best DPS gain:
--- healing points run bigger than DPS, so one scale would put every healer first.
function SM.Rank(item)
    local d = SM.Data()
    local raiders, source = d and d.raiders, "sims"
    if not raiders then raiders, source = SM.TestRaid(item), "test" end
    local here = source == "sims" and SM.InRaid() or nil
    local rows, best = {}, { dps = 0, heal = 0 }
    for name, r in pairs(raiders) do
        if not here or here[name] then
            local g = r.items and r.items[item]
            local row = { name = name, r = r, class = r.class, gain = g and tonumber(g[1]) or nil,
                          raid = g and tonumber(g[2]) or nil, has = r.has and r.has[item],
                          kind = SM.IsHeal(r) and "heal" or "dps" }
            rows[#rows + 1] = row
            if not row.has and row.gain and row.gain > best[row.kind] then best[row.kind] = row.gain end
        end
    end
    local top, topRaid = {}, nil
    for _, row in ipairs(rows) do
        if not row.has and row.gain then
            row.score, row.parts = SM.Score(row.r, row.gain, best[row.kind], nil, SM.ParseOf(row.name))
            if not top[row.kind] or row.gain > top[row.kind].gain then top[row.kind] = row end
            if row.kind == "dps" and row.raid and (not topRaid or row.raid > topRaid.raid) then topRaid = row end
        end
    end
    table.sort(rows, function(a, b)
        local ka, kb = a.score ~= nil, b.score ~= nil
        if ka ~= kb then return ka end
        if ka and a.score ~= b.score then return a.score > b.score end
        return a.name < b.name
    end)
    return rows, source, top.dps, topRaid, top.heal
end

--- What the page says about where its numbers come from.
function SM.SourceLine(source)
    if source == "test" then return "TEST NUMBERS - made up until the box's nightly sims arrive" end
    local d = SM.Data()
    local when = d.at and date and date("%d %b %H:%M", d.at) or "?"
    return ("sims from %s  -  from %s"):format(when, tostring(d.from or "?"))
end

local function ItemInfo(item)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not get then return nil end
    local ok, name, _, quality, _, _, _, _, _, equipLoc = pcall(get, item)
    if not ok then return nil end
    return plain(name), plain(quality), plain(equipLoc)
end

--- Gear only: a weapon or armour, by the client's own class for the item (asked without waiting for the item's data).
function SM.IsGear(item)
    local get = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not get then return false end
    local ok, _, _, _, equipLoc, _, classID = pcall(get, item)
    if not ok then return false end
    classID, equipLoc = plain(classID), plain(equipLoc)
    if classID == 2 or classID == 4 then return equipLoc ~= nil and equipLoc ~= "" and equipLoc ~= "INVTYPE_NON_EQUIP_IGNORE" end
    return false
end

--------------------------------------------------------------------
-- the page
--------------------------------------------------------------------

function K.BuildSims(page, bodyH, width)
    local ui = K.ui
    width = width or K.W
    local topH = 78
    local boxW = 150
    local itemW = math.min(300, width - 16 - 2 * (boxW + 6) - 200)
    page.item = ui.Panel(page, "ITEM (HOVERED OR DROPPED)", 8, 0, itemW, topH)
    page.itemName = ui.Text(page.item, 15, "ink")
    page.itemName:SetPoint("TOPLEFT", 8, -26)
    page.itemName:SetWidth(itemW - 16)
    page.itemSlot = ui.Text(page.item, 11, "muted")
    page.itemSlot:SetPoint("TOPLEFT", 8, -50)
    page.itemSlot:SetWidth(itemW - 16)

    -- number boxes: a caps label over one big number, the name under it (the family's number box)
    local function Box(title, x)
        local b = ui.Panel(page, title, x, 0, boxW, topH)
        b.big = ui.Text(b, 24, "good", "CENTER")
        b.big:SetPoint("TOP", 0, -22)
        b.big:SetWidth(boxW - 8)
        b.who = ui.Text(b, 11, "ink2", "CENTER")
        b.who:SetPoint("TOP", 0, -54)
        b.who:SetWidth(boxW - 8)
        return b
    end
    page.best = Box("BEST DPS", 8 + itemW + 6)
    page.bestRaid = Box("BEST RAID DPS", 8 + itemW + 6 + boxW + 6)
    local noteX = 8 + itemW + 6 + 2 * (boxW + 6)
    page.note = ui.Panel(page, "IN THIS RAID", noteX, 0, width - noteX - 8, topH)
    page.noteText = ui.Text(page.note, 11, "ink2")
    page.noteText:SetPoint("TOPLEFT", 8, -24)
    page.noteText:SetWidth(width - noteX - 24)
    if page.noteText.SetWordWrap then page.noteText:SetWordWrap(true) end

    page.list = ui.Panel(page, "RAIDERS FOR THIS ITEM", 8, topH + 6, width - 16, bodyH - 10 - topH)
    page.grid = ui.Grid(page.list, { "#", "RAIDER", "SCORE", "SIM", "ATTEND", "CONSUMES", "ENCHANTS  -  GAP" },
        { { 22, "RIGHT" }, { 170, "LEFT" }, { 50, "RIGHT" }, { 64, "RIGHT" }, { 60, "RIGHT" }, { 90, "LEFT" }, { 206, "LEFT" } },
        SM.ROWS, 22, function() end)
    -- HOVER A ROW FOR ITS BREAKDOWN: the four parts and their weights, so the score explains itself
    for _, row in ipairs(page.grid.rows) do
        row:SetScript("OnEnter", function(self)
            local tip, r = _G.GameTooltip, self.simRow
            if not (tip and r) then return end
            tip:SetOwner(self, "ANCHOR_RIGHT")
            tip:SetText(r.name)
            if r.has then
                tip:AddLine(r.has == "pug" and "already has it - earned on their own (pug), not counted against them"
                    or "already has it", 0.8, 0.8, 0.8, true)
            elseif r.parts then
                local w = SM.WEIGHTS
                tip:AddDoubleLine(r.kind == "heal" and "healing gain (healers only)" or "sim gain",
                    ("%d%%  x %d"):format(math.floor(100 * r.parts.sim + 0.5), w.sim))
                tip:AddDoubleLine("attendance", ("%d%%  x %d"):format(math.floor(100 * r.parts.att + 0.5), w.att))
                tip:AddDoubleLine("consumes + enchants", ("%d%%  x %d"):format(math.floor(100 * r.parts.con + 0.5), w.con))
                tip:AddDoubleLine("gear gap", ("%d%%  x %d"):format(math.floor(100 * r.parts.gap + 0.5), w.gap))
                if r.parts.parse then
                    tip:AddDoubleLine("parses", ("%d%%  x %d"):format(math.floor(100 * r.parts.parse + 0.5), w.parse))
                end
                tip:AddDoubleLine("score", tostring(r.score))
            end
            tip:Show()
        end)
        row:SetScript("OnLeave", function() if _G.GameTooltip then _G.GameTooltip:Hide() end end)
    end
    return page
end

function K.PaintSims(p)
    local ui = K.ui
    local item = SM.item or SM.SAMPLE_ITEM
    local name, quality, equipLoc = ItemInfo(item)
    p.itemName:SetText(name or ("item " .. tostring(item)))
    local qc = quality and _G.ITEM_QUALITY_COLORS and _G.ITEM_QUALITY_COLORS[quality]
    if qc then p.itemName:SetTextColor(qc.r, qc.g, qc.b) else p.itemName:SetTextColor(ui.rgb("ink")) end
    local slot = equipLoc and type(_G[equipLoc]) == "string" and _G[equipLoc] or ""
    p.itemSlot:SetText(slot ~= "" and slot or "hover an item in bags or loot, or click a chat link")

    local rows, source, topDps, topRaid, topHeal = SM.Rank(item)
    -- the left box is the best DPS; an item only healers can use shows the best healer instead, and says so
    local best = topDps or topHeal
    p.best.title:SetText(best and best == topHeal and "BEST HEALING" or "BEST DPS")
    p.best.big:SetText(best and ("+" .. best.gain) or "-")
    p.best.who:SetText(best and best.name or "")
    p.bestRaid.big:SetText(topRaid and ("+" .. topRaid.raid) or "-")
    p.bestRaid.who:SetText(topRaid and (topRaid.name .. ((topRaid.raid or 0) > (topRaid.gain or 0) * 1.2 and "  (lifts the group)" or "")) or "")

    local ranked, without = 0, 0
    for _, r in ipairs(rows) do
        if r.score then ranked = ranked + 1 elseif not r.has then without = without + 1 end
    end
    p.noteText:SetText(source == "test"
        and "Test numbers: a made-up raid of 8. Loot council decides - the score explains, it never picks."
        or ("Only raiders in your raid now. %d of %d have sims. Someone in the other group never counts as absent.")
            :format(ranked, ranked + without))

    local off = ui.Scroll(p.grid, #rows)
    p.list.right:SetText(("%d ranked"):format(ranked) .. ui.Showing(p.grid))
    local colours = _G.RAID_CLASS_COLORS
    for i, row in ipairs(p.grid.rows) do
        local r = rows[i + off]
        row.simRow = r
        if r then
            local cc = r.class and colours and colours[r.class]
            local nameColour = cc and { cc.r, cc.g, cc.b } or "ink"
            local rr = r.r
            local at = rr.attend or {}
            local low = (tonumber(at[2]) or 0) > 0 and (tonumber(at[1]) or 0) / at[2] < SM.LOW_ATTEND
            local enchWord = (tonumber(rr.ench) or 0) > 0 and (rr.ench .. " missing") or "all"
            if r.has then
                ui.SetRow(row, r.name, { "-", r.name, "-", "+0", ("%d/%d"):format(at[1] or 0, at[2] or 0), "",
                    r.has == "pug" and "already has it  -  pug, not counted against" or "already has it" },
                    { "muted", "muted", "muted", "muted", "muted", "muted", "muted" })
            else
                local rank = 0
                for j = 1, i + off do if rows[j].score then rank = rank + 1 end end
                local sim = r.gain and ("+" .. r.gain .. (r.kind == "heal" and " heal" or "")) or "no sim"
                ui.SetRow(row, r.name, { r.score and rank or "-", r.name, r.score or "-", sim,
                    ("%d/%d%s"):format(at[1] or 0, at[2] or 0, low and " !" or ""), SM.CONS_WORD[rr.cons] or "?",
                    enchWord .. "  -  " .. tostring(rr.gap or "?") },
                    { "gold", nameColour, "ink", "good", low and "warn" or "ink2", rr.cons == "none" and "warn" or "ink2",
                      (tonumber(rr.ench) or 0) > 0 and "warn" or "ink2" })
            end
            row.who = (source == "sims") and r.name or nil
        else
            ui.SetRow(row, nil, {})
        end
    end
    p.source = source
end

--------------------------------------------------------------------
-- sharing: the guild channel (Core/Share.lua's MOD "GLOG", officers believed)
--
--   SHAVE |<at>.<check>               an officer, with its other HAVE lines (X.Announce): the sims it holds
--   SWANT |<at>                       anyone holding older ones (or none)
--   SIMS  |<at>|<check>|i|n|<part>    one officer answers; every member missing them takes the same copy
--
-- Newest `at` wins whole - a night's sims are one snapshot, not something to merge. The check number is over the
-- whole text, so a copy spliced from two officers' parts is refused. The parts go out one at a time, only out of a
-- fight and only while Share's own queue is empty (SM.Pump), so a raid's boss pulls never wait behind sims.
--------------------------------------------------------------------

SM.MAX_PARTS = 100                    -- 20 KB: a 25-man raid's sims for a tier's loot is about half of that
SM.PUMP_GAP = 2.5                     -- seconds between two of our parts (Share's own gap is 2, the lib's 1)
SM.out = {}                           -- our parts, waiting their turn
local CONS_CODE = { flask = "f", elixir = "e", none = "n" }
local CONS_OF = { f = "flask", e = "elixir", n = "none" }
local GAP_CODE = { large = "l", medium = "m", small = "s", none = "n" }
local GAP_OF = { l = "large", m = "medium", s = "small", n = "none" }
local HAS_CODE = { pug = "p", guild = "g" }
local HAS_OF = { p = "pug", g = "guild" }
local function okName(s) return type(s) == "string" and s ~= "" and #s <= 48 and not s:find("[:;#,%.|/=~]") end
local function int(v) return math.floor(tonumber(v) or 0) end

--- from#Name:CLASS.att.of.cons.ench.gap:item=dps/raid,...:item=p,...;Name2:...   (sorted, so the same sims are the
--- same text and the same check number on every PC)
function SM.Encode(d)
    local names = {}
    for name in pairs(d.raiders) do if okName(name) then names[#names + 1] = name end end
    table.sort(names)
    local out = {}
    for _, name in ipairs(names) do
        local r = d.raiders[name]
        local at = r.attend or {}
        local items, has = {}, {}
        for id, g in pairs(r.items or {}) do
            if tonumber(id) and type(g) == "table" then items[#items + 1] = ("%d=%d/%d"):format(id, int(g[1]), int(g[2])) end
        end
        for id, how in pairs(r.has or {}) do
            if tonumber(id) and HAS_CODE[how] then has[#has + 1] = ("%d=%s"):format(id, HAS_CODE[how]) end
        end
        table.sort(items)
        table.sort(has)
        out[#out + 1] = ("%s:%s.%d.%d.%s.%d.%s:%s:%s"):format(name, tostring(r.class or "?"):gsub("[^%u]", ""),
            int(at[1]), int(at[2]), CONS_CODE[r.cons] or "n", int(r.ench), GAP_CODE[r.gap] or "n",
            table.concat(items, ","), table.concat(has, ","))
    end
    local from = okName(d.from) and d.from or "?"
    -- CONSUME SHARES ride at the very end (10 Dec): "#U" + Name/flask/elixir/pot joined by "~". 1.4.0's decoder reads
    -- them as part of the last raider's pug field, whose pattern only takes "<id>=p|g" pairs - so it ignores them and
    -- still takes the copy (the suite runs 1.4.0's pattern over this text).
    local use = {}
    for _, name in ipairs(names) do
        local u = d.raiders[name].use
        if type(u) == "table" then
            local function pc(v) return math.max(0, math.min(100, int(v))) end
            use[#use + 1] = ("%s/%d/%d/%d"):format(name, pc(u.flask), pc(u.elixir), pc(u.pot))
        end
    end
    local tail = (#use > 0 and #out > 0) and ("#U" .. table.concat(use, "~")) or ""
    -- HEALERS ride just before the shares (22 Dec): "#H" + their names joined by "~". 1.4.0 reads them as part of the
    -- last raider's pug field and 1.5.0 the same (it splits #U off first), so both still take the copy - they just
    -- read the healers' numbers as DPS (the suite runs both patterns over this text).
    local heal = {}
    for _, name in ipairs(names) do
        if SM.IsHeal(d.raiders[name]) then heal[#heal + 1] = name end
    end
    local healTail = (#heal > 0) and ("#H" .. table.concat(heal, "~")) or ""
    return from .. "#" .. table.concat(out, ";") .. healTail .. tail
end

--- Back to the table, or nil for anything that does not read cleanly (one bad raider spoils the copy: a half-read
--- set of sims would rank the wrong people).
function SM.Decode(s, at)
    if type(s) ~= "string" then return nil end
    local from, body = s:match("^([^#]*)#(.*)$")
    if not from then return nil end
    local tail, healTail
    do
        local b, t = body:match("^(.-)#U(.*)$")
        if b then body, tail = b, t end
        b, t = body:match("^(.-)#H(.*)$")
        if b then body, healTail = b, t end
    end
    local d = { v = 1, at = tonumber(at), from = from, raiders = {} }
    local count = 0
    for entry in body:gmatch("[^;]+") do
        local name, class, a1, a2, c, e, g, items, has =
            entry:match("^([^:]+):(%u*)%.(%d+)%.(%d+)%.([fen])%.(%d+)%.([lmsn]):([^:]*):([^:]*)$")
        if not name or not okName(name) then return nil end
        local r = { class = class ~= "" and class or nil, attend = { tonumber(a1), tonumber(a2) }, cons = CONS_OF[c],
                    ench = tonumber(e), gap = GAP_OF[g], items = {}, has = {} }
        if r.attend[1] > 99 or r.attend[2] > 99 or r.ench > 20 then return nil end
        for id, dps, raid in items:gmatch("(%d+)=(%d+)/(%d+)") do
            dps, raid = tonumber(dps), tonumber(raid)
            if dps > 9999 or raid > 99999 then return nil end
            r.items[tonumber(id)] = { dps, raid }
        end
        for id, how in has:gmatch("(%d+)=([pg])") do r.has[tonumber(id)] = HAS_OF[how] end
        d.raiders[name] = r
        count = count + 1
        if count > 80 then return nil end
    end
    for entry in (tail or ""):gmatch("[^~]+") do
        local name, f, e, p = entry:match("^([^/]+)/(%d+)/(%d+)/(%d+)$")
        local r = name and d.raiders[name]
        if not r then return nil end
        f, e, p = tonumber(f), tonumber(e), tonumber(p)
        if f > 100 or e > 100 or p > 100 then return nil end
        r.use = { flask = f, elixir = e, pot = p }
    end
    for name in (healTail or ""):gmatch("[^~]+") do
        local r = d.raiders[name]
        if not r then return nil end
        r.score = "heal"
    end
    return d
end

--- A check number over the text (the same one on every PC).
function SM.Check(text) return SM.Hash(text) % 1000000 end

local function X() return ns.X end
local function Now() return GetTime and GetTime() or 0 end
local function After(t, fn) if C_Timer and C_Timer.After then C_Timer.After(t, fn) end end
local function Fighting() return InCombatLockdown and InCombatLockdown() and true or false end

--- The line an officer adds to its HAVE lines, or "" with nothing to offer.
function SM.HaveLine()
    local d = SM.Data()
    if not d then return "" end
    return ("%d.%d"):format(int(d.at), SM.Check(SM.Encode(d)))
end

--- One part at a time: out of a fight, Share's queue empty, SM.PUMP_GAP apart. Stops by itself when nothing is left.
function SM.Pump()
    if SM._armed or #SM.out == 0 then return end
    SM._armed = true
    After(SM.PUMP_GAP, function()
        SM._armed = false
        local x, lib = X(), _G.LibBiSComm
        if not (x and lib) then wipe(SM.out) return end
        if not Fighting() and #x.out == 0 then
            local m = table.remove(SM.out, 1)
            lib:SendTo("GUILD", x.MOD, unpack(m))
        end
        SM.Pump()
    end)
end

--- Send our sims: every part queued at once, so nothing of ours goes between them. False when too big to share.
function SM.SendSims()
    local d = SM.Data()
    if not d then return false end
    local text = SM.Encode(d)
    local chunk = X().CHUNK
    local n = math.max(1, math.ceil(#text / chunk))
    if n > SM.MAX_PARTS then
        if not SM._toldBig then ns.Print("the sims are too big to share (%d parts) - only you have them.", n) end
        SM._toldBig = true
        return false
    end
    local at, check = int(d.at), SM.Check(text)
    for i = 1, n do SM.out[#SM.out + 1] = { "SIMS", at, check, i, n, text:sub((i - 1) * chunk + 1, i * chunk) } end
    SM.Pump()
    return true
end

local H = ns.X and ns.X.handlers
if H then
    H.SHAVE = function(sender, line)
        local x = X()
        if not x.IsOfficer(sender) or type(line) ~= "string" then return end
        local at = tonumber(line:match("^(%d+)%.%d+$"))
        if not at then return end
        local d = SM.Data()
        if d and int(d.at) >= at then return end
        if SM._asked and SM._asked.at == at and Now() - SM._asked.t < 90 then return end
        SM._asked = { at = at, t = Now() }
        After(2 + math.random() * 4, function() x.Send("SWANT", at) end)
    end
    H.SWANT = function(sender, at)
        local x = X()
        at = tonumber(at)
        if not at then return end
        SM._asked = { at = at, t = Now() }              -- somebody asked: the answer goes to all
        local d = SM.Data()
        if not d or int(d.at) ~= at or not x.IsOfficer(x.Me()) then return end
        if SM._answering then return end
        SM._answering = true
        local asked = Now()
        After(1 + math.random() * 3, function()
            SM._answering = false
            if (SM._started or -1) >= asked then return end    -- another officer is already on it
            SM.SendSims()
        end)
    end
    SM.inbox = {}
    H.SIMS = function(sender, at, check, i, n, part)
        local x = X()
        at, check, i, n = tonumber(at), tonumber(check), tonumber(i), tonumber(n)
        if not (at and check and i and n and i >= 1 and i <= n and n <= SM.MAX_PARTS) or type(part) ~= "string" then return end
        if not x.IsOfficer(sender) then return end
        if i == 1 then SM._started = Now() end
        local key = sender .. "|" .. at .. "|" .. check
        local buf = SM.inbox[key]
        if not buf or buf.n ~= n then buf = { n = n, got = 0, parts = {} } SM.inbox[key] = buf end
        if not buf.parts[i] then buf.got = buf.got + 1 end
        buf.parts[i] = part
        if buf.got < n then return end
        SM.inbox[key] = nil
        local text = table.concat(buf.parts)
        if SM.Check(text) ~= check then return end
        local d, b = SM.Decode(text, at), Book()
        if not (d and b) then return end
        local have = b.sims
        if SM.Valid(have) and int(have.at) >= at then return end
        b.sims = d
        if K.page == "sims" and K.frame and plain(K.frame:IsShown()) then K.Paint() end
    end
end

--------------------------------------------------------------------
-- the tooltip: only while the page shows
--------------------------------------------------------------------

--- Is the SIMS page what the terminal shows right now?
function SM.Showing()
    if not SM.On() or K.page ~= "sims" then return false end
    local f = K.frame
    return f and plain(f:IsShown()) and true or false
end

--- The lines added to an item's tooltip (also what the suite reads). nil when the item is not gear.
function SM.TipLines(item, all)
    if not SM.IsGear(item) then return nil end
    local rows, source, _, topRaid = SM.Rank(item)
    local out = { { "BiS SIMS  -  THIS RAID" .. (source == "test" and "  (test numbers)" or ""), nil, "gold" } }
    local n, pugs = 0, {}
    for _, r in ipairs(rows) do
        if r.has then
            pugs[#pugs + 1] = r.name .. (r.has == "pug" and " (pug)" or "")
        elseif r.score and (all or n < SM.TIP_ROWS) then
            n = n + 1
            local at = r.r.attend or {}
            local low = (tonumber(at[2]) or 0) > 0 and (tonumber(at[1]) or 0) / at[2] < SM.LOW_ATTEND
            local why = low and ("%d/%d nights%s"):format(at[1] or 0, at[2] or 0, r.r.cons == "none" and ", no consumes" or "")
            out[#out + 1] = { ("%d. %s"):format(n, r.name), why and (r.score .. "  -  " .. why)
                or ("%d  -  +%d %s"):format(r.score, r.gain, SM.Unit(r.r)), why and "warn" or "ink" }
        end
    end
    if topRaid then out[#out + 1] = { ("Most raid DPS: %s +%d"):format(topRaid.name, topRaid.raid), nil, "accent" } end
    local foot = all and "" or "Hold Shift for every raider"
    if #pugs > 0 then foot = foot .. (foot ~= "" and "  -  " or "") .. table.concat(pugs, ", ") .. " already has it" end
    if foot ~= "" then out[#out + 1] = { foot, nil, "muted" } end
    return out
end

--- An item tooltip just filled in: when the page shows and it is gear, that item becomes the page's and the lines go on.
--- Only the two tooltips a person reads: the mouse-over one and a clicked chat link. 7 Dec live, twice: the "Equipped"
--- boxes (ShoppingTooltip1/2) took the page from a bag trinket, then an addon's hidden gear-reading tooltip flashed the
--- worn necklace onto it. Any other tooltip - compare boxes, scanners - gets no lines and never takes the page.
SM.TIPS = { GameTooltip = true, ItemRefTooltip = true }
function SM.IsReadTip(tip)
    local name = tip and tip.GetName and tip:GetName()
    return type(name) == "string" and SM.TIPS[name] == true
end

function SM.OnItemTip(tip, item)
    if not SM.Showing() or not SM.IsReadTip(tip) then return false end
    item = plain(item)
    if type(item) ~= "number" then return false end
    local lines = SM.TipLines(item, IsShiftKeyDown and IsShiftKeyDown() or false)
    if not lines then return false end
    local rgb = K.ui.rgb
    tip:AddLine(" ")
    for _, l in ipairs(lines) do
        local r, g, b = rgb(l[3] or "ink")
        if l[2] then tip:AddDoubleLine(l[1], l[2], r, g, b, r, g, b) else tip:AddLine(l[1], r, g, b) end
    end
    if tip.Show then tip:Show() end
    if SM.item ~= item then
        SM.item = item
        K.Paint()
    end
    return true
end

--- Hooked once, at login: the client's tooltip data post-call where it has one (Forever does - EllesmereUI and Gargul
--- use it), else the old OnTooltipSetItem script. Everything after the first line is gated by SM.Showing().
function SM.Hook()
    if SM.hooked then return SM.hooked end
    local TDP, E = _G.TooltipDataProcessor, _G.Enum
    if TDP and TDP.AddTooltipPostCall and E and E.TooltipDataType and E.TooltipDataType.Item then
        TDP.AddTooltipPostCall(E.TooltipDataType.Item, function(tip, data)
            if not SM.Showing() or not data then return end
            SM.OnItemTip(tip, data.id)
        end)
        SM.hooked = "post call"
    elseif _G.GameTooltip and _G.GameTooltip.HookScript then
        _G.GameTooltip:HookScript("OnTooltipSetItem", function(tip)
            if not SM.Showing() or not tip.GetItem then return end
            local _, link = tip:GetItem()
            link = plain(link)
            local id = type(link) == "string" and tonumber(link:match("item:(%d+)"))
            if id then SM.OnItemTip(tip, id) end
        end)
        SM.hooked = "script"
    end
    return SM.hooked
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function() SM.Hook() end)
