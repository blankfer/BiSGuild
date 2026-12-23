--[[
  BiSTheme / Motion.lua  --  SMALL MOTIONS every BiS window shares, built once (Arn, 16 Dec 2026: the motion ten,
  "Let's use these from now on"; 17 Dec: the UI/UX tip videos - pulse to confirm, Doherty's 400 ms).

  No frame of its own and no OnUpdate: the window that uses a motion already has a loop (a game's tick, a
  window's paint) and hands it the time - its own clock, so a paused game pauses its motions too and a test
  drives them exactly. Every motion writes to the client only when what it shows changes.

    local Mo = BiSTheme.Motion

    ROLLING NUMBER - a number counts up (or down) to its new value instead of jumping:
      local ro = Mo.Roller(function(n) box:SetText(n) end)   -- secs optional, Mo.ROLL by default
      ro:To(kills, now)          -- the first value shows at once; later ones roll from what is shown
      ro:Snap(0)                 -- straight there (a new run must not roll 300 down to 0)
      ro:At(now)                 -- every frame: true while it rolls

    PULSE - something you just took swells a little and settles (pulse to confirm):
      local pu = Mo.Pulse()      -- secs, k optional (Mo.PULSE, Mo.PULSE_K)
      pu:Go(now)
      local k = pu:At(now)       -- 1 when still; the window sizes its icon by k

    STACK - short lines that pile up instead of wiping each other: the newest on top, the older ones slide down
    and dim, each fades out after its time (stage the focus):
      local st = Mo.Stack({ make = function(i) return fontString end, rel = board, point = "TOP", relPoint = "TOP",
                            x = 0, y = -26, gap = 18, max = 3, hold = 3, fade = 0.5 })
      st:Push("Your archer has fallen", now)   -- the same line again only starts its clock again
      st:At(now)                 -- every frame: true while anything shows
      st:Clear()
      st.rows[1].fs              -- the newest line's font string

  SELF-GUARDED like the other kit files: newest MOTION_MINOR wins. Canon here; _bisdev/sync.ps1 copies it out.
]]
BiSTheme = BiSTheme or {}
local T = BiSTheme
if (T.MOTION_MINOR or 0) >= 1 then return end
T.MOTION_MINOR = 1

local Mo = {}
T.Motion = Mo

Mo.ROLL = 0.4          -- a number's roll, seconds (Doherty: under 400 ms reads as instant AND seen)
Mo.PULSE = 0.3         -- a pulse, seconds
Mo.PULSE_K = 1.25      -- how big a pulse swells at its top
Mo.IN = 0.15           -- a stack line fades and slides in over this
Mo.DIM = 0.25          -- each older stack line this much dimmer

local floor, min, max, sin, pi = math.floor, math.min, math.max, math.sin, math.pi

--- Ease out (cubic): fast at first, settling at the end. t in 0..1.
function Mo.Out(t)
  t = min(1, max(0, t))
  local u = 1 - t
  return 1 - u * u * u
end

--------------------------------------------------------------------
-- ROLLING NUMBER
--------------------------------------------------------------------
local Roller = {}
Roller.__index = Roller

function Mo.Roller(set, secs)
  return setmetatable({ set = set, secs = secs or Mo.ROLL }, Roller)
end

function Roller:Put(v)
  local s = v == self.to and v or floor(v + 0.5)
  if s ~= self.shown then
    self.shown = s
    self.set(s)
  end
end

function Roller:Snap(v)
  v = tonumber(v)
  if v == nil then return end
  self.from, self.to, self.cur, self.t0 = v, v, v, nil
  self:Put(v)
end

function Roller:To(v, now)
  v = tonumber(v)
  if v == nil or v == self.to then return end
  if self.shown == nil then return self:Snap(v) end
  self.from, self.to, self.t0 = self.cur or self.shown, v, now or 0
end

function Roller:At(now)
  if not self.t0 then return false end
  local f = ((now or 0) - self.t0) / self.secs
  if f >= 1 - 1e-9 then
    self.cur, self.t0 = self.to, nil
    self:Put(self.to)
    return false
  end
  self.cur = self.from + (self.to - self.from) * Mo.Out(f)
  self:Put(self.cur)
  return true
end

--------------------------------------------------------------------
-- PULSE
--------------------------------------------------------------------
local Pulse = {}
Pulse.__index = Pulse

function Mo.Pulse(secs, k)
  return setmetatable({ secs = secs or Mo.PULSE, k = k or Mo.PULSE_K }, Pulse)
end

function Pulse:Go(now) self.t0 = now or 0 end

function Pulse:At(now)
  if not self.t0 then return 1 end
  local f = ((now or 0) - self.t0) / self.secs
  if f >= 1 - 1e-9 or f < 0 then self.t0 = nil return 1 end
  return 1 + (self.k - 1) * sin(pi * f)
end

function Pulse:Busy() return self.t0 ~= nil end

--------------------------------------------------------------------
-- STACK
--------------------------------------------------------------------
local Stack = {}
Stack.__index = Stack

function Mo.Stack(o)
  local st = setmetatable({ o = o, rows = {}, gap = o.gap or 18, max = o.max or 3, hold = o.hold or 3,
                            fade = o.fade or 0.5 }, Stack)
  for i = 1, st.max do
    local fs = o.make(i)
    fs:Hide()
    st.rows[i] = { fs = fs }
  end
  return st
end

-- each row: text, born, r/g/b; the slide = how far above its slot the stack still is (a new line pushed it)
function Stack:Push(text, now, r, g, b)
  local rows = self.rows
  now = now or 0
  local top = rows[1]
  if top.text == text and top.born and now - top.born < self.hold + self.fade then
    top.born = now                       -- the same line again: its clock again, no copy of it
    return
  end
  for i = #rows, 2, -1 do
    local a, p = rows[i], rows[i - 1]
    a.text, a.born, a.r, a.g, a.b = p.text, p.born, p.r, p.g, p.b
  end
  top.text, top.born, top.r, top.g, top.b = text, now, r, g, b
  self.pushed = now
  return true
end

function Stack:Clear()
  for _, w in ipairs(self.rows) do
    w.text, w.born = nil, nil
    w.said, w.alpha, w.y, w.on = nil, nil, nil, false
    w.fs:Hide()
  end
  self.pushed = nil
end

function Stack:At(now)
  now = now or 0
  local o, any = self.o, false
  local slide = 0
  if self.pushed then
    local f = (now - self.pushed) / Mo.IN
    if f >= 1 then self.pushed = nil else slide = self.gap * (1 - Mo.Out(f)) end
  end
  for i, w in ipairs(self.rows) do
    local a = 0
    if w.born then
      local age = now - w.born
      local life = self.hold + self.fade
      if age >= life then
        w.text, w.born = nil, nil
      else
        a = min(1, (self.hold + self.fade - age) / self.fade) * (1 - Mo.DIM * (i - 1))
        if i == 1 then a = a * min(1, age / Mo.IN) end
      end
    end
    local fs = w.fs
    if not w.born then
      if w.on then w.on, w.alpha = false, nil fs:Hide() end
    else
      any = true                         -- a line that is fading in is shown at once, from alpha 0
      if w.said ~= w.text or w.r ~= w.saidR then
        w.said, w.saidR = w.text, w.r
        fs:SetText(w.text)
        if w.r then fs:SetTextColor(w.r, w.g, w.b, 1) elseif o.color then fs:SetTextColor(o.color[1], o.color[2], o.color[3], 1) end
      end
      a = floor(a * 50 + 0.5) / 50
      if w.alpha ~= a then
        w.alpha = a
        fs:SetAlpha(a)
      end
      if not w.on then w.on = true fs:Show() end
      local y = floor((o.y or 0) - (i - 1) * self.gap + slide + 0.5)
      if w.y ~= y then
        w.y = y
        fs:ClearAllPoints()
        fs:SetPoint(o.point or "TOP", o.rel, o.relPoint or o.point or "TOP", o.x or 0, y)
      end
    end
  end
  return any
end
