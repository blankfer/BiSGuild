--[[
  BiSGuild :: Core/BisCheck.lua - is it really BiS? (22 Dec 2026)

  Arn, 22 Dec, on loot night: "sometimes they select bis when its not bis, we need at a glace either in the tool tip yes
  this is bis or no this is not bis. the hard one is where an item is bis for like 4 people thats where the bis guild need
  to see who it is really bis for and then all the other magic attendance consuming parses etc". He picked sketch 3:

    the marks   a YES / NO / ? chip on every "BiS" answer in RCLootCouncil's list, all on one line down the column
    the hover   the first lines of our box, no Shift: "BiS for Ann Blade" or "NOT BiS for Max Axe", and why
    the strip   two or more BiS answers that are TRUE: those raiders ranked over RCLC's window, the rest named under it

  TWO WITNESSES, and either can say yes:
    Wowhead     the item is ranked BiS in the guide of a spec this raider plays (Data/WowheadBiS.lua). Specs come from
                their Armory talents (both, when they have dual spec), narrowed by RCLC's role; without a card, the role.
    the sims    of every raid item simmed on this raider, it is the best for its slot (the best two for rings, trinkets
                and a dual wielder's one-handers).
  NO needs a witness who KNOWS: a guide that has raid items in it (some had none for weeks after the raids opened), or
  sims for this raider that cover this item. Nobody knows = "?", never a guess.

  A TIER TOKEN is checked as the raider's own class pieces for its slot (BC.TIER).

  How it sits on RCLC (3.26.x): a post-hook on the module's Update finds its table, a post-hook on that table's Refresh
  (its rows were just redrawn) queues ONE repaint for the next frame. Our chips are our own regions on its response
  cells; its texts, sorting and scripts are untouched. Nothing is sent, and it never awards or votes.
]]
local _, ns = ...
local CN = ns.Council

local BC = {}
ns.BisCheck = BC

BC.RAID_LO, BC.RAID_HI = 278200, 279600   -- Forever's Phase 1 raid drops; a guide with fewer than RAID_MIN of them...
BC.RAID_MIN = 5                           -- ...was written before the raids and cannot say NO
BC.CHIP_W, BC.CHIP_H = 30, 14
BC.ROWS = 6
BC.WORD = { yes = "YES", no = "NO", ["?"] = "?" }
BC.COLOUR = { yes = "good", no = "warn", ["?"] = "muted" }

-- Phase 1 tier (Wowhead's Forever item sets, 17 Dec): every set piece of a class; the slot is the client's own word
BC.TIER = {
    WARRIOR = { 280899, 280900, 280901, 280902, 280903, 280904, 280905, 280906, 280907, 280908, 280909, 280910 },
    PALADIN = { 280925, 280926, 280927, 280928, 280929, 280930, 280931, 280932, 280933, 280934, 280935, 280936,
                280937, 280938, 280939, 280940, 280941, 280942 },
    HUNTER = { 280893, 280894, 280895, 280896, 280897, 280898 },
    ROGUE = { 280872, 280875, 280876, 280877, 280878, 280879 },
    PRIEST = { 280912, 280913, 280914, 280915, 280917, 280918, 280919, 280920, 280921, 280922, 280923, 280924 },
    SHAMAN = { 280944, 280945, 280947, 280949, 280950, 280951, 280952, 280953, 280954, 280955, 280956, 280957,
               280958, 280959, 280960, 280961, 280962, 280963 },
    MAGE = { 280450, 280451, 280452, 280453, 280454, 280455 },
    WARLOCK = { 280882, 280883, 280886, 280887, 280888, 280889 },
    DRUID = { 280965, 280967, 280971, 280974, 280976, 280977, 280986, 280987, 280988, 280989, 280990, 280991,
              280992, 280993, 280994, 280995, 280996, 280997, 280998, 280999, 281000, 281001, 281002, 281003 },
}
-- the 18 Phase 1 tokens (Wowhead, 22 Dec) and the slot each pays out; by id, so any client language works
BC.TOKEN = {}
for slot, first in pairs({ CHEST = 279024, SHOULDER = 279028, HEAD = 279031, HAND = 279034, LEGS = 279037, FEET = 279040 }) do
    for i = 0, 2 do BC.TOKEN[first + i] = slot end
end
local DUAL = { ROGUE = true, WARRIOR = true, SHAMAN = true, HUNTER = true }

local function plain(v)
    if v == nil then return nil end
    if issecretvalue then
        local ok, secret = pcall(issecretvalue, v)
        if not ok or secret then return nil end
    end
    return v
end

-- the guild's numbers; one repaint asks once and holds them (each Data() is a question about the guild)
local function Sims() if BC._pass then return BC._pass.sims end return ns.Sims and ns.Sims.Data() end
local function Raids() if BC._pass then return BC._pass.raids end return ns.Raids and ns.Raids.Data() end

local function Short(n) return type(n) == "string" and n ~= "" and (n:match("^(.-)%-") or n) or nil end

--------------------------------------------------------------------
-- the answer
--------------------------------------------------------------------

--- Did they press BiS? By the words on the council's own button (they are the master looter's to name), an awarded
--- raider by what they had pressed.
function BC.SaidBiS(A, entry, c)
    if type(c) ~= "table" then return false end
    local r = c.response
    if r == "AWARDED" then r = c.real_response end
    if type(r) ~= "number" or type(A.GetResponse) ~= "function" then return false end
    local ok, resp = pcall(A.GetResponse, A, entry.typeCode or entry.equipLoc, r)
    local text = ok and type(resp) == "table" and plain(resp.text)
    if type(text) ~= "string" then return false end
    text = text:lower()
    return text:find("^%s*bis%f[%W]") ~= nil or text:find("best in slot", 1, true) ~= nil
end

--------------------------------------------------------------------
-- the item: its slot, and what a token turns into
--------------------------------------------------------------------

BC._slot = {}
--- The client's slot word, folded (a robe is a chest, a main hand a one-hander), or nil for no gear / not known yet.
function BC.Slot(item)
    local s = BC._slot[item]
    if s then return s end
    local get = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not get then return nil end
    local ok, _, _, _, loc = pcall(get, item)
    loc = ok and plain(loc) or nil
    if type(loc) ~= "string" or loc == "" or loc == "INVTYPE_NON_EQUIP_IGNORE" then return nil end
    s = loc:gsub("^INVTYPE_", "")
    if s == "ROBE" then s = "CHEST" elseif s == "WEAPONMAINHAND" then s = "WEAPON"
    elseif s == "SHIELD" or s == "HOLDABLE" then s = "WEAPONOFFHAND" elseif s == "RANGEDRIGHT" then s = "RANGED" end
    BC._slot[item] = s
    return s
end

--- The items to look up for this class: the item itself, or for a tier token the class's pieces of its slot.
function BC.Items(item, class)
    local slot = BC.TOKEN[item]
    if not slot then return { item } end
    local out = {}
    for _, id in ipairs(class and BC.TIER[class] or {}) do
        if BC.Slot(id) == slot then out[#out + 1] = id end
    end
    return out, true
end

--------------------------------------------------------------------
-- the raider: class and specs
--------------------------------------------------------------------

local function SpecKey(name)      -- the Armory's tree name -> the guide's word
    if type(name) ~= "string" then return nil end
    return (name:lower():gsub(" combat$", ""):gsub(" magic$", ""):gsub(" ", "-"))
end
local function SpecWord(key) return (key:gsub("%-", " "):gsub("^%l", string.upper)) end

function BC.Card(name)
    local d = Raids()
    local a = d and type(d.armory) == "table" and d.armory[name]
    return type(a) == "table" and a or nil
end

--- Every spec to ask a guide about. Talents first; RCLC's role picks between two. A role none of their talents play
--- (the Armory lags a respec, RCLC's role can be wrong) adds that role's specs: a wrong NO costs more than one more look.
function BC.Specs(name, class, role)
    local W = type(ns.WowheadBiS) == "table" and ns.WowheadBiS[class] or nil
    if not W then return {} end
    local mine, card = {}, BC.Card(name)
    if card then
        local function add(k) if k and W[k] then mine[k] = true end end
        add(SpecKey(card.spec))
        local top
        for _, t in ipairs(type(card.talents2) == "table" and card.talents2 or {}) do
            if type(t) == "table" and tonumber(t.pts) and (not top or t.pts > top.pts) then top = t end
        end
        add(top and SpecKey(top.name))
    end
    local known = type(role) == "string" and role ~= "" and role ~= "NONE"
    local fit = {}
    for k in pairs(mine) do if known and W[k].role:find(role, 1, true) then fit[k] = true end end
    local use = next(fit) and fit or mine
    if not next(fit) and (known or not next(mine)) then
        for k, sp in pairs(W) do if not known or sp.role:find(role, 1, true) then use[k] = true end end
    end
    local out = {}
    for k in pairs(use) do out[#out + 1] = k end
    table.sort(out)
    return out
end

BC._knows = setmetatable({}, { __mode = "k" })
--- Does this guide have the raids in it at all?
function BC.GuideKnows(spec)
    local v = BC._knows[spec]
    if v == nil then
        local n = 0
        for id in pairs(spec.items) do if id >= BC.RAID_LO and id <= BC.RAID_HI then n = n + 1 end end
        v = n >= BC.RAID_MIN
        BC._knows[spec] = v
    end
    return v
end

--------------------------------------------------------------------
-- the verdict
--------------------------------------------------------------------

local function ItemName(id)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local ok, name = pcall(get or error, id)
    name = ok and plain(name) or nil
    return type(name) == "string" and name or ("item " .. id)
end

--- What the sims say: "yes" / "no" / nil (cannot say), and the words.
local function AskSims(name, class, items)
    local d = Sims()
    if not d then return nil, "no sims yet" end
    local r = d.raiders[name]
    if type(r) ~= "table" or not next(r.items or {}) then return nil, "not simmed" end
    local gain, mine = nil, nil
    for _, id in ipairs(items) do
        local g = r.items[id] and tonumber(r.items[id][1])
        if g and (not gain or g > gain) then gain, mine = g, id end
    end
    if not gain or gain <= 0 then
        -- the file only lists items that help: "no gain" is known when the sims had this item for somebody else
        for _, o in pairs(d.raiders) do
            for _, id in ipairs(items) do
                if o.items and o.items[id] then return "no", "no gain over what they wear" end
            end
        end
        return nil, "this item was not simmed"
    end
    local unit, slot = ns.Sims.Unit(r), BC.Slot(mine)
    if not slot then return nil, ("+%d %s"):format(gain, unit) end
    local above, bestId, best = 0, nil, gain
    for id, g in pairs(r.items) do
        g = tonumber(g[1]) or 0
        if g > gain and BC.Slot(id) == slot then
            above = above + 1
            if g > best then best, bestId = g, id end
        end
    end
    local two = slot == "FINGER" or slot == "TRINKET" or (slot == "WEAPON" and DUAL[class])
    if above < (two and 2 or 1) then
        return "yes", ("+%d %s, %s for this slot"):format(gain, unit, above == 0 and "their best" or "their 2nd best")
    end
    return "no", ("+%d %s, #%d for this slot - best is %s (+%d)"):format(gain, unit, above + 1, ItemName(bestId), best)
end

--- What the guides say.
local function AskGuides(name, class, role, items)
    local W = type(ns.WowheadBiS) == "table" and ns.WowheadBiS[class]
    local specs = BC.Specs(name, class, role)
    if not W or #specs == 0 then return nil, "no guide for this class" end
    local yes, less, not_, old = {}, {}, {}, {}
    for _, k in ipairs(specs) do
        local rank
        for _, id in ipairs(items) do
            local v = W[k].items[id]
            if v and (not rank or v < rank) then rank = v end
        end
        if rank == 1 then yes[#yes + 1] = SpecWord(k)
        elseif rank then less[#less + 1] = CN.WH_WORD[rank] .. " for " .. SpecWord(k)
        elseif BC.GuideKnows(W[k]) then not_[#not_ + 1] = SpecWord(k)
        else old[#old + 1] = SpecWord(k) end
    end
    if #yes > 0 then return "yes", "BiS for " .. table.concat(yes, ", ") end
    if #old > 0 then return nil, ("the %s guide has no raid items yet"):format(table.concat(old, ", ")) end
    if #less > 0 then return "no", table.concat(less, ", ") .. ", not BiS" end
    return "no", "not on the " .. table.concat(not_, ", ") .. " list"
end

--- Is it BiS for them? { v = "yes" | "no" | "?", guide, guideSays, sims, simsSay }. Kept until the item or the numbers
--- change: RCLC redraws its list on every vote.
function BC.Verdict(name, item, c)
    local role = type(c) == "table" and c.role or nil
    local class = type(c) == "table" and type(c.class) == "string" and c.class:upper() or nil
    local sims, raids = Sims(), Raids()
    if BC._item ~= item or BC._sims ~= sims or BC._raids ~= raids or BC._wh ~= ns.WowheadBiS then
        BC._item, BC._sims, BC._raids, BC._wh, BC._kept = item, sims, raids, ns.WowheadBiS, {}
    end
    local key = name .. "|" .. tostring(class) .. "|" .. tostring(role)
    local out = BC._kept[key]
    if out then return out end
    out = {}
    local items, token = BC.Items(item, class)
    if #items == 0 then
        out.v, out.guideSays, out.simsSay = "?", token and "which tier piece this turns into is not known" or "-", "-"
        return out                                        -- not kept: the client may not have had the pieces yet
    end
    out.guide, out.guideSays = AskGuides(name, class, role, items)
    out.sims, out.simsSay = AskSims(name, class, items)
    out.v = (out.guide == "yes" or out.sims == "yes") and "yes" or ((out.guide == "no" or out.sims == "no") and "no" or "?")
    BC._kept[key] = out
    return out
end

--- The box's first lines for a raider who is asking.
function BC.Lines(name, item, c)
    local v = BC.Verdict(name, item, c)
    local head = (v.v == "yes" and "BiS for %s") or (v.v == "no" and "NOT BiS for %s") or "BiS for %s? Can't tell"
    local function col(x) return x == "yes" and "good" or (x == "no" and "warn" or "muted") end
    return { { head:format(name), nil, BC.COLOUR[v.v] },
             { "Wowhead", v.guideSays, col(v.guide) },
             { "Sims", v.simsSay, col(v.sims) } }
end

--------------------------------------------------------------------
-- who it is really BiS for
--------------------------------------------------------------------

--- { true claims ranked best first }, { names it is not BiS for }, { names nobody can tell }. The scores are the Shift
--- box's own (CN.Scored), so the two never disagree.
function BC.Contest(A, item, entry)
    local rows, wrong, unsure = {}, {}, {}
    local scored
    for cname, c in pairs(type(entry.candidates) == "table" and entry.candidates or {}) do
        local n = Short(cname)
        if n and BC.SaidBiS(A, entry, c) then
            local v = BC.Verdict(n, item, c).v
            if v == "yes" then
                scored = scored or CN.Scored(item, entry)
                rows[#rows + 1] = { name = n, class = c.class, row = scored[n] }
            elseif v == "no" then wrong[#wrong + 1] = n
            else unsure[#unsure + 1] = n end
        end
    end
    local function score(r) return r.row and r.row.score or -1 end
    table.sort(rows, function(a, b) if score(a) ~= score(b) then return score(a) > score(b) end return a.name < b.name end)
    table.sort(wrong)
    table.sort(unsure)
    return rows, wrong, unsure
end

--- "8/8 nights, flask, parse 88"
function BC.Why(row)
    if not row then return "no numbers yet" end
    if row.has then return "already has it" end
    local r, bits = row.r, {}
    local at = r.attend or {}
    if (tonumber(at[2]) or 0) > 0 then bits[#bits + 1] = ("%d/%d nights"):format(at[1] or 0, at[2]) end
    bits[#bits + 1] = r.cons == "flask" and "flask" or (r.cons == "elixir" and "elixirs" or "no consumes")
    if row.parse then bits[#bits + 1] = ("parse %d"):format(math.floor(row.parse + 0.5)) end
    if row.gain then bits[#bits + 1] = ("+%d %s"):format(row.gain, ns.Sims.Unit(r)) end
    return table.concat(bits, ", ")
end

--------------------------------------------------------------------
-- drawing: the chips and the strip
--------------------------------------------------------------------

BC.chips = setmetatable({}, { __mode = "k" })

local function Chip(cell)
    local ch = BC.chips[cell]
    if ch then return ch end
    ch = {}
    ch.box = cell:CreateTexture(nil, "ARTWORK")
    ch.box:SetSize(BC.CHIP_W, BC.CHIP_H)
    ch.box:SetPoint("RIGHT", cell, "RIGHT", -8, 0)
    ch.word = ns.K.ui.Text(cell, 11, "bg", "CENTER")
    ch.word:SetPoint("CENTER", ch.box, "CENTER", 0, 0)
    BC.chips[cell] = ch
    return ch
end

local function SetChip(cell, v)
    local ch = BC.chips[cell]
    if not v then
        if ch and ch.v then ch.v = nil ch.box:Hide() ch.word:Hide() end
        return
    end
    ch = ch or Chip(cell)
    if ch.v == v then return end
    ch.v = v
    ns.K.ui.Fill(ch.box, BC.COLOUR[v], 1)
    ch.word:SetText(BC.WORD[v])
    ch.box:Show()
    ch.word:Show()
end

function BC.PaintChips(A, vf, item, entry, on)
    local st = vf.frame and vf.frame.st
    if not (st and type(st.rows) == "table" and type(st.cols) == "table") then return end
    local col
    for i, c in ipairs(st.cols) do if c.colName == "response" then col = i end end
    if not col then return end
    for i, row in ipairs(st.rows) do
        local cell = row.cols and row.cols[col]
        if cell then
            local v
            local real = on and st.filtered and st.filtered[i + (st.offset or 0)]
            local cname = real and st.data and st.data[real] and st.data[real].name
            local c = cname and entry.candidates and entry.candidates[cname]
            if c and BC.SaidBiS(A, entry, c) then v = BC.Verdict(Short(cname), item, c).v end
            SetChip(cell, v)
        end
    end
end

function BC.Strip(f)
    local s = BC.strip
    if s and s.over == f then return s end
    if s then s:Hide() end
    local ui = ns.K.ui
    s = CreateFrame("Frame", nil, f)
    s.over = f
    s:SetClampedToScreen(true)
    s:EnableMouse(false)
    s.w = 560
    s:SetWidth(s.w)
    s.edge = s:CreateTexture(nil, "BACKGROUND")
    s.edge:SetAllPoints()
    ui.Fill(s.edge, "edge", 1)
    s.bg = s:CreateTexture(nil, "BORDER")
    s.bg:SetPoint("TOPLEFT", 1, -1)
    s.bg:SetPoint("BOTTOMRIGHT", -1, 1)
    ui.Fill(s.bg, "bg", 0.97)
    s.title = ui.Text(s, 12, "gold")
    s.title:SetPoint("TOPLEFT", 10, -7)
    s.rows = {}
    for i = 1, BC.ROWS do
        local y, r = -10 - i * 17, {}
        r.n = ui.Text(s, 13, "gold", "RIGHT")
        r.n:SetPoint("TOPLEFT", 8, y) r.n:SetWidth(16)
        r.name = ui.Text(s, 13, "ink")
        r.name:SetPoint("TOPLEFT", 32, y) r.name:SetWidth(150)
        r.score = ui.Text(s, 13, "good", "RIGHT")
        r.score:SetPoint("TOPLEFT", 184, y) r.score:SetWidth(30)
        r.why = ui.Text(s, 12, "ink2")
        r.why:SetPoint("TOPLEFT", 224, y) r.why:SetWidth(s.w - 232)
        s.rows[i] = r
    end
    s.foot = ui.Text(s, 11, "muted")
    s.foot:SetWidth(s.w - 20)
    s:Hide()
    BC.strip = s
    return s
end

--- Over RCLC's window; under it when the window sits too high.
local function PlaceStrip(s, f, h)
    s:ClearAllPoints()
    local top, screen = plain(f:GetTop()), plain(UIParent:GetHeight())
    local k = plain(f:GetEffectiveScale())
    local u = plain(UIParent:GetEffectiveScale())
    if top and screen and k and u and (top + 16 + h) * k > screen * u then
        s:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -6)
    else
        s:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, 16)
    end
end

function BC.PaintStrip(A, vf, item, entry, on)
    local f = vf.frame
    local rows, wrong, unsure = {}, nil, nil
    if on and not entry.awarded then rows, wrong, unsure = BC.Contest(A, item, entry) end
    if #rows < 2 then
        if BC.strip then BC.strip:Hide() end
        return
    end
    local s = BC.Strip(f)
    s.title:SetText(("REALLY BiS FOR %d  -  STRONGEST CASE FIRST"):format(#rows))
    local colours = _G.RAID_CLASS_COLORS
    local shown = math.min(#rows, BC.ROWS)
    for i, r in ipairs(s.rows) do
        local e = i <= shown and rows[i] or nil
        r.n:SetText(e and i or "")
        r.name:SetText(e and e.name or "")
        r.score:SetText(e and (e.row and e.row.score or "-") or "")
        r.why:SetText(e and BC.Why(e.row) or "")
        local cc = e and colours and type(e.class) == "string" and colours[e.class:upper()]
        if cc then r.name:SetTextColor(cc.r, cc.g, cc.b) else r.name:SetTextColor(ns.K.ui.rgb("ink")) end
    end
    local bits = {}
    if #rows > shown then bits[#bits + 1] = ("+%d more"):format(#rows - shown) end
    if #wrong > 0 then bits[#bits + 1] = "said BiS but it is not: " .. table.concat(wrong, ", ") end
    if #unsure > 0 then bits[#bits + 1] = "can't tell: " .. table.concat(unsure, ", ") end
    s.foot:SetText(#bits > 0 and table.concat(bits, "  -  ") or "the council decides")
    s.foot:ClearAllPoints()
    s.foot:SetPoint("TOPLEFT", 10, -(14 + (shown + 1) * 17))
    local h = 14 + (shown + 1) * 17 + 20
    s:SetHeight(h)
    PlaceStrip(s, f, h)
    s:Show()
end

--- Chips and strip from what is true now. Off, not on the council, or no item: all of it goes.
function BC.Paint()
    BC._queued, BC._pass = false, nil
    local A, vf = CN.RC()
    if not (vf and vf.frame) or not plain(vf.frame:IsShown()) then return end
    local item, entry = CN.Session(vf)
    local on = item ~= nil and CN.On() and CN.Allowed(A)
    if on then BC._pass = { sims = Sims(), raids = Raids() } end
    BC.PaintChips(A, vf, item, entry, on)
    BC.PaintStrip(A, vf, item, entry, on)
    BC._pass = nil
end

function BC.Queue()
    if BC._queued then return end
    BC._queued = true
    if C_Timer and C_Timer.After then C_Timer.After(0, BC.Paint) else BC.Paint() end
end

BC._tables = setmetatable({}, { __mode = "k" })
--- RCLC makes a new table when its columns change, so its Update is where we look for one we do not know.
function BC.Hook(vf)
    if BC.hooked or type(vf.Update) ~= "function" then return BC.hooked == true end
    BC.hooked = true
    hooksecurefunc(vf, "Update", function()
        local st = vf.frame and vf.frame.st
        if type(st) ~= "table" or BC._tables[st] or type(st.Refresh) ~= "function" then return end
        BC._tables[st] = true
        hooksecurefunc(st, "Refresh", BC.Queue)
        BC.Queue()
    end)
    return true
end
