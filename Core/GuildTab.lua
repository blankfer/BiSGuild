--[[
  BiSGuild :: Core/GuildTab.lua - the terminal as a tab of the game's own guild window (3 Dec 2026).

  Arn, after the LFG - How It Should Be study: "Blizzard's Guild / Who window: BiS Guild could live inside it the same
  way. this is a good idea" - "we just become tabs inside that window" - "J is the key". Then, from the sketch page
  (A one BiS tab, same size / B six side tabs / C the window grows): "defualt to A toggle option for C".

    A (always)          a BiS tab under the window's own side tabs (Chat, Roster, Info); clicked, the terminal fills
                        the window's inside at the window's size - the lists show fewer rows and scroll the rest
    C (the grow switch) out of a fight, the window grows to the terminal's own 860 x 601 while our tab is open, and
                        goes back to its size when you leave the tab or close the window

  J opens Guild & Communities (CommunitiesFrame, probe 3 Dec: 814 x 426). Nothing of Blizzard's is replaced: our tab
  and our panel are our own frames inside it; HookScript only. Blizzard's tabs, X and Escape keep working - a click on
  Chat / Roster / Info hides ours. Closing the window on our tab means J opens on it next time (the window opens where
  you left it). Two switches (Core/Options.lua): the tab itself (on) and the grow (off).

  THE LOOK: the one place BiS Guild wears the host window's art (Arn: "this is probably the only addon where i dont
  mind follwoing blizz art style and or ellesemere since we live in that window") - the tab is made from Blizzard's own
  tab template when the client has it. The terminal inside keeps the family look.
]]
local ADDON, ns = ...

local GT = {}
ns.GT = GT

GT.TAB_KEYS = { "ChatTab", "RosterTab", "GuildBenefitsTab", "GuildInfoTab" }
GT.TEMPLATE = "CommunitiesFrameTabTemplate"
GT.ICON = "Interface\\Icons\\INV_Shirt_GuildTabard_01"
-- the window's inside: under its title bar, clear of its edge (the clubs list on the left is covered too - room)
GT.INSET_L, GT.INSET_T, GT.INSET_R, GT.INSET_B = 4, 24, 4, 4
GT.WIN_W, GT.WIN_H = 814, 426            -- the window's size when it cannot be read (probe, 3 Dec)
GT.MIN_W = 700                           -- narrower than this (the window's small mode) and the tab stays away

local function K() return ns.K end
local function DB() return ns.DB() end

--- A value we may compare: nil when the client hands back a secret one (inside an instance a frame's rect is).
local function plain(v)
    if v == nil then return nil end
    if issecretvalue then
        local ok, secret = pcall(issecretvalue, v)
        if not ok or secret then return nil end
    end
    return v
end

local function Fighting() return InCombatLockdown and InCombatLockdown() and true or false end

--- On by default; `/bisg tab off` takes it out of the window.
function GT.On() return DB().guildTab ~= false end
--- Off by default; `/bisg grow on` makes the window grow to the terminal's size.
function GT.GrowOn() return DB().tabGrow == true end

--- EVERY SIDE TAB THE WINDOW HAS, in order, shown or not. Not only the four keys we know: Forever's window carries a
--- tab of its own under Info ("Preferred Play Settings") and ours sat right on top of it (Arn, 3 Dec: "our tab blocks
--- one of blizz"). So the chain is walked: from ChatTab, every button of the window anchored to a tab already in the
--- chain is the next tab. The known keys are added at the end if the walk missed them. rawget: an absent key is nil.
function GT.Chain(f)
    local first = rawget(f, "ChatTab")
    local out, seen = {}, {}
    local function add(t) if t and not seen[t] and t ~= GT.tab then seen[t] = true out[#out + 1] = t end end
    if first and f.GetChildren then
        local under = {}
        for _, c in ipairs({ f:GetChildren() }) do
            local kind = c.GetObjectType and c:GetObjectType()
            if c ~= GT.tab and c ~= GT.panel and (kind == "CheckButton" or kind == "Button") then
                local ok, _, rel = pcall(c.GetPoint, c, 1)
                if ok and rel then under[rel] = under[rel] or {} table.insert(under[rel], c) end
            end
        end
        add(first)
        local i = 1
        while out[i] do
            for _, c in ipairs(under[out[i]] or {}) do add(c) end
            i = i + 1
        end
    end
    for _, k in ipairs(GT.TAB_KEYS) do add(rawget(f, k)) end
    return out
end

--- The window's side tabs that are showing, in their order.
function GT.Tabs(f)
    local out = {}
    for _, t in ipairs(GT.Chain(f)) do
        if plain(t:IsShown()) then out[#out + 1] = t end
    end
    return out
end

--- Our tab goes under the last of the window's own, one step down - the same step the window's tabs take from each
--- other (read off the last tab's own anchor, so EllesmereUI's tighter chain is followed too).
function GT.Place()
    local f, tab = GT.host, GT.tab
    if not (f and tab) then return end
    local tabs = GT.Tabs(f)
    local last = tabs[#tabs]
    if not last or not GT.On() then
        tab:Hide()
        if GT.open then GT.Close("gone") end
        return
    end
    tab:ClearAllPoints()
    local isTab = {}
    for _, t in ipairs(GT.Chain(f)) do isTab[t] = true end
    local ok, p, rel, rp, x, y = pcall(last.GetPoint, last, 1)
    p, rp, x, y = plain(p), plain(rp), plain(x), plain(y)
    if ok and p and rp and x and y and rel and isTab[rel] then
        tab:SetPoint(p, last, rp, x, y)
    else
        tab:SetPoint("TOP", last, "BOTTOM", 0, -12)
    end
    tab:Show()
end

--- The terminal that fits the window's inside right now, built once per size (Core/Terminal.lua K.Make, docked).
function GT.Term()
    local f = GT.host
    local w = plain(f:GetWidth()) or GT.WIN_W
    local h = plain(f:GetHeight()) or GT.WIN_H
    if w <= 0 then w = GT.WIN_W end
    if h <= 0 then h = GT.WIN_H end
    local W = math.floor(w - GT.INSET_L - GT.INSET_R)
    local H = math.floor(h - GT.INSET_T - GT.INSET_B)
    local key = W .. "x" .. H
    GT.terms = GT.terms or {}
    if not GT.terms[key] then GT.terms[key] = K().Make(nil, GT.panel, W, H, true) end
    return GT.terms[key]
end

--- C: the window out to the terminal's own size. Only out of a fight - the game lays its windows out from their
--- sizes, and that is not ours to change mid-fight. Answers whether it grew.
function GT.Grow()
    local f = GT.host
    if GT.grown or Fighting() then return GT.grown or false end
    local w, h = plain(f:GetWidth()), plain(f:GetHeight())
    if not (w and h) then return false end
    local W = K().W + GT.INSET_L + GT.INSET_R
    local H = K().H + GT.INSET_T + GT.INSET_B
    if w >= W and h >= H then return false end
    GT.was = { w, h }
    f:SetSize(math.max(w, W), math.max(h, H))
    GT.grown = true
    return true
end

--- Back to the size it had. In a fight it waits for the fight to end.
function GT.Shrink()
    if not GT.grown then return end
    if Fighting() then GT.shrinkLater = true return end
    GT.host:SetSize(GT.was[1], GT.was[2])
    GT.grown, GT.was, GT.shrinkLater = false, nil, false
end

--- The top of everything inside the window, ours left out: the highest LAYER (strata) used in it, and the highest
--- frame level on that layer. Two of Arn's shots, 3 Dec: Blizzard's chat input box sat over our rows (a child can be far
--- above the window's own level), and the white mark was the chat's scrollbar on the HIGH layer inside the MEDIUM
--- window (probe "white mark #3") - no level on MEDIUM beats that, so the panel moves up to the layer too.
GT.RANK = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }

local function Layer(fr)
    local ok, s = pcall(fr.GetFrameStrata, fr)
    s = ok and plain(s) or nil
    return GT.RANK[s] and s or nil
end

function GT.Highest(fr, depth, top)
    top = top or { strata = Layer(fr) or "MEDIUM", level = plain(fr:GetFrameLevel()) or 1 }
    if depth > 8 or not fr.GetChildren then return top end
    for _, c in ipairs({ fr:GetChildren() }) do
        if c ~= GT.panel then
            local s = Layer(c)
            local ok, lv = pcall(c.GetFrameLevel, c)
            lv = ok and plain(lv) or nil
            if s and lv then
                local r, best = GT.RANK[s], GT.RANK[top.strata]
                if r > best then top.strata, top.level = s, lv
                elseif r == best and lv > top.level then top.level = lv end
            end
            GT.Highest(c, depth + 1, top)
        end
    end
    return top
end

--- The panel over that top: on its layer, a few levels above. Nothing higher - pop-ups, menus and tooltips stay over us.
function GT.Raise()
    local top = GT.Highest(GT.host, 0)
    GT.panel:SetFrameStrata(top.strata)
    GT.panel:SetFrameLevel(math.min(9000, top.level + 5))
end

--- WEARING ELLESMERE'S LOOK when it skins the window (Arn: "blizz art style and or ellesemere"): its side tabs are a
--- square icon in a dark box with a black edge, Blizzard's ring and backing faded out (EllesmereUIBlizzardSkin,
--- SquareTabIcon + the box in its guild skin). Ours copies that by hand - Ellesmere skins only the four it knows.
function GT.MatchEllesmere(tab)
    if not _G.EllesmereUI or tab.ellBox then return false end
    local icon = rawget(tab, "Icon")
    for _, r in ipairs({ tab:GetRegions() }) do
        if r ~= icon and r.GetObjectType and r:GetObjectType() == "Texture" and r.SetAlpha then r:SetAlpha(0) end
    end
    for _, g in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetCheckedTexture", "GetHighlightTexture" }) do
        local t = tab[g] and tab[g](tab)
        if t and t.SetAlpha then t:SetAlpha(0) end
    end
    if icon then
        icon:SetTexCoord(0.12, 0.88, 0.12, 0.88)
        local box = CreateFrame("Frame", nil, tab)
        box:SetPoint("TOPLEFT", icon, "TOPLEFT", -2, 2)
        box:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 2, -2)
        box:SetFrameLevel(math.max(0, (tab:GetFrameLevel() or 1) - 1))
        local fill = box:CreateTexture(nil, "BACKGROUND")
        fill:SetAllPoints()
        fill:SetColorTexture(0.05, 0.05, 0.05, 0.95)   -- art: Ellesmere's tab look, not ours
        for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 },
                             { "TOPLEFT", "BOTTOMLEFT", 1, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 1, nil } }) do
            local line = box:CreateTexture(nil, "BORDER")
            box.lines = box.lines or {}
            box.lines[#box.lines + 1] = line
            line:SetPoint(e[1]) line:SetPoint(e[2])
            if e[3] then line:SetWidth(e[3]) else line:SetHeight(e[4]) end
            line:SetColorTexture(0, 0, 0, 1)   -- art: Ellesmere's tab look, not ours
        end
        local hov = tab:CreateTexture(nil, "HIGHLIGHT")
        hov:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
        hov:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)
        hov:SetColorTexture(1, 1, 1, 0.1)   -- art: Ellesmere's tab look, not ours
        tab.ellBox = box
    end
    return true
end

--- Our tab lit, Blizzard's dark (their own code lights theirs again when one is clicked).
local function Light(on)
    if GT.tab.SetChecked then GT.tab:SetChecked(on and true or false) end
    -- with Ellesmere's look the checked art is faded, so the open tab says so with a light edge, as its selected tabs do
    local box = GT.tab.ellBox
    for _, line in ipairs(box and box.lines or {}) do
        if on then line:SetColorTexture(0.85, 0.85, 0.85, 1) else line:SetColorTexture(0, 0, 0, 1) end   -- art: Ellesmere's tab look
    end
    if not on then return end
    for _, t in ipairs(GT.Tabs(GT.host)) do
        if t.SetChecked then pcall(t.SetChecked, t, false) end
    end
end

--- Our tab clicked (or the window opened where it was left): the terminal fills the window.
function GT.Open()
    local f = GT.host
    if not (f and GT.On()) then return false end
    if GT.GrowOn() then GT.Grow() end
    local term = GT.Term()
    for _, t in pairs(GT.terms) do if t ~= term then t:Hide() end end
    GT.term = term
    GT.Raise()
    GT.panel:Show()
    GT.open = true
    DB().tabOpen = true
    Light(true)
    local k = K()
    if k.full and k.full ~= term and k.full:IsShown() then k.full:Hide() end    -- one terminal at a time
    term:Hide()                 -- K.Show opens it fresh: nothing behind the first page
    k.Show()
    return true
end

--- Leave our tab. why: "blizzard" (one of their tabs was clicked - the window opens on theirs next time), "hide" (the
--- window closed - it opens on ours next time), "gone" (our tab went away), "self" (K.Hide, `/bisg` again).
function GT.Close(why)
    if not GT.open then return end
    GT.open = false
    if why == "blizzard" or why == "self" or why == "gone" then DB().tabOpen = false end
    GT.panel:Hide()
    if GT.term then
        if GT.term.cmd then GT.term.cmd:ClearFocus() end
        GT.term:Hide()
    end
    Light(false)
    GT.Shrink()
    local k = K()
    if k.frame == GT.term then k.frame = k.full end
end

--- The terminal the guild window is showing, or nil (Core/Terminal.lua K.Show asks).
function GT.Docked()
    if GT.open and GT.panel and plain(GT.panel:IsShown()) then return GT.term end
    return nil
end

--- `/bisg` (K.Toggle) or the terminal's own K.Hide while docked: back to the window's own tab - and the window shut,
--- out of a fight, the way J shuts it.
function GT.Undock()
    GT.Close("self")
    if not Fighting() and GT.host and plain(GT.host:IsShown()) and HideUIPanel then pcall(HideUIPanel, GT.host) end
end

--- Our tab and panel, made once, the first time the window exists.
function GT.Attach()
    local f = _G.CommunitiesFrame
    if GT.host or not f or not CreateFrame then return false end
    GT.host = f

    -- Blizzard's own tab when the client has its template (its art, its tooltip from .tooltip); else a plain square
    local okT, tab = pcall(CreateFrame, "CheckButton", "BiSGuildCommunitiesTab", f, GT.TEMPLATE)
    if not okT or not tab then tab = CreateFrame("CheckButton", "BiSGuildCommunitiesTab", f) end
    local icon = rawget(tab, "Icon")
    if not icon then
        tab:SetSize(36, 36)
        icon = tab:CreateTexture(nil, "ARTWORK")
        icon:SetAllPoints()
        local hi = tab:CreateTexture(nil, "HIGHLIGHT")
        hi:SetAllPoints()
        hi:SetColorTexture(1, 1, 1, 0.15)   -- art: the plain tab's hover (no template)
        tab.Icon = icon
    end
    icon:SetTexture(GT.ICON)
    -- THE TOOLTIP BESIDE OUR OWN TAB (Arn's shot, 3 Dec: "this is not BiS>Guild"): the template's tooltip opens up and
    -- to the right, so it sat level with the tab ABOVE ours and named that one. Our own tab, our own script: beside it.
    GT.TIP = "BiS> Guild"
    tab.tooltip = GT.TIP
    tab:SetScript("OnEnter", function(self)
        local tip = _G.GameTooltip
        if not tip then return end
        tip:SetOwner(self, "ANCHOR_NONE")
        tip:ClearAllPoints()
        tip:SetPoint("LEFT", self, "RIGHT", 6, 0)
        tip:SetText(GT.TIP)
        tip:Show()
    end)
    tab:SetScript("OnLeave", function() if _G.GameTooltip then _G.GameTooltip:Hide() end end)
    tab:SetScript("OnClick", function() GT.Open() end)
    GT.tab = tab
    GT.MatchEllesmere(tab)

    local panel = CreateFrame("Frame", "BiSGuildCommunitiesPanel", f)
    panel:SetPoint("TOPLEFT", f, "TOPLEFT", GT.INSET_L, -GT.INSET_T)
    panel:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -GT.INSET_R, GT.INSET_B)
    panel:SetFrameLevel((f:GetFrameLevel() or 1) + 50)        -- over the window's own pages (raised again at each open)
    panel:EnableMouse(true)
    panel:EnableMouseWheel(true)                              -- the wheel stops here too (Core/Terminal.lua K.Make)
    panel:SetScript("OnMouseWheel", function() end)
    local pbg = panel:CreateTexture(nil, "BACKGROUND")
    pbg:SetAllPoints()
    K().ui.Fill(pbg, "bg", 1)
    panel:Hide()
    GT.panel = panel

    -- their tabs take the window back; the window closing closes ours; tabs coming and going move ours
    for _, t in ipairs(GT.Chain(f)) do
        t:HookScript("OnClick", function() GT.Close("blizzard") end)
        t:HookScript("OnShow", GT.Place)
        t:HookScript("OnHide", GT.Place)
    end
    f:HookScript("OnHide", function() GT.Close("hide") end)
    f:HookScript("OnShow", function()
        GT.Place()
        if DB().tabOpen and GT.On() and GT.tab:IsShown() then GT.Open() end
    end)
    GT.Place()
    if plain(f:IsShown()) and DB().tabOpen and GT.On() then GT.Open() end
    return true
end

--- The tab switch (`/bisg tab on|off`, the options window). Off: the tab leaves the window now.
function GT.SetOn(on)
    DB().guildTab = on and true or false
    if not on then DB().tabOpen = false end
    GT.Place()
    return GT.On()
end

--- The grow switch (`/bisg grow on|off`). Takes effect the next time the tab opens - or now, if it is open.
function GT.SetGrow(on)
    DB().tabGrow = on and true or false
    if GT.open then
        GT.Close("hide")
        GT.Open()
    end
    return GT.GrowOn()
end

local k = K()
k.Docked, k.Undock = GT.Docked, GT.Undock

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function(_, event, name)
    if event == "PLAYER_REGEN_ENABLED" then
        if GT.shrinkLater then GT.Shrink() end
        return
    end
    if event == "ADDON_LOADED" and name ~= "Blizzard_Communities" then return end
    GT.Attach()
end)
