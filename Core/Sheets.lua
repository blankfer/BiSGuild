--[[
  BiSGuild :: Core/Sheets.lua (ns.Sheets = SH) - the CLA and RPB sheets in the game (23 Dec 2026).

  Arn, 23 Dec: "Ai generated chat is working on the cla and rpb we can weave this into bis guild". The guild bot runs the
  real RCE sheets (made by Shariva, Forever version by Bl4ut0) after a raid; dev/sheetpack.py packs the FINISHED tables into
  Data/Sheets.lua. Two words in the RAIDS tab, CLA and RPB, open the sheets of the night picked there, cell for cell: the
  sheet's own colours, frozen names, merged cells, notes on hover, its tabs along the bottom.

  THE FILE IS NOT COPIED INTO THE BOOK (Data/Raids.lua is): 60 KB a raid, and only the PC with BiSBox has it. Without the
  file the two words are not there.

  ONE SHEET IS OPEN AT A TIME: a sheet stays packed text until somebody looks at it (SH.Open: C_EncodingUtil's base64, zlib and
  JSON), and only the cells on show have regions. Scrolling goes by whole rows and columns. Nothing runs per frame but a drag.
]]
local ADDON, ns = ...

local K = ns.K
local SH = {}
ns.Sheets = SH

SH.CREDIT = "RCE sheets: made by Shariva, Forever version by Bl4ut0"
SH.HEAD_H, SH.TABS_H, SH.BAR = 20, 20, 4
SH.ZOOMS = { 0.6, 0.7, 0.8, 0.9, 1, 1.15, 1.3, 1.5 }
SH.MIN_FONT = 9
SH.KINDS = { "cla", "rpb" }
-- what is looked at, the same in the tab and in the big window
SH.view = { kind = "cla", tab = { cla = 1, rpb = 1 }, row = 0, col = 0 }

local function rgb(name) return ns.T.rgb(name) end
local function plain(v)
    if v == nil then return nil end
    if issecretvalue then
        local ok, secret = pcall(issecretvalue, v)
        if not ok or secret then return nil end
    end
    return v
end

--------------------------------------------------------------------
-- the file
--------------------------------------------------------------------

--- The raids with sheets, or an empty list: valid, and this guild's.
function SH.Sets()
    local d = _G.BiSGuildSheets
    if type(d) ~= "table" or d.v ~= 1 or type(d.sets) ~= "table" then return {} end
    if d.guild ~= nil and d.guild ~= ns.GuildKey() then return {} end
    return d.sets
end

function SH.Any() return #SH.Sets() > 0 end

local function codeOf(night) return type(night) == "table" and type(night.report) == "string" and night.report:match("(%w+)/*$") or nil end

--- A night's sheets: its report's, and of a report with two raids the one of this raid.
function SH.For(night)
    local code = codeOf(night)
    if not code then return nil end
    local whole
    for _, s in ipairs(SH.Sets()) do
        if s.code == code then
            if s.zone == night.raid then return s end
            if (s.zone or "") == "" then whole = s end
        end
    end
    return whole
end

--- One packed sheet, opened: the table with its running widths and heights, or nil and a word why.
function SH.Open(z)
    if type(z) ~= "string" then return nil, "this sheet is empty" end
    if SH.got and SH.got.z == z then return SH.got end
    local E = _G.C_EncodingUtil
    if not (E and E.DecodeBase64 and E.DecompressString and E.DeserializeJSON) then return nil, "this game version cannot unpack the sheets" end
    local zlib = _G.Enum and Enum.CompressionMethod and Enum.CompressionMethod.Zlib or 1
    local ok, o = pcall(function() return E.DeserializeJSON(E.DecompressString(E.DecodeBase64(z), zlib)) end)
    if not ok or type(o) ~= "table" or type(o.t) ~= "table" or type(o.c) ~= "table" then return nil, "this sheet could not be unpacked" end
    o.z, o.X, o.Y, o.slim = z, { 0 }, { 0 }, { 0 }
    for i, w in ipairs(o.c) do
        o.X[i + 1] = o.X[i] + w
        -- the tab has no room for the staying columns that are all but empty (the sheet's own settings): folded there
        local filled, below = 0, 0
        if i <= o.f[2] then
            for k = o.f[1] + 1, #o.t do
                below = below + 1
                if type(o.t[k][i]) == "table" then filled = filled + 1 end
            end
        end
        o.slim[i + 1] = o.slim[i] + ((i <= o.f[2] and filled < below * 0.1) and 0 or w)
    end
    for i, h in ipairs(o.r) do o.Y[i + 1] = o.Y[i] + h end
    -- a merged cell lives in its first cell; the others point to it
    o.own, o.under = {}, {}
    for _, m in ipairs(o.m) do
        o.own[m[1] * 1000 + m[2]] = m
        for r = m[1], m[3] do
            for c = m[2], m[4] do if r ~= m[1] or c ~= m[2] then o.under[r * 1000 + c] = m end end
        end
    end
    -- a style's colours as numbers, once
    for _, s in ipairs(o.s) do
        local function num(h) return h and { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255 } end
        local b = num(s.b)
        s.bg, s.ink = b, num(s.c)
        -- no line of its own: the grid's grey on white, else a darker shade of the ground
        local line = s.b == "ffffff" and { 0.88, 0.88, 0.88 } or { b[1] * 0.9, b[2] * 0.9, b[3] * 0.9 }
        s.right, s.below = num(s.e) or line, num(s.g) or line
    end
    SH.got = o                                        -- one kept: the next one takes its place
    return o
end

--------------------------------------------------------------------
-- which night, which sheet
--------------------------------------------------------------------

--- The night picked on RAIDS and the nights that have sheets (newest first, as RAIDS lists them).
function SH.Night()
    local RT = ns.RaidsTab
    local src = RT.Source()
    local i = RT.Picked(src)
    return src.nights[i], src.nights, i
end

--- Step to the next night that has sheets (1 = older, -1 = newer). Answers whether there was one.
function SH.Step(by)
    local _, nights, i = SH.Night()
    i = i + by
    while nights[i] do
        if SH.For(nights[i]) then
            ns.RaidsTab.view.id = nights[i].id or ((nights[i].day or "") .. "|" .. (nights[i].raid or ""))
            ns.RaidsTab.view.open = nil
            SH.Home()
            return true
        end
        i = i + by
    end
    return false
end

function SH.Home() SH.view.row, SH.view.col = 0, 0 end
function SH.Pick(kind) if SH.view.kind ~= kind then SH.view.kind = kind SH.Home() end end

local function Zooms()
    BiSGuildDB.sheetZoom = type(BiSGuildDB.sheetZoom) == "table" and BiSGuildDB.sheetZoom or {}
    return BiSGuildDB.sheetZoom
end
function SH.Zoom(v) return tonumber(Zooms()[v.big and "big" or "tab"]) or (v.big and 1 or 0.8) end
function SH.ZoomBy(v, step)
    local z, at = SH.Zoom(v), 1
    for i, x in ipairs(SH.ZOOMS) do if math.abs(x - z) < math.abs(SH.ZOOMS[at] - z) then at = i end end
    Zooms()[v.big and "big" or "tab"] = SH.ZOOMS[math.max(1, math.min(#SH.ZOOMS, at + step))]
end

--------------------------------------------------------------------
-- the viewer: a head line, the sheet, its tabs
--------------------------------------------------------------------

local function Repaint(v) if v.big then SH.Paint(v) else K.Paint() end end

local function Word(v, parent, label, fn)
    local ui = K.ui
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(20, 18)
    b.bg = ui.Round(b, "BACKGROUND", 9)
    ui.Fill(b.bg, "sunken")
    K.Pop(b, 9)
    b.fs = ui.Text(b, 11, "ink", "CENTER")
    b.fs:SetPoint("CENTER", 0, 0)
    b.fs:SetText(label or "")
    b:SetScript("OnClick", function(self) fn(self) Repaint(v) end)
    return b
end
local function Wide(b, pad)
    local w = plain(b.fs:GetStringWidth())
    return math.ceil(type(w) == "number" and w > 0 and w or #(b.fs:GetText() or "") * 7) + pad
end
local function Tone(b, on)
    K.ui.Fill(b.bg, on and "accentSoft" or "sunken")
    b.fs:SetTextColor(rgb(on and "gold" or "ink"))
end

--- The most rows or columns that can be scrolled past: the last ones still fill the room.
local function Most(edge, first, room)
    local n = #edge - 1
    local at = n
    while at > first and edge[n + 1] - edge[at] <= room do at = at - 1 end
    -- `at` is the last one that does NOT fit whole: everything after it does
    if edge[n + 1] - edge[first + 1] <= room then return 0 end
    return math.min(n - first - 1, at - first)
end

--- Where each column starts: the whole sheet in the big window, the empty staying columns folded in the tab.
function SH.Edges(v) return v.big and v.sheet.X or v.sheet.slim end

function SH.Scroll(v, rows, cols)
    SH.view.row = math.max(0, math.min(v.mostR or 0, SH.view.row + rows))
    SH.view.col = math.max(0, math.min(v.mostC or 0, SH.view.col + cols))
    SH.Draw(v)
end

--- A viewer W x H on `parent`, its corner at 0,0. big = the window of its own.
function SH.View(parent, W, H, big)
    local ui = K.ui
    local v = CreateFrame("Frame", nil, parent)
    v:SetPoint("TOPLEFT", 0, 0)
    v:SetSize(W, H)
    v.W, v.H, v.big = W, H, big
    v.newer = Word(v, v, "<", function() SH.Step(-1) end)
    v.older = Word(v, v, ">", function() SH.Step(1) end)
    v.newer:SetPoint("TOPLEFT", 8, 0)
    v.older:SetPoint("TOPLEFT", 32, 0)
    v.night = ui.Text(v, 12, "gold")
    v.night:SetPoint("TOPLEFT", 60, -3)
    v.kinds = {}
    if big then
        for i, kind in ipairs(SH.KINDS) do
            v.kinds[kind] = Word(v, v, kind:upper(), function() SH.Pick(kind) end)
            v.kinds[kind]:SetSize(44, 18)
            v.kinds[kind].bg:Fit()
            v.kinds[kind]:SetPoint("TOPRIGHT", -40 - (2 - i) * 48, 0)
        end
    else
        v.open = Word(v, v, "BIG WINDOW", function() SH.Big() end)
        v.open:SetSize(92, 18)
        v.open.bg:Fit()
        v.open:SetPoint("TOPRIGHT", -8, 0)
    end
    local x = big and -142 or -106
    v.plus = Word(v, v, "+", function() SH.ZoomBy(v, 1) end)
    v.plus:SetPoint("TOPRIGHT", x, 0)
    v.zoomFs = ui.Text(v, 11, "ink2", "CENTER")
    v.zoomFs:SetPoint("TOPRIGHT", x - 22, -4)
    v.zoomFs:SetWidth(36)
    v.minus = Word(v, v, "-", function() SH.ZoomBy(v, -1) end)
    v.minus:SetPoint("TOPRIGHT", x - 60, 0)
    v.how = ui.Text(v, 11, "muted", "RIGHT")
    v.how:SetPoint("TOPRIGHT", x - 90, -4)
    v.how:SetText("wheel: down   Shift + wheel: across   or drag it")
    v.night:SetPoint("RIGHT", v.how, "LEFT", -10, 0)

    -- the sheet's room
    v.aw, v.ah = W - 16, H - SH.HEAD_H - SH.TABS_H - 8
    local area = CreateFrame("Frame", nil, v)
    area:SetPoint("TOPLEFT", 8, -SH.HEAD_H - 2)
    area:SetSize(v.aw, v.ah)
    if area.SetClipsChildren then area:SetClipsChildren(true) end
    local ground = area:CreateTexture(nil, "BACKGROUND")
    ground:SetAllPoints()
    ui.Fill(ground, "sunken")
    v.area = area
    -- four pieces: the rows and columns that stay (corner, top, left) and the part that moves
    v.quads = {}
    for i = 1, 4 do
        local q = CreateFrame("Frame", nil, area)
        q:SetSize(1, 1)
        if q.SetClipsChildren then q:SetClipsChildren(true) end
        q.cells = {}
        v.quads[i] = q
    end
    -- over them: the row under the mouse, and the cells with a note
    v.over = CreateFrame("Frame", nil, area)
    v.over:SetAllPoints()
    v.over:SetFrameLevel((plain(area:GetFrameLevel()) or 1) + 8)
    v.glow = v.over:CreateTexture(nil, "ARTWORK")
    ui.Fill(v.glow, "accent", 0.16)
    v.glow:Hide()
    v.barV, v.barH = v.over:CreateTexture(nil, "OVERLAY"), v.over:CreateTexture(nil, "OVERLAY")
    ui.Fill(v.barV, "accent", 0.7)
    ui.Fill(v.barH, "accent", 0.7)
    v.rowsHit, v.notes = {}, {}
    v.hint = ui.Text(area, 13, "ink2")
    v.hint:SetPoint("TOPLEFT", 16, -20)
    v.hint:SetWidth(v.aw - 32)
    if v.hint.SetWordWrap then v.hint:SetWordWrap(true) end

    area:EnableMouseWheel(true)
    area:SetScript("OnMouseWheel", function(_, delta)
        local n = -3 * (delta or 0)
        if IsShiftKeyDown and IsShiftKeyDown() then SH.Scroll(v, 0, n / 3) else SH.Scroll(v, n, 0) end
    end)
    -- drag the sheet like a map; the script runs only while the button is down
    area:EnableMouse(true)
    area:SetScript("OnMouseDown", function(self)
        local cx, cy = GetCursorPosition()
        local s = plain(self:GetEffectiveScale()) or 1
        local o = v.sheet
        if not (o and plain(cx) and plain(cy)) then return end
        v.from = { cx, cy, s * SH.Zoom(v), SH.Edges(v)[v.fc + SH.view.col + 1], o.Y[v.fr + SH.view.row + 1] }
        self:SetScript("OnUpdate", function() SH.Drag(v) end)
    end)
    local function drop(self) v.from = nil self:SetScript("OnUpdate", nil) end
    area:SetScript("OnMouseUp", drop)
    area:SetScript("OnHide", drop)

    v.tabs = {}
    for i = 1, 10 do
        local b = Word(v, v, "", function(self) SH.view.tab[SH.view.kind] = self.i SH.Home() end)
        b.i = i
        b:Hide()
        v.tabs[i] = b
    end
    return v
end

--- While dragged: the row and column nearest to where the hand has pulled the sheet.
function SH.Drag(v)
    local d, o = v.from, v.sheet
    local cx, cy = GetCursorPosition()
    if not (d and o and plain(cx) and plain(cy)) then return end
    local function near(edge, first, px)
        local at = first + 1
        while at < #edge - 1 and (edge[at] + edge[at + 1]) / 2 < px do at = at + 1 end
        return at - first - 1
    end
    local col = near(SH.Edges(v), v.fc, d[4] - (cx - d[1]) / d[3])
    local row = near(o.Y, v.fr, d[5] + (cy - d[2]) / d[3])
    row, col = math.min(row, v.mostR), math.min(col, v.mostC)
    if row ~= SH.view.row or col ~= SH.view.col then SH.view.row, SH.view.col = row, col SH.Draw(v) end
end

--------------------------------------------------------------------
-- the cells
--------------------------------------------------------------------

local function Cell(q, i)
    local c = q.cells[i]
    if c then return c end
    c = { edge = q:CreateTexture(nil, "BACKGROUND", nil, 0), low = q:CreateTexture(nil, "BACKGROUND", nil, 1),
          bg = q:CreateTexture(nil, "BACKGROUND", nil, 2) }
    q.cells[i] = c
    return c
end

local function Set(tex, x, y, w, h, c)
    if w <= 0 or h <= 0 then tex:Hide() return end
    tex:ClearAllPoints()
    tex:SetPoint("TOPLEFT", x, -y)
    tex:SetSize(w, h)
    tex:SetColorTexture(c[1], c[2], c[3], 1)
    tex:Show()
end

local ALIGN = { c = "CENTER", r = "RIGHT" }
local UPRIGHT = { t = "TOP", m = "MIDDLE" }

--- One cell at x, y in its piece: its ground with a line right and below, and its words.
local function Put(q, i, o, X, r, c, x, y, w, h, z, lastC)
    local cell = Cell(q, i)
    local raw = o.t[r] and o.t[r][c]
    local words = type(raw) == "table" and raw[2] or nil
    local s = o.s[type(raw) == "table" and raw[1] or raw or 1] or o.s[1]
    Set(cell.edge, x, y, w, h, s.right)
    Set(cell.low, x, y + h - 1, w - 1, 1, s.below)
    Set(cell.bg, x, y, w - 1, h - 1, s.bg)
    local fs = cell.fs
    if not words or words == "" then
        if fs then fs:Hide() end
        return type(raw) == "table" and raw[3]
    end
    if not fs then
        fs = q:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cell.fs = fs
    end
    -- like the sheet: long words run over the empty cells beside them and stop at the next filled one
    if not s.w and not s.h and not o.own[r * 1000 + c] then
        local k = c
        while k < lastC and type(o.t[r][k + 1]) == "number" and not o.under[r * 1000 + k + 1] do k = k + 1 end
        w = (X[k + 1] - X[c]) * z
    end
    local size = math.max(SH.MIN_FONT, math.floor(s.z * z + 0.5))
    if cell.size ~= size then
        cell.size = size
        pcall(fs.SetFont, fs, K.FONT, size, "")
        if fs.SetShadowOffset then fs:SetShadowOffset(0, 0) end
    end
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", x + 3, -y)
    fs:SetWidth(math.max(1, w - 6))
    fs:SetHeight(h)
    if fs.SetWordWrap then fs:SetWordWrap(s.w == 1) end
    fs:SetJustifyH(ALIGN[s.h] or "LEFT")
    fs:SetJustifyV(UPRIGHT[s.v] or "BOTTOM")
    fs:SetTextColor(s.ink[1], s.ink[2], s.ink[3])
    fs:SetText(words)
    fs:Show()
    return raw[3]
end

--- The note of a cell: the sheet's words, and for an item the game's own tooltip above them.
function SH.Tip(owner, note)
    local tip = _G.GameTooltip
    if not (tip and note) then return end
    tip:SetOwner(owner, "ANCHOR_RIGHT")
    local item, ench = note:match("Item (%d+)"), note:match("^Enchant (%d+)")
    if item then
        tip:SetHyperlink(("item:%s:%s"):format(item, ench or 0))
        tip:AddLine(" ")
    end
    for line in note:gmatch("[^\n]+") do tip:AddLine(line, 1, 1, 1, true) end
    tip:Show()
end

local function Hit(v, pool, i, level)
    local b = pool[i]
    if b then return b end
    b = CreateFrame("Frame", nil, v.over)
    b:SetFrameLevel((plain(v.over:GetFrameLevel()) or 9) + level)
    b:EnableMouse(true)
    if b.SetMouseClickEnabled then b:SetMouseClickEnabled(false) end           -- the press goes to the sheet: drag
    b:SetScript("OnEnter", function(self)
        v.glow:ClearAllPoints()
        v.glow:SetPoint("TOPLEFT", v.over, "TOPLEFT", 0, -self.rowY)
        v.glow:SetSize(v.aw, self.rowH)
        v.glow:Show()
        if self.note then SH.Tip(self, self.note) end
    end)
    b:SetScript("OnLeave", function(self)
        v.glow:Hide()
        if self.note and _G.GameTooltip then _G.GameTooltip:Hide() end
    end)
    pool[i] = b
    return b
end

--- Draw the cells on show: SH.view.row / col rows and columns past the ones that stay.
function SH.Draw(v)
    local o = v.sheet
    if not o then return end
    local z, X, Y = SH.Zoom(v), SH.Edges(v), o.Y
    local R, C = #o.r, #o.c
    -- what stays put; when that would fill the room, the names alone (one column), or no rows
    local fr, fc = o.f[1], o.f[2]
    if Y[fr + 1] * z > v.ah * 0.6 then fr = 0 end
    while fc > 0 and X[fc + 1] * z > v.aw * 0.6 do fc = fc - 1 end
    v.fr, v.fc = fr, fc
    local left, top = X[fc + 1] * z, Y[fr + 1] * z
    v.mostR, v.mostC = Most(Y, fr, (v.ah - top) / z), Most(X, fc, (v.aw - left) / z)
    local row, col = math.min(SH.view.row, v.mostR), math.min(SH.view.col, v.mostC)
    SH.view.row, SH.view.col = row, col
    local r0, c0 = fr + row + 1, fc + col + 1
    local r1, c1 = r0, c0
    while r1 < R and (Y[r1 + 1] - Y[r0]) * z < v.ah - top do r1 = r1 + 1 end
    while c1 < C and (X[c1 + 1] - X[c0]) * z < v.aw - left do c1 = c1 + 1 end
    local notes = 0
    for i, q in ipairs(v.quads) do
        local down, across = i > 2, i % 2 == 0                      -- 1 corner, 2 top, 3 left, 4 the part that moves
        local ra, rb = down and r0 or 1, down and r1 or fr
        local ca, cb = across and c0 or 1, across and c1 or fc
        local n = 0
        if rb >= ra and cb >= ca then
            local px, py = across and left or 0, down and top or 0
            q:ClearAllPoints()
            q:SetPoint("TOPLEFT", px, -py)
            q:SetSize(math.max(1, math.min((X[cb + 1] - X[ca]) * z, v.aw - px)), math.max(1, math.min((Y[rb + 1] - Y[ra]) * z, v.ah - py)))
            q:Show()
            local drawn = {}
            for r = ra, rb do
                for c = ca, cb do
                    local key = r * 1000 + c
                    local m = o.under[key]
                    local a, b = r, c
                    if m then a, b = m[1], m[2] end
                    -- a merged cell scrolled half away is drawn once, from its own corner
                    if not (m and ((a >= ra and b >= ca) or drawn[m])) then
                        m = m or o.own[key]
                        if m then drawn[m] = true end
                        local x, y = (X[b] - X[ca]) * z, (Y[a] - Y[ra]) * z
                        local w, h = (X[(m and m[4] or b) + 1] - X[b]) * z, (Y[(m and m[3] or a) + 1] - Y[a]) * z
                        if w > 0 and h > 0 then
                            n = n + 1
                            local note = Put(q, n, o, X, a, b, x, y, w, h, z, across and C or fc)
                            local nx, ny = math.max(0, px + x), math.max(0, py + y)
                            local nw, nh = math.min(px + x + w, v.aw) - nx, math.min(py + y + h, v.ah) - ny
                            if note and nw > 2 and nh > 2 then
                                notes = notes + 1
                                local hit = Hit(v, v.notes, notes, 2)
                                hit:ClearAllPoints()
                                hit:SetPoint("TOPLEFT", nx, -ny)
                                hit:SetSize(nw, nh)
                                hit.rowY, hit.rowH, hit.note = ny, nh, note
                                hit:Show()
                            end
                        end
                    end
                end
            end
        else
            q:Hide()
        end
        for k = n + 1, #q.cells do
            local c = q.cells[k]
            c.edge:Hide() c.low:Hide() c.bg:Hide()
            if c.fs then c.fs:Hide() end
        end
    end
    for k = notes + 1, #v.notes do v.notes[k]:Hide() end
    -- the row under the mouse lights up, across the names and the numbers
    local hits = 0
    for _, span in ipairs({ { 1, fr, 0 }, { r0, r1, top } }) do
        for r = span[1], span[2] do
            local y, h = span[3] + (Y[r] - Y[span[1]]) * z, (Y[r + 1] - Y[r]) * z
            h = math.min(h, v.ah - y)
            if h > 1 then
                hits = hits + 1
                local b = Hit(v, v.rowsHit, hits, 1)
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", 0, -y)
                b:SetSize(v.aw, h)
                b.rowY, b.rowH = y, h
                b:Show()
            end
        end
    end
    for k = hits + 1, #v.rowsHit do v.rowsHit[k]:Hide() end
    v.glow:Hide()
    -- the legend lies on the sheet and moves with it
    v.legend = v.legend or {}
    -- (on the staying rows where there are any; in the tab it moves left with the folded columns)
    local lq, ly = v.quads[fr > 0 and 2 or 4], fr > 0 and 0 or Y[r0]
    local fold = o.X[C + 1] - X[C + 1]
    for i = 1, math.max(#(o.d or {}), #v.legend) do
        local d, b = o.d and o.d[i], v.legend[i]
        if d and not b then
            b = CreateFrame("Frame", nil, lq)
            b.edge, b.bg = b:CreateTexture(nil, "BACKGROUND", nil, 0), b:CreateTexture(nil, "BACKGROUND", nil, 1)
            b.fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            v.legend[i] = b
        end
        if d then
            b:SetParent(lq)
            b:SetFrameLevel((plain(lq:GetFrameLevel()) or 2) + 1)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", (d[1] - fold - X[c0]) * z, -(d[2] - ly) * z)
            b:SetSize(d[3] * z, d[4] * z)
            Set(b.edge, 0, 0, d[3] * z, d[4] * z, { 0, 0, 0 })
            Set(b.bg, 1, 1, d[3] * z - 2, d[4] * z - 2, { tonumber(d[5]:sub(1, 2), 16) / 255, tonumber(d[5]:sub(3, 4), 16) / 255, tonumber(d[5]:sub(5, 6), 16) / 255 })
            pcall(b.fs.SetFont, b.fs, K.FONT, math.max(SH.MIN_FONT, math.floor(d[7] * z)), "")
            b.fs:SetTextColor(0, 0, 0)
            b.fs:ClearAllPoints()
            b.fs:SetPoint("LEFT", 5, 0)
            b.fs:SetText(d[6])
            b:Show()
        elseif b then
            b:Hide()
        end
    end
    -- where you are, down and across
    local function bar(tex, most, at, room, whole, upright)
        if most <= 0 then tex:Hide() return end
        local len = math.max(18, room * room / whole)
        local pos = (room - len) * at / most
        tex:ClearAllPoints()
        if upright then tex:SetPoint("TOPRIGHT", 0, -top - pos) tex:SetSize(SH.BAR, len)
        else tex:SetPoint("BOTTOMLEFT", left + pos, 0) tex:SetSize(len, SH.BAR) end
        tex:Show()
    end
    bar(v.barV, v.mostR, row, v.ah - top, math.max(v.ah - top, (Y[R + 1] - Y[fr + 1]) * z), true)
    bar(v.barH, v.mostC, col, v.aw - left, math.max(v.aw - left, (X[C + 1] - X[fc + 1]) * z), false)
end

local function Blank(v, why)
    v.sheet = nil
    for _, q in ipairs(v.quads) do q:Hide() end
    v.over:Hide()
    v.hint:SetText(why)
    v.hint:Show()
end

--- The whole viewer: the night's words, the tabs, the sheet.
function SH.Paint(v)
    local night = SH.Night()
    local set = night and SH.For(night)
    local kind = SH.view.kind
    v.night:SetText(night and ("%s  %s"):format(ns.Team.Day and ns.Team.Day(night.day) or tostring(night.day or ""), night.raid or "") or "")
    v.zoomFs:SetText(("%d%%"):format(math.floor(SH.Zoom(v) * 100 + 0.5)))
    for k, b in pairs(v.kinds) do Tone(b, k == kind) end
    local list = set and set[kind] or {}
    local at = math.max(1, math.min(SH.view.tab[kind] or 1, #list))
    -- the sheet's own tabs, as wide as their words, closer together when they are many
    local words, n = 0, math.min(#list, #v.tabs)
    for i = 1, n do
        v.tabs[i].fs:SetText(list[i].n)
        words = words + Wide(v.tabs[i], 0)
    end
    local pad = n > 0 and math.min(20, math.floor((v.W - 16 - words - (n - 1) * 3) / n)) or 0
    local x = 8
    for i, b in ipairs(v.tabs) do
        if i <= n then
            local w = Wide(b, pad)
            b:ClearAllPoints()
            b:SetPoint("BOTTOMLEFT", x, 2)
            b:SetSize(w, 18)
            b.bg:Fit()
            Tone(b, i == at)
            b:Show()
            x = x + w + 3
        else
            b:Hide()
        end
    end
    if not set then
        return Blank(v, "No sheets for this raid yet.\n\nThe guild bot makes them when the log has been quiet for a while: about 40 minutes after the raid. "
            .. "The arrows go to the raids that have them.")
    end
    local o, why = SH.Open(list[at] and list[at].z)
    if not o then return Blank(v, why) end
    v.hint:Hide()
    v.over:Show()
    v.sheet = o
    SH.Draw(v)
end

--------------------------------------------------------------------
-- the page in the RAIDS tab, and the big window
--------------------------------------------------------------------

function K.BuildSheets(page, bodyH, width)
    page.view = SH.View(page, width or K.W, bodyH)
    return page
end
function K.PaintSheets(p) SH.Paint(p.view) end

--- The window of its own: 1.43 : 1, as tall as the screen comfortably gives. Drag its top edge, Esc closes it.
function SH.Big()
    local f = SH.frame
    if not f then
        local sh = plain(UIParent:GetHeight())
        local H = math.floor(math.max(420, math.min(860, (type(sh) == "number" and sh > 0 and sh or 768) * 0.86)))
        local W = math.floor(H * 1.43)
        f = CreateFrame("Frame", nil, UIParent)
        f:SetSize(W, H)
        f:SetPoint("CENTER", 0, 0)
        f:SetFrameStrata("DIALOG")
        f:SetClampedToScreen(true)
        f:EnableMouse(true)
        f:SetMovable(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", function(self) self:StartMoving() end)
        f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
        ns.Look.Card(f, 10, "bg")
        local inside = CreateFrame("Frame", nil, f)
        inside:SetPoint("TOPLEFT", 0, -8)
        inside:SetSize(W, H - 12)
        f.view = SH.View(inside, W, H - 12, true)
        local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", -2, -2)
        close:SetScript("OnClick", function() f:Hide() end)
        ns.EscKeys(f, function() f:Hide() end)
        SH.frame = f
    end
    f:Show()
    SH.Paint(f.view)
    return f
end
