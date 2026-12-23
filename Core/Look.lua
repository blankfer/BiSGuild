--[[
  BiSGuild :: Core/Look.lua - LOOK B's parts (22 Dec 2026).

  Arn, 22 Dec: "i wanna redo bisguild", and from three sketches: "B" - BiS Guild stays in the guild window's BiS tab
  (J), redone in the new kit: a painted banner with number boxes, the tabs as word pills, wide lists kept wide,
  SETTINGS as a page. This file draws the parts; Core/Terminal.lua places them (K.Make), Core/SettingsTab.lua is the page.

    LK.Round(owner, layer, radius, inset, sub)   a rounded box that answers like a texture. BiSTheme's D.Rounded (Deck
                                                 minor 9) as it is: the deck kit is not embedded here
    LK.Banner(f, W, h)                           the painting, its fade, the three lines and the number boxes
    LK.PaintBanner(f)                            what they say; numbers roll (BiSTheme's Motion)
]]
local ADDON, ns = ...

local LK = {}
ns.Look = LK

LK.PICTURES = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Banners\\"
-- a painting per raid, 8:1 (dev/bannerstrip.py); a raid without one shows LK.ANY
LK.PICTURE = { ["onyxia"] = "249", ["hyjal"] = "hyjal", ["barrow"] = "barrow" }
LK.ANY = "hall"          -- a guild hall

--------------------------------------------------------------------
-- rounded corners
--------------------------------------------------------------------

LK.DISC = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local CORNERS = { { "TOPLEFT", 0, 0.5, 0, 0.5 }, { "TOPRIGHT", 0.5, 1, 0, 0.5 },
                  { "BOTTOMLEFT", 0, 0.5, 0.5, 1 }, { "BOTTOMRIGHT", 0.5, 1, 0.5, 1 } }

--- A frame's side as a plain number, or nil (inside an instance a frame's size can be secret).
local function side(fn, f)
    local ok, v = pcall(fn, f)
    if not ok or v == nil then return nil end
    if issecretvalue then
        local okS, secret = pcall(issecretvalue, v)
        if not okS or secret then return nil end
    end
    return type(v) == "number" and v > 0 and v or nil
end

local RR = {}
RR.__index = RR
function LK.Round(owner, layer, radius, inset, sub)
    local o = setmetatable({ owner = owner, radius = radius or 6, inset = inset or 0, parts = {}, c = {}, shown = true }, RR)
    local function t()
        local x = owner:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
        o.parts[#o.parts + 1] = x
        return x
    end
    o.mid, o.top, o.bot = t(), t(), t()
    for i, k in ipairs(CORNERS) do
        local x = t()
        x:SetTexture(LK.DISC)
        x:SetTexCoord(k[2], k[3], k[4], k[5])
        o.c[i] = x
    end
    o:Fit()
    return o
end
--- The corner for the owner's size now; the pieces are placed again only when it changed.
function RR:Fit()
    local R, f, n = self.radius, self.owner, self.inset
    local w, h = side(f.GetWidth, f), side(f.GetHeight, f)
    if w and h then R = math.max(0, math.min(R, math.floor(math.min(w, h) / 2) - n)) end
    if self.R == R then return end
    self.R = R
    local m, tp, bt = self.mid, self.top, self.bot
    m:ClearAllPoints()
    m:SetPoint("TOPLEFT", f, "TOPLEFT", n, -R - n)
    m:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -n, R + n)
    tp:ClearAllPoints()
    tp:SetPoint("TOPLEFT", f, "TOPLEFT", R + n, -n)
    tp:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", -R - n, -R - n)
    bt:ClearAllPoints()
    bt:SetPoint("TOPLEFT", f, "BOTTOMLEFT", R + n, R + n)
    bt:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -R - n, n)
    for i, k in ipairs(CORNERS) do
        local x = self.c[i]
        x:ClearAllPoints()
        x:SetPoint(k[1], f, k[1], k[2] == 0 and n or -n, k[4] == 0 and -n or n)
        x:SetSize(math.max(R, 1), math.max(R, 1))
        if R > 0 and self.shown then x:Show() else x:Hide() end
    end
end
function RR:SetColorTexture(r, g, b, a)
    self:Fit()
    a = a or 1
    if self.r == r and self.g == g and self.b == b and self.a == a then return end
    self.r, self.g, self.b, self.a = r, g, b, a
    self.mid:SetColorTexture(r, g, b, a)
    self.top:SetColorTexture(r, g, b, a)
    self.bot:SetColorTexture(r, g, b, a)
    for _, x in ipairs(self.c) do x:SetVertexColor(r, g, b, a) end
end
function RR:Show()
    self.shown = true
    for _, x in ipairs(self.parts) do x:Show() end
    if (self.R or 1) <= 0 then for _, x in ipairs(self.c) do x:Hide() end end
end
function RR:Hide()
    self.shown = false
    for _, x in ipairs(self.parts) do x:Hide() end
end
function RR:IsShown() return self.shown end

--- A rounded box with a thin edge: the edge's colour behind, the fill one pixel inside it.
function LK.Card(owner, radius, fill, alpha)
    local ui = ns.K.ui
    local edge = LK.Round(owner, "BACKGROUND", radius, 0, 0)
    ui.Fill(edge, "edge", 1)
    local ground = LK.Round(owner, "BACKGROUND", radius - 1, 1, 1)
    ui.Fill(ground, fill, alpha or 1)
    return ground, edge
end

--------------------------------------------------------------------
-- the banner: what it says
--------------------------------------------------------------------

function LK.Now() return GetTime and GetTime() or 0 end

--- "Hyjal Summit" and the small line's day: the pasted event while it is raid night, else the last raid on record.
--- { title, picture, signed } - signed only while an event is on.
function LK.Tonight(e, signed, d, dates)
    if e then
        return { title = (e.title or "Raid night") .. (e.time and ("  " .. e.time) or ""), raid = e.title, signed = signed }
    end
    local n = d and type(d.nights) == "table" and d.nights[1]
    if n and n.raid then return { title = "Last raid: " .. n.raid, raid = n.raid } end
    if #dates > 0 then return { title = "Last raid: " .. ns.S.Label(dates[#dates]), raid = dates[#dates] } end
    return { title = "No raids on record yet" }
end

function LK.Picture(raid)
    local s = tostring(raid or ""):lower()
    for word, file in pairs(LK.PICTURE) do if s:find(word, 1, true) then return file end end
    return LK.ANY
end

function LK.Numbers(now, d, dates)
    local online = 0
    for _, m in pairs(ns.K.Guild().members) do if m.online then online = online + 1 end end
    local nights = math.max(#dates, d and type(d.nights) == "table" and #d.nights or 0)
    return { online = online, signed = now.signed, nights = nights }
end

--------------------------------------------------------------------
-- the banner: its parts
--------------------------------------------------------------------

LK.BOXES = {
    { "online", "ONLINE", "good", "raiders", "Guildmates online now. Click: RAIDERS." },
    { "signed", "SIGNED", "accent", "roster", "Signed up for tonight, from the pasted roster. Click: ROSTER." },
    { "nights", "NIGHTS", "gold", "raids", "Raid nights on record. Click: RAIDS." },
}

local function Tip(b, title, text)
    b:HookScript("OnEnter", function(self)
        local tip = _G.GameTooltip
        if not tip then return end
        tip:SetOwner(self, "ANCHOR_BOTTOM")
        tip:SetText(title)
        tip:AddLine(text, 0.8, 0.8, 0.8, true)
        tip:Show()
    end)
    b:HookScript("OnLeave", function() if _G.GameTooltip then _G.GameTooltip:Hide() end end)
end
LK.Tip = Tip

--- `h` tall across the top. The painting is never stretched (8:1, cut when short of room) and fades into the
--- black on both sides, so the words and the number boxes stand on black at every size.
function LK.Banner(f, W, h)
    local ui = ns.K.ui
    local big = h >= 70
    local b = CreateFrame("Frame", nil, f)
    b:SetPoint("TOPLEFT", 6, -5)
    b:SetSize(W - 12, h - 5)
    f.banner = b
    -- the number boxes stand at the right end (the window of its own keeps its corner for the X)
    local bw, bh = big and 82 or 66, big and 58 or 38
    local boxesW = (f.docked and 8 or 34) + #LK.BOXES * (bw + 6) - 6
    -- the painting between the words and the boxes, both its ends fading out; short of room it loses its left side
    local tall = h - 5
    local picW = math.min(tall * 8, W - 12 - boxesW - 170)
    local picR = boxesW + 4
    b.pic = b:CreateTexture(nil, "BACKGROUND")
    b.pic:SetPoint("TOPRIGHT", -picR, 0)
    b.pic:SetSize(picW, tall)
    b.pic:SetTexCoord(1 - picW / (tall * 8), 1, 0, 1)
    b.fade = {}
    local function Fade(from, wide, steps, clear)          -- clear = the side the picture shows on: 1 right, 0 left
        for i = 1, steps do
            local t = b:CreateTexture(nil, "BORDER")
            local x0, x1 = math.floor((i - 1) * wide / steps), math.floor(i * wide / steps)
            t:SetPoint("TOPLEFT", b, "TOPRIGHT", from + x0, 0)
            t:SetSize(math.max(1, x1 - x0), tall)
            ui.Fill(t, "bg", math.abs(clear - (i - 0.5) / steps))
            b.fade[#b.fade + 1] = t
        end
    end
    Fade(-picR - picW, math.floor(picW * 0.4), 30, 1)
    Fade(-picR - math.floor(picW * 0.1), math.floor(picW * 0.1), 12, 0)

    b.kicker = ui.Text(b, big and 12 or 10, "gold")
    b.kicker:SetPoint("TOPLEFT", 10, big and -8 or -2)
    b.title = ui.Text(b, big and 24 or 18, "ink")
    b.title:SetPoint("TOPLEFT", 10, big and -24 or -13)

    b.boxes = {}
    local x = -boxesW
    b.wordsW = W - 12 + x - 20
    b.kicker:SetWidth(b.wordsW)
    b.title:SetWidth(b.wordsW)
    for i, s in ipairs(LK.BOXES) do
        local n = CreateFrame("Button", nil, b)
        n:SetPoint("TOPLEFT", b, "TOPRIGHT", x + (i - 1) * (bw + 6), -math.floor((h - 5 - bh) / 2))
        n:SetSize(bw, bh)
        LK.Card(n, 8, "bg", 0.92)
        ns.K.Pop(n, 8)
        n.label = ui.Text(n, big and 11 or 10, "muted", "CENTER")
        n.label:SetPoint("TOP", 0, big and -7 or -4)
        n.label:SetText(s[2])
        n.num = ui.Text(n, big and 26 or 19, s[3], "CENTER")
        n.num:SetPoint("TOP", 0, big and -22 or -15)
        n:SetScript("OnClick", function() ns.K.Go(s[4]) end)
        Tip(n, s[2], s[5])
        local Mo = _G.BiSTheme and _G.BiSTheme.Motion
        n.roll = Mo and Mo.Roller(function(v) n.num:SetText(v) end) or nil
        b.boxes[s[1]] = n
    end
    return b
end

function LK.PaintBanner(f, e, signed)
    local b = f and f.banner
    if not b then return end
    local d = ns.Raids and ns.Raids.Data()
    local dates = ns.S.Dates()
    local now = LK.Tonight(e, signed, d, dates)
    local file = LK.Picture(now.raid)
    if b.file ~= file then b.file = file b.pic:SetTexture(LK.PICTURES .. file) end
    local guild = ns.GuildKey()
    if guild and guild:sub(1, 2) == "-|" then guild = nil end        -- no guild: that key is the character's own book
    b.kicker:SetText("BiS GUILD" .. (guild and ("  -  <" .. guild .. ">") or ""))
    b.title:SetText(now.title)
    local v = LK.Numbers(now, d, dates)
    for k, n in pairs(b.boxes) do
        if v[k] == nil then
            n.num:SetText("-")
            if n.roll then n.roll.to, n.last = nil, nil end
        elseif n.last ~= v[k] then
            if n.roll and n.last then n.roll:To(v[k], LK.Now()) b.busy = true
            else
                if n.roll then n.roll:Snap(v[k]) end
                n.num:SetText(v[k])
            end
            n.last = v[k]
        end
    end
end

--- Every frame while the terminal shows (its own OnUpdate): nothing unless a number is rolling.
function LK.Beat(f)
    local b = f.banner
    if not (b and b.busy) then return end
    local t, busy = LK.Now(), false
    for _, n in pairs(b.boxes) do if n.roll and n.last and n.roll:At(t) then busy = true end end
    b.busy = busy
end
