--[[
  BiSGuild :: Core/Council.lua - the Shift box on RCLootCouncil's voting frame (10 Dec 2026).

  Arn, 10 Dec (the guild runs RCLootCouncil now): hold Shift over a candidate in RCLC's Voting Frame and see our "best
  candidate" breakdown for that raider - sim gain for the item, attendance, consumes, enchants, gear gap. It explains, it
  never picks; the council decides. His picks: look C (plain lines, like the SIMS item tooltip), each officer's own
  consume steppers, council only, its own switch - on for officers, off for everyone else until switched.

  HOW IT READS RCLC (3.26.2, read off disk): RCLC shows its "more info" box on row hover by calling the module's
  `RCVotingFrame:UpdateMoreInfo(realrow, data)` (and with no arguments when the mouse leaves). We add ONE post-hook to
  that method with hooksecurefunc - RCLC's own code runs first and unchanged, nothing of theirs is replaced, and the
  voting frame is not a protected frame, so there is no taint to spread. The item is the session RCLC is showing
  (`GetLootTable()[GetCurrentSession()]`), the candidates are its own `candidates` table. Nothing is sent anywhere.

  Our box is our own tooltip (BiSGuildCouncilTip), placed under RCLC's more-info box (or beside the voting frame), so
  RCLC's own tooltips - Votes column, "x out of y have voted" - are never touched. Shift up, mouse off: it hides.
]]
local _, ns = ...

local CN = {}
ns.Council = CN

CN.TIP_NAME = "BiSGuildCouncilTip"

local function DB() return ns.DB() end
local function SM() return ns.Sims end

local function plain(v)
    if v == nil then return nil end
    if issecretvalue then
        local ok, secret = pcall(issecretvalue, v)
        if not ok or secret then return nil end
    end
    return v
end

local function Shift() return IsShiftKeyDown and plain(IsShiftKeyDown()) and true or false end

--- RCLC names, as its frame keeps them: Forever has no realms, but a "-realm" tail is taken off all the same.
local function Short(n)
    if type(n) ~= "string" or n == "" then return nil end
    return n:match("^(.-)%-") or n
end

--------------------------------------------------------------------
-- the switch: nil = on for officers (Arn: "own switch, on for officers")
--------------------------------------------------------------------

function CN.On()
    local v = DB().council
    if v ~= nil then return v == true end
    local x = ns.X
    if not (x and x.IsOfficer and x.Me) then return false end
    local ok, yes = pcall(x.IsOfficer, x.Me())
    return ok and yes and true or false
end

function CN.SetOn(on)
    DB().council = on and true or false
    if not on then CN.Hide() end
    ns.BisCheck.Queue()                             -- the YES / NO marks and the strip follow the same switch
    return CN.On()
end

--------------------------------------------------------------------
-- RCLC
--------------------------------------------------------------------

--- RCLC and its voting-frame module, or nil (not installed, or a version without the module).
function CN.RC()
    local A = rawget(_G, "RCLootCouncil")
    if type(A) ~= "table" or type(A.GetModule) ~= "function" then return nil end
    local ok, vf = pcall(A.GetModule, A, "RCVotingFrame", true)
    if not ok or type(vf) ~= "table" then return A, nil end
    return A, vf
end

--- Council only (Arn): RCLC's own flags - on the council, or the master looter.
function CN.Allowed(A) return type(A) == "table" and (A.isCouncil == true or A.isMasterLooter == true) end

--- The item RCLC is showing: its id and the session's table (candidates inside).
function CN.Session(vf)
    if type(vf.GetLootTable) ~= "function" or type(vf.GetCurrentSession) ~= "function" then return nil end
    local ok, lt = pcall(vf.GetLootTable, vf)
    local ok2, s = pcall(vf.GetCurrentSession, vf)
    local e = ok and ok2 and type(lt) == "table" and lt[s]
    if type(e) ~= "table" then return nil end
    local id = type(e.link) == "string" and tonumber(e.link:match("item:(%d+)"))
    return id, e
end

--- Asking for it: one of the council's buttons (a number), or already awarded. Pass, autopass, offline, waiting: no.
function CN.Asking(c) local r = type(c) == "table" and c.response return type(r) == "number" or r == "AWARDED" end

--------------------------------------------------------------------
-- the lines
--------------------------------------------------------------------

local function ConsText(r)
    local S = SM()
    local u, pots = S.Use(r)
    if not pots then return S.CONS_WORD[r.cons] or "none" end
    local bits = {}
    if u.flask > 0 then bits[#bits + 1] = ("flask %d%%"):format(u.flask) end
    if u.elixir > 0 then bits[#bits + 1] = ("elixirs %d%%"):format(u.elixir) end
    bits[#bits + 1] = ("pots %d%%"):format(u.pot)
    return table.concat(bits, ", ")
end

--- WOWHEAD'S LISTS (13 Dec 2026, Arn: "Feed the Shift box"): Data/WowheadBiS.lua (dev/wowhead_bis.py) has every
--- class/spec guide's items, 1 BiS .. 4 an option. The candidate's class and role are RCLC's own (candidate.class,
--- candidate.role); a role narrows the class's specs to those that play it. One line, every candidate - sims or not.
CN.WH_WORD = { "BiS", "Great", "Good", "Option" }
CN.WH_COLOUR = { "good", "gold", "ink", "muted" }
local function SpecWord(spec) return (spec:gsub("%-", " "):gsub("^%l", string.upper)) end

function CN.Wowhead(name, item, entry)
    local W = ns.WowheadBiS
    if type(W) ~= "table" or not item then return nil end
    local c
    for cname, cand in pairs(type(entry) == "table" and type(entry.candidates) == "table" and entry.candidates or {}) do
        if Short(cname) == name then c = cand end
    end
    local cls = type(c) == "table" and type(c.class) == "string" and c.class:upper() or nil
    if not cls and ns.K and ns.K.Member then
        local m = ns.K.Member(name)
        cls = m and type(m.class) == "string" and m.class:upper() or nil
    end
    local specs = cls and W[cls]
    if not specs then return nil end
    local role = type(c) == "table" and c.role
    local bits, bestR, names = {}, 9, {}
    for spec in pairs(specs) do names[#names + 1] = spec end
    table.sort(names)
    local looked = {}
    for _, spec in ipairs(names) do
        local sp = specs[spec]
        if not (type(role) == "string" and role ~= "NONE" and not sp.role:find(role, 1, true)) then
            looked[#looked + 1] = SpecWord(spec)
            local r = sp.items[item]
            if r then
                bits[#bits + 1] = ("%s %s"):format(CN.WH_WORD[r], SpecWord(spec))
                if r < bestR then bestR = r end
            end
        end
    end
    if #looked == 0 then return nil end
    if #bits == 0 then return { "Wowhead", "not on " .. table.concat(looked, "/") .. "'s list", "muted" } end
    return { "Wowhead", table.concat(bits, ", "), CN.WH_COLOUR[bestR] }
end

local function Grade(v) return v >= 0.75 and "good" or (v >= 0.4 and "gold" or "warn") end

--- Everyone asking who has numbers, and `also` (a hovered raider who passed): { [name] = row }, the list, and the best
--- gain of each kind. ONE place scores a loot session, so the Shift box and the BiS strip never disagree.
--- Healers are scored against healers and DPS against DPS (healing points run bigger than DPS - SM.Rank). A tier token
--- counts as the best of the class's own pieces for its slot (BC.Items).
function CN.Scored(item, entry, also)
    local S = SM()
    local d = S and S.Data()
    local by, list, best = {}, {}, { dps = 0, heal = 0 }
    if not d then return by, list, best end
    local raids = ns.Raids and ns.Raids.Data()
    for cname, c in pairs(type(entry.candidates) == "table" and entry.candidates or {}) do
        local n = Short(cname)
        local cr = n and d.raiders[n]
        if cr and (CN.Asking(c) or n == also) then
            local g
            for _, id in ipairs(ns.BisCheck.Items(item, type(c.class) == "string" and c.class:upper() or nil)) do
                local x = cr.items and cr.items[id]
                if x and (not g or (tonumber(x[1]) or 0) > (tonumber(g[1]) or 0)) then g = x end
            end
            local row = { name = n, r = cr, gain = g and tonumber(g[1]) or nil, raid = g and tonumber(g[2]) or nil,
                          has = cr.has and cr.has[item], asking = CN.Asking(c), kind = S.IsHeal(cr) and "heal" or "dps" }
            by[n] = row
            list[#list + 1] = row
            if row.gain and not row.has and row.gain > best[row.kind] then best[row.kind] = row.gain end
        end
    end
    for _, row in ipairs(list) do
        if not row.has then
            row.parse = raids and S.ParseOf(row.name, raids)
            row.score, row.parts = S.Score(row.r, row.gain or 0, best[row.kind], nil, row.parse)
        end
    end
    return by, list, best
end

--- The box for one candidate: { left, right or nil, colour } rows (also what the suite reads).
function CN.Lines(name, item, entry)
    local S = SM()
    local out = {}
    local d = S and S.Data()
    if not d then
        out[1] = { "BiS> " .. name, nil, "gold" }
        out[2] = { "no sims yet - the box's nightly numbers have not arrived", nil, "muted" }
        out[3] = CN.Wowhead(name, item, entry)
        return out
    end
    local r = d.raiders[name]
    if not r then
        out[1] = { "BiS> " .. name, nil, "gold" }
        out[2] = { "no sims for this raider", nil, "muted" }
        out[3] = CN.Wowhead(name, item, entry)
        return out
    end
    local by, list, best = CN.Scored(item, entry, name)
    local me = by[name]
    if not me then   -- not a candidate in this session at all (should not happen from a row): score against nobody
        me = { name = name, r = r, has = r.has and r.has[item], kind = S.IsHeal(r) and "heal" or "dps" }
        local g = r.items and r.items[item]
        me.gain = g and tonumber(g[1]) or nil
        me.raid = g and tonumber(g[2]) or nil
        me.score, me.parts = S.Score(r, me.gain or 0, math.max(best[me.kind], me.gain or 0), nil, S.ParseOf(name))
    end
    local ranked, top = {}, nil
    for _, row in ipairs(list) do
        if row.asking and row.score then
            ranked[#ranked + 1] = row
            if not top or row.score > top.score or (row.score == top.score and row.name < top.name) then top = row end
        end
    end
    table.sort(ranked, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.name < b.name end)
    local place
    for i, row in ipairs(ranked) do if row == me then place = i end end

    if me.has then
        out[#out + 1] = { ("BiS> %s - already has it%s"):format(name, me.has == "pug" and " (pug)" or ""), nil, "gold" }
        out[#out + 1] = { me.has == "pug" and "earned on their own - never counted against them" or "a guild award", nil, "muted" }
    else
        out[#out + 1] = { ("BiS> %s - score %d%s"):format(name, me.score,
            place and (" (#%d of %d)"):format(place, #ranked) or " (passed)"), nil, "gold" }
    end
    if me.gain then
        if me.kind == "heal" then
            out[#out + 1] = { "Healing gain", ("+%d healing (best healer +%d)"):format(me.gain, best.heal), "ink" }
        else
            out[#out + 1] = { "Sim gain", ("+%d DPS (best +%d)"):format(me.gain, best.dps), "ink" }
            if me.raid then out[#out + 1] = { "Raid DPS", ("+%d"):format(me.raid), "ink" } end
        end
    else
        out[#out + 1] = { "Sim gain", "not simmed for this item", "muted" }
    end
    local at = r.attend or {}
    local a1, a2 = tonumber(at[1]) or 0, tonumber(at[2]) or 0
    local low = a2 > 0 and a1 / a2 < S.LOW_ATTEND
    if a2 > 0 then
        out[#out + 1] = { "Attendance", ("%d of %d nights"):format(a1, a2), low and "warn" or "ink" }
    else   -- 10 Dec live: the box's first file had 0 of 0 for everyone - no nights yet is not a bad record
        out[#out + 1] = { "Attendance", "no nights on record yet", "muted" }
    end
    out[#out + 1] = { "Consumes", ConsText(r), Grade(S.ConsPart(r)) }
    local parse = S.ParseOf(name)
    if parse then out[#out + 1] = { "Parses", ("%d average"):format(math.floor(parse + 0.5)), Grade(parse / 100) } end
    local ench = tonumber(r.ench) or 0
    out[#out + 1] = { "Enchants", ench == 0 and "all" or ("%d missing"):format(ench), ench == 0 and "good" or "warn" }
    out[#out + 1] = { "Gear gap", tostring(r.gap or "?"), "ink" }
    out[#out + 1] = CN.Wowhead(name, item, entry)
    if top then
        out[#out + 1] = { " ", nil, "muted" }
        out[#out + 1] = { "Best candidate", top == me and "this raider" or ("%s %d"):format(top.name, top.score), "accent" }
    end
    local when = d.at and date and date("%d %b %H:%M", d.at) or "?"
    out[#out + 1] = { ("sims from %s - the council decides"):format(when), nil, "muted" }
    return out
end

--------------------------------------------------------------------
-- the box
--------------------------------------------------------------------

function CN.Tip()
    if CN.tip then return CN.tip end
    local tip = CreateFrame("GameTooltip", CN.TIP_NAME, UIParent, "GameTooltipTemplate")
    if tip.SetClampedToScreen then tip:SetClampedToScreen(true) end
    -- for CN.Why: what hid it, and how soon after it was drawn (13 Dec: every gate yes and still no box)
    tip:HookScript("OnHide", function()
        local d = CN.drawn
        if d and not d.hidden then
            d.hidden = (GetTime and GetTime() or 0) - d.at
            d.by = CN._hiding and "BiS Guild (Shift up or mouse off)" or "something else"
        end
    end)
    CN.tip = tip
    return tip
end

function CN.Hide()
    local tip = CN.tip
    if tip and plain(tip:IsShown()) then
        CN._hiding = true
        tip:Hide()
        CN._hiding = false
    end
end

--- Under RCLC's more-info box when it shows, else beside the voting frame.
function CN.Place(tip, vf)
    local f = vf.frame
    local info = f and f.moreInfo
    tip:SetOwner(f or UIParent, "ANCHOR_NONE")
    tip:ClearAllPoints()
    if info and plain(info:IsShown()) then
        tip:SetPoint("TOPLEFT", info, "BOTTOMLEFT", 0, -4)
    elseif f then
        tip:SetPoint("TOPLEFT", f, "TOPRIGHT", 4, 0)
    else
        tip:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
end

--- What the box says for the hovered raider: is it BiS for them and why (anyone asking, no Shift - 22 Dec), then with
--- Shift the whole breakdown. nil = nothing to say (they passed, Shift is up).
function CN.Box(name, item, entry, shift)
    local c
    for cname, cand in pairs(type(entry.candidates) == "table" and entry.candidates or {}) do
        if Short(cname) == name then c = cand end
    end
    local out = CN.Asking(c) and ns.BisCheck.Lines(name, item, c) or nil
    if not shift then
        if out then out[#out + 1] = { "Hold Shift for the full breakdown", nil, "muted" } end
        return out
    end
    if not out then return CN.Lines(name, item, entry) end
    out[#out + 1] = { " ", nil, "muted" }
    for _, l in ipairs(CN.Lines(name, item, entry)) do
        if l[1] ~= "Wowhead" then out[#out + 1] = l end       -- said above, for their own spec
    end
    return out
end

--- Show or hide, from what is true right now. Cheap when nothing is hovered (the common case).
function CN.Refresh()
    if not CN.hover then return CN.Hide() end
    if not CN.On() then return CN.Hide() end
    local A, vf = CN.RC()
    if not (vf and CN.Allowed(A)) then return CN.Hide() end
    if vf.frame and not plain(vf.frame:IsShown()) then return CN.Hide() end
    local item, entry = CN.Session(vf)
    if not item then return CN.Hide() end
    local lines = CN.Box(CN.hover, item, entry, Shift())
    if not lines then return CN.Hide() end
    local tip = CN.Tip()
    CN.Place(tip, vf)
    local rgb = ns.T.rgb
    for _, l in ipairs(lines) do
        local r, g, b = rgb(l[3] or "ink")
        if l[2] then tip:AddDoubleLine(l[1], l[2], 1, 1, 1, r, g, b) else tip:AddLine(l[1], r, g, b, true) end
    end
    tip:Show()
    CN.shown = lines
    -- what was drawn, for CN.Why
    local function n(v) v = plain(v) return type(v) == "number" and math.floor(v + 0.5) or nil end
    CN.drawn = { at = GetTime and GetTime() or 0, lines = plain(tip:NumLines()) or #lines,
                 visible = plain(tip:IsVisible()) and true or false, alpha = plain(tip:GetAlpha()),
                 left = n(tip:GetLeft()), top = n(tip:GetTop()), w = n(tip:GetWidth()), h = n(tip:GetHeight()) }
end

--- WHY NO BOX (13 Dec 2026, Arn: "when i hold shift there is not giving me a list"): every gate CN.Refresh checks, in
--- its order, as { words, yes }. `/bisg council why` prints them, so a screenshot says which one is closed.
function CN.Why()
    local out = {}
    local function say(words, yes) out[#out + 1] = { words, yes and true or false } end
    local A, vf = CN.RC()
    say("RCLootCouncil loaded", A ~= nil)
    say("its voting frame module found", vf ~= nil)
    say("our hook on it", CN.hooked == true)
    say("the Shift box switched on (/bisg council on)", CN.On())
    say("you are on RCLC's council or the master looter", CN.Allowed(A))
    say("the voting frame is open", vf and vf.frame and plain(vf.frame:IsShown()) and true or false)
    local item = vf and CN.Session(vf)
    say("RCLC is showing an item" .. (item and (" (" .. item .. ")") or ""), item ~= nil)
    say("a candidate row was hovered" .. (CN.lastHover and (" (" .. CN.lastHover .. ")") or " - hover a NAME in the list"),
        CN.lastHover ~= nil)
    local S, d = SM(), nil
    if S and S.Data then d = S.Data() end
    say("sims from the box are here" .. (d and "" or " (the box shows 'no sims yet' without them)"), d ~= nil)
    local dr = CN.drawn
    if not dr then
        say("the box was drawn - not yet: hold Shift on a name", false)
    else
        say(("the box was drawn: %s lines, at %s,%s, %sx%s, alpha %s"):format(tostring(dr.lines), tostring(dr.left),
            tostring(dr.top), tostring(dr.w), tostring(dr.h), tostring(dr.alpha)), dr.visible and (dr.w or 0) > 20)
        if dr.hidden then
            say(("then hidden %.1f s later by %s"):format(dr.hidden, dr.by), dr.hidden > 0.5 or dr.by ~= "something else")
        end
    end
    return out
end

--- RCLC's UpdateMoreInfo ran: a row under the mouse (row, data), or none (the mouse left).
function CN.OnHover(row, data)
    local name
    if row and type(data) == "table" and type(data[row]) == "table" then name = Short(plain(data[row].name)) end
    CN.hover = name
    if name then CN.lastHover = name end          -- for CN.Why: the mouse has left by the time it is asked
    CN.Refresh()
end

--- One hook, once, when RCLC's module exists. Answers whether we are hooked.
function CN.Hook()
    if CN.hooked then return true end
    local _, vf = CN.RC()
    if not (vf and type(vf.UpdateMoreInfo) == "function" and hooksecurefunc) then return false end
    hooksecurefunc(vf, "UpdateMoreInfo", function(_, row, data) CN.OnHover(row, data) end)
    CN.hooked = true
    ns.BisCheck.Hook(vf)
    return true
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("MODIFIER_STATE_CHANGED")
ev:SetScript("OnEvent", function(_, e, arg)
    if e == "MODIFIER_STATE_CHANGED" then
        if CN.hover then CN.Refresh() end
    elseif e == "PLAYER_LOGIN" or (e == "ADDON_LOADED" and arg == "RCLootCouncil") then
        CN.Hook()
    end
end)
CN.events = ev
