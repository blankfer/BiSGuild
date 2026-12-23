--[[
  BiSGuild :: Core/Bosses.lua (ns.BossTab = BB) - the bosses, a card each, inside the RAIDS tab (23 Dec 2026, Arn: "see
  what we can consolidate ... make it like the lc webpage"). BOSSES was a tab of its own and a bare table before.

  The pages (K.BossPages) come from the guild bot's nights when there are any - the same nights RAIDS shows - else from
  the guild's own log record (S.Bosses), one shape: { kills, wipes, best (ms), first, nights, killers, raid, pct }.
  An officer also gets the council's "where the raid can improve" cards on top (Data/Council.lua, through
  ns.Raids.Council(), which answers officers only).
]]
local ADDON, ns = ...

local K = ns.K
local BB = {}
ns.BossTab = BB

BB.CARD_H, BB.GAP = 44, 4
BB.TIP_H = 44

local function rgb(name) return ns.T.rgb(name) end
local function n0(v) return tonumber(v) or 0 end
local function plural(n, one, many) return n == 1 and one or (many or one .. "s") end

--- The bot's nights, boss by boss. Who was there for a kill: whoever parsed on it, and whoever was there for all of the night's.
function BB.FromNights(nights)
    local pages = {}
    for i = #nights, 1, -1 do                                   -- oldest first, as S.Bosses reads them
        local e = nights[i]
        for _, q in ipairs(type(e.pulls) == "table" and e.pulls or {}) do
            local pg = pages[q.boss]
            if not pg then
                pg = { kills = 0, wipes = 0, best = 0, nights = {}, killers = {}, raid = e.raid }
                pages[q.boss] = pg
            end
            if q.kill then
                pg.kills = pg.kills + 1
                pg.first = pg.first or e.day
                if pg.nights[#pg.nights] ~= e.day then pg.nights[#pg.nights + 1] = e.day end
                local ms = n0(q.dur) * 1000
                if ms > 0 and (pg.best == 0 or ms < pg.best) then pg.best = ms end
                for _, p in ipairs(type(e.players) == "table" and e.players or {}) do
                    if (type(p.parses) == "table" and p.parses[q.boss]) or (n0(e.kills) > 0 and n0(p.kills) >= n0(e.kills)) then
                        pg.killers[p.name] = (pg.killers[p.name] or 0) + 1
                    end
                end
            else
                pg.wipes = pg.wipes + 1
                local pct = tonumber(q.pct)
                if pct and pct > 0 and (not pg.pct or pct < pg.pct) then pg.pct = pct end
            end
        end
    end
    return pages
end

function K.BossPages()
    local d = ns.Raids and ns.Raids.Data()
    if d and type(d.nights) == "table" and #d.nights > 0 then
        if BB._key ~= d then BB._key, BB._pages = d, BB.FromNights(d.nights) end
        return BB._pages
    end
    return ns.S.Bosses()
end

--- The cards in order: raid by raid, the ones that are down first, then by name.
function BB.Cards(pages)
    local out = {}
    for name, p in pairs(pages) do out[#out + 1] = { name = name, p = p, raid = p.raid or "" } end
    table.sort(out, function(a, b)
        if a.raid ~= b.raid then return a.raid < b.raid end
        local da, db = a.p.kills > 0, b.p.kills > 0
        if da ~= db then return da end
        return a.name < b.name
    end)
    return out
end

--- The word at a card's corner, and its colour.
function BB.State(p)
    if p.kills > 0 then return "DOWN", "good" end
    if p.pct then return ("%s%%"):format(p.pct), "gold" end
    return "NOT YET", "warn"
end

function BB.Improve()
    local c = ns.Raids and ns.Raids.Council()
    return c and type(c.improve) == "table" and c.improve or {}
end

function K.BuildBosses(page, bodyH, width)
    local ui = K.ui
    width = width or K.W
    -- officers: where the raid can improve
    page.tips = {}
    local iw = math.floor((width - 16 - 3 * 6) / 4)
    for i = 1, 4 do
        local c = CreateFrame("Button", nil, page)
        c:SetPoint("TOPLEFT", 8 + (i - 1) * (iw + 6), 0)
        c:SetSize(iw, BB.TIP_H)
        ui.Fill(ui.Round(c, "BACKGROUND", 8), "surface")
        K.Pop(c, 8)
        c.head = ui.Text(c, 11, "gold")
        c.head:SetPoint("TOPLEFT", 9, -5)
        c.head:SetWidth(iw - 16)
        c.body = ui.Text(c, 10, "ink2")
        c.body:SetPoint("TOPLEFT", 9, -19)
        c.body:SetWidth(iw - 16)
        c.body:SetHeight(24)
        if c.body.SetJustifyV then c.body:SetJustifyV("TOP") end
        if c.body.SetWordWrap then c.body:SetWordWrap(true) end
        c:SetScript("OnEnter", function(self) ns.RaidsTab.Tip(self, self.tip) end)
        c:SetScript("OnLeave", function() if _G.GameTooltip then _G.GameTooltip:Hide() end end)
        c:Hide()
        page.tips[i] = c
    end

    local panel = ui.Panel(page, "BOSSES", 8, 0, width - 16, bodyH - 4)
    page.panel, page.offset = panel, 0
    page.per = math.max(1, math.floor((width - 16) / 190))
    local cw = math.floor((width - 16 - 12 - (page.per - 1) * BB.GAP) / page.per)
    panel:EnableMouseWheel(true)
    panel:SetScript("OnMouseWheel", function(_, delta)
        page.offset = math.max(0, page.offset - (delta or 0))
        K.Paint()
    end)
    page.bodyH = bodyH
    page.cards = {}
    for i = 1, page.per * math.floor((bodyH - 4 - 24) / (BB.CARD_H + BB.GAP)) do
        local c = CreateFrame("Button", nil, panel)
        local r, col = math.floor((i - 1) / page.per), (i - 1) % page.per
        c:SetPoint("TOPLEFT", 6 + col * (cw + BB.GAP), -(22 + r * (BB.CARD_H + BB.GAP)))
        c:SetSize(cw, BB.CARD_H)
        ui.Fill(ui.Round(c, "BACKGROUND", 8), "sunken")
        K.Pop(c, 8)
        c.name = ui.Text(c, 12, "ink")
        c.name:SetPoint("TOPLEFT", 9, -4)
        c.name:SetWidth(cw - 66)
        c.state = ui.Text(c, 11, "good", "RIGHT")
        c.state:SetPoint("TOPRIGHT", -8, -4)
        c.state:SetWidth(50)
        c.raid = ui.Text(c, 10, "muted")
        c.raid:SetPoint("TOPLEFT", 9, -18)
        c.raid:SetWidth(cw - 16)
        c.count = ui.Text(c, 11, "ink2")
        c.count:SetPoint("TOPLEFT", 9, -29)
        c.count:SetWidth(cw - 16)
        c:SetScript("OnClick", function(self) if self.key then K.Go(self.key .. " <boss>") end end)
        c:Hide()
        page.cards[i] = c
    end
    panel.hint = ui.Text(panel, 13, "ink2")
    panel.hint:SetPoint("TOPLEFT", 16, -44)
    panel.hint:SetWidth(width - 64)
    if panel.hint.SetWordWrap then panel.hint:SetWordWrap(true) end
    panel.hint:SetText("No raid nights on record yet.\n\nAfter a raid, press IMPORT LOG on RAIDERS: the bosses you pulled show here, "
        .. "with your kills, your tries and your fastest kill.")
    return page
end

function K.PaintBosses(p)
    local tips = BB.Improve()
    for i, c in ipairs(p.tips) do
        local t = tips[i]
        if t then
            c.head:SetText(ns.Team.Clean(t.head))
            c.body:SetText(ns.Team.Clean(t.line))
            c.tip = { ns.Team.Clean(t.head), { { ns.Team.Clean(t.line), "ink" } } }
            c:Show()
        else
            c:Hide()
        end
    end
    -- the bosses take the room the officers' cards leave
    local y = #tips > 0 and BB.TIP_H + 6 or 0
    local panel = p.panel
    if p.y ~= y then
        p.y = y
        panel:ClearAllPoints()
        panel:SetPoint("TOPLEFT", 8, -y)
        panel.h = p.bodyH - 4 - y
        panel:SetSize(panel.w, panel.h)
    end
    local room = p.per * math.floor((panel.h - 24) / (BB.CARD_H + BB.GAP))
    local list = BB.Cards(K.BossPages())
    local most = math.max(0, math.ceil((#list - room) / p.per))
    p.offset = math.min(p.offset, most)
    local down = 0
    for _, e in ipairs(list) do if e.p.kills > 0 then down = down + 1 end end
    panel.right:SetText(#list == 0 and "" or ("%d of %d down"):format(down, #list) .. (most > 0 and "   the wheel shows the rest" or ""))
    if #list == 0 then panel.hint:Show() else panel.hint:Hide() end
    for i, c in ipairs(p.cards) do
        local e = i <= room and list[i + p.offset * p.per] or nil
        if e then
            local b = e.p
            c.key = e.name
            c.name:SetText(e.name)
            local word, tone = BB.State(b)
            c.state:SetText(word)
            c.state:SetTextColor(rgb(tone))
            c.raid:SetText(e.raid)
            local pulls = b.kills + b.wipes
            c.count:SetText(("%d %s   %d %s%s"):format(b.kills, plural(b.kills, "kill"), pulls, plural(pulls, "pull"),
                b.best > 0 and ("   fastest " .. K.Clock(b.best)) or (b.pct and ("   best " .. b.pct .. "%") or "")))
            c:Show()
        else
            c.key = nil
            c:Hide()
        end
    end
end
