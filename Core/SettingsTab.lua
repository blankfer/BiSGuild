--[[
  BiSGuild :: Core/SettingsTab.lua - SETTINGS as a page of the terminal (22 Dec 2026, look B).

  Every row of the options window (O.Sections) as a card: what it is, its first words, and its switch with the word on
  it. The rows ARE the window's rows - same get, same set - so the page, the window, the BiS> page and the slash
  commands can never disagree. The whole card presses its switch; hover for the full words.
]]
local ADDON, ns = ...
local K = ns.K

local ST = {}
ns.SettingsTab = ST
ST.ROW, ST.GAP, ST.HEAD = 34, 4, 18

local function Pill(parent, w)
    local ui = K.ui
    local p = CreateFrame("Button", nil, parent)
    p:SetSize(w, 20)
    p.bg = ns.Look.Round(p, "BORDER", 10)
    p.fs = ui.Text(p, 12, "ink", "CENTER")
    p.fs:SetPoint("CENTER", 0, 0)
    return p
end

--- A change: this page, and the options window when it is open.
local function Changed()
    K.Paint()
    local O = ns.Opt
    if O and O.frame and O.frame:IsShown() then O.frame:Paint() end
end

local function Card(page, w)
    local ui = K.ui
    local c = CreateFrame("Button", nil, page)
    c:SetSize(w, ST.ROW)
    ns.Look.Card(c, 8, "surface")
    K.Pop(c, 8)
    c.label = ui.Text(c, 13, "ink")
    c.label:SetPoint("TOPLEFT", 10, -4)
    c.label:SetWidth(w - 120)
    c.help = ui.Text(c, 11, "muted")
    c.help:SetPoint("TOPLEFT", 10, -19)
    c.help:SetWidth(w - 120)
    c.pill = Pill(c, 56)
    c.pill:SetPoint("RIGHT", -8, 0)
    c.less, c.more = Pill(c, 24), Pill(c, 24)
    c.less:SetPoint("RIGHT", -72, 0)
    c.more:SetPoint("RIGHT", -8, 0)
    c.less.fs:SetText("-")
    c.more.fs:SetText("+")
    c.value = ui.Text(c, 13, "gold", "CENTER")
    c.value:SetPoint("RIGHT", -34, 0)
    c.value:SetWidth(36)
    local function press()
        local o = c.opt
        if not o then return end
        if o.kind == "toggle" then o.set(ns.DB(), not o.get(ns.DB())) Changed()
        elseif o.kind == "button" and o.action then o.action() end
    end
    c:SetScript("OnClick", press)
    c.pill:SetScript("OnClick", press)
    local function step(d)
        local o = c.opt
        if not (o and o.kind == "step") then return end
        o.set(ns.DB(), math.max(o.min, math.min(o.max, (tonumber(o.get(ns.DB())) or 0) + d * o.step)))
        Changed()
    end
    c.less:SetScript("OnClick", function() step(-1) end)
    c.more:SetScript("OnClick", function() step(1) end)
    c:HookScript("OnEnter", function(self)
        local tip = _G.GameTooltip
        if not (tip and self.opt) then return end
        tip:SetOwner(self, "ANCHOR_RIGHT")
        tip:SetText(self.opt.label)
        tip:AddLine(self.opt.help or "", 0.8, 0.8, 0.8, true)
        tip:Show()
    end)
    c:HookScript("OnLeave", function() if _G.GameTooltip then _G.GameTooltip:Hide() end end)
    return c
end

--- Two columns: the first section on the left, the rest on the right.
function K.BuildSettings(page, bodyH, width)
    local ui = K.ui
    page.cards, page.sections = {}, {}
    local colW = math.floor((width - 24) / 2)
    local y = { 0, 0 }
    for s, sec in ipairs(ns.Opt.Sections()) do
        local c = s == 1 and 1 or 2
        local x = 8 + (c - 1) * (colW + 8)
        local h = ui.Text(page, 12, "gold")
        h:SetPoint("TOPLEFT", x + 4, -y[c] - 2)
        h:SetText(sec.title:upper())
        page.sections[s] = h
        y[c] = y[c] + ST.HEAD
        for _, opt in ipairs(sec.options) do
            local card = Card(page, colW)
            card:SetPoint("TOPLEFT", x, -y[c])
            card.key = opt.key
            page.cards[#page.cards + 1] = card
            y[c] = y[c] + ST.ROW + ST.GAP
        end
    end
    page.bottom = math.max(y[1], y[2]) - ST.GAP
    return page
end

function K.PaintSettings(p)
    local ui, by = K.ui, {}
    for _, o in ipairs(ns.Opt.Rows()) do by[o.key] = o end
    for _, c in ipairs(p.cards) do
        local o = by[c.key]
        c.opt = o
        c.label:SetText((o.label:gsub("^%l", string.upper)))
        c.help:SetText(o.help or "")
        local step = o.kind == "step"
        for _, part in ipairs({ c.less, c.more, c.value }) do if step then part:Show() else part:Hide() end end
        if step then
            c.pill:Hide()
            c.value:SetText(o.show(ns.DB()))
            ui.Fill(c.less.bg, "sunken")
            ui.Fill(c.more.bg, "sunken")
        else
            c.pill:Show()
            local on = o.kind == "button" or o.get(ns.DB())
            c.pill.fs:SetText(o.kind == "button" and "OPEN" or (on and "ON" or "OFF"))
            ui.Fill(c.pill.bg, o.kind == "button" and "accentSoft" or (on and "good" or "sunken"))
            c.pill.fs:SetTextColor(ui.rgb(o.kind == "button" and "gold" or (on and "bg" or "muted")))
        end
    end
end
