--[[
  BiSGuild :: Core/Raids.lua - the raid pages' numbers, in the game (17 Dec 2026, step 2 of the raid-pages plan).

  Arn, 17 Dec: "How it works here is how I want it to work in bis guild study hard how we can make it work ui as close
  as possible" - "here" is the bot's raider page and its loot council page. The bot (aigen raid_lua.py) writes the
  pages' own numbers as two Lua files and BiSBox copies them next to Sims.lua; the plan is
  C:\Users\arnol\BiS\handoff-raidpages-to-bisguild.md, the shapes are in handoff-raids-lua.md.

    Data/Raids.lua    BiSGuildRaids   = { v = 1, at, from, guild, phases, mvp, nights, armory, trees }   the raider page
    Data/Council.lua  BiSGuildCouncil = { v = 1, at, from, guild, roster, improve, tips, bosses, loot, ... } officers only

  THE FILES ARE AN IMPORT, THE BOOK IS THE COPY (as Core/Sims.lua): a deploy or a CurseForge update wipes Data/, so a
  valid newer file goes into the guild's book (`ns.Books().raids` / `.council`) once a session and everything reads the
  book. A file of another guild is never taken (`guild` must be the book's own name). Newer `at` wins whole.

  THE COUNCIL PART NEVER LEAVES OFFICER RANKS. It is taken into the book only on an officer's PC, read only while this
  character IS an officer (a demoted officer's book keeps it but shows nothing), and it is never put on the guild
  channel: the guild channel reaches every member's client, and LibBiSComm has no whisper road yet. Officers other than
  the one with BiSBox get it when the lib can whisper (a later step) - until then only the box PC has it.

  SHARING THE RAIDER PART (Share's MOD "GLOG", officers believed; one part per RD.PUMP_GAP, only out of a fight, only
  while Share's and the sims' queues are empty):

    RHAVE |<at>.<nights>                    an officer, with its other HAVE lines (X.Announce)
    RWANT |<at>|<check>,<check>,...         anyone holding older numbers: which nights it already has (check numbers)
    RPART |<at>|<H|N><check>|i|n|<part>     one officer answers: the head (phases, MVP, the night list) and only the
                                            nights somebody asked for. Everyone missing them takes the same parts.

  A night is the unit: once a member has a night it never comes again (its check number is over its packed text, so a
  night the bot changed - parses arrive late from WCL - is a new night). Armory cards and talent trees are not shared
  here (about 160 KB); the Armory card step decides how (one card on request).
]]
local _, ns = ...

local RD = {}
ns.Raids = RD

RD.MAX_PARTS = 250                    -- 50 KB for one payload: a 25-man night with every list is about 20 KB packed
RD.PUMP_GAP = 2.5                     -- seconds between two of our parts (the sims' own gap)
RD.MAX_CHECKS = 25                    -- nights named in one RWANT (7 characters each: the line stays under 250)
RD.out = {}                           -- our parts, waiting their turn

local function plain(v)
    if v == nil then return nil end
    if issecretvalue then
        local ok, secret = pcall(issecretvalue, v)
        if not ok or secret then return nil end
    end
    return v
end
local function int(v) return math.floor(tonumber(v) or 0) end
local function X() return ns.X end
local function Now() return GetTime and GetTime() or 0 end
local function After(t, fn) if C_Timer and C_Timer.After then C_Timer.After(t, fn) end end
local function Fighting() return InCombatLockdown and InCombatLockdown() and true or false end

--------------------------------------------------------------------
-- the files: valid, this guild's, newer
--------------------------------------------------------------------

function RD.Valid(d)
    return type(d) == "table" and d.v == 1 and type(tonumber(d.at)) == "number" and type(d.nights) == "table"
end

function RD.ValidCouncil(d)
    return type(d) == "table" and d.v == 1 and type(tonumber(d.at)) == "number" and type(d.roster) == "table"
end

--- This guild's book and its name, or nil when the client has not named a guild (kept per guild, never guildless).
local function Book()
    if not (IsInGuild and IsInGuild()) then return nil end
    local key = ns.GuildKey()
    if not key or key:sub(1, 2) == "-|" then return nil end
    return ns.Books(), key
end

--- A file names its guild; one that names another guild is somebody else's numbers. No name = the box's own guild.
local function Ours(d, key) return d.guild == nil or d.guild == key end

--- Is this character an officer, as far as the roster says? nil while the roster has not answered yet.
local function Officer()
    local x = X()
    if not (x and x.Me and x.Rank) then return nil end
    local me = x.Me()
    if not me or x.Rank(me) == nil then return nil end
    return x.IsOfficer(me) and true or false
end

--- Data/Raids.lua into the book, once a session. Answers whether it was taken.
function RD.Import()
    local file = _G.BiSGuildRaids
    if file == nil or RD._imported == file then return false end
    local b, key = Book()
    if not (RD.Valid(file) and b) then return false end
    RD._imported = file                                -- looked at once a session, not on every paint
    if not Ours(file, key) then return false end
    local have = b.raids
    if RD.Valid(have) and tonumber(have.at) >= tonumber(file.at) then return false end
    b.raids = file
    RD._checks = nil
    return true
end

--- Data/Council.lua into the book: only on an officer's PC, and only once the roster can say so.
function RD.ImportCouncil()
    local file = _G.BiSGuildCouncil
    if file == nil or RD._councilImported == file then return false end
    local b, key = Book()
    if not (RD.ValidCouncil(file) and b) then return false end
    local officer = Officer()
    if officer == nil then return false end            -- the roster is not in yet: ask again later
    RD._councilImported = file
    if not officer or not Ours(file, key) then return false end
    local have = b.council
    if RD.ValidCouncil(have) and tonumber(have.at) >= tonumber(file.at) then return false end
    b.council = file
    return true
end

--- The raider page's numbers: the book, else a valid file on its own (not in a guild), else nil (the views fall back to
--- the addon's own log reading).
function RD.Data()
    RD.Import()
    local b = Book()
    if b and RD.Valid(b.raids) then return b.raids end
    local file = _G.BiSGuildRaids
    if not b and RD.Valid(file) then return file end
    return nil
end

--- The council page's numbers, for an officer only - never for anyone else, whatever is in the book.
function RD.Council()
    RD.ImportCouncil()
    if not Officer() then return nil end
    local b = Book()
    if b and RD.ValidCouncil(b.council) then return b.council end
    return nil
end

--- One line for /bisg raids and the views: "raids from 2026-12-16 - from aigen, 5 nights".
function RD.Status()
    local d = RD.Data()
    if not d then return "no raid numbers yet - they come from the guild bot (or an officer who has them)" end
    local newest = d.nights[1]
    local day = type(newest) == "table" and newest.day or "?"
    local cards = 0
    for _ in pairs(type(d.armory) == "table" and d.armory or {}) do cards = cards + 1 end
    local line = ("raids from %s - from %s, %d night%s"):format(tostring(day), tostring(d.from or "?"), #d.nights,
        #d.nights == 1 and "" or "s")
    if cards > 0 then line = line .. (", %d armory cards"):format(cards) end
    if RD.Council() then line = line .. ", council numbers (officers only)" end
    return line
end

--------------------------------------------------------------------
-- packing: any table of numbers, strings and true/false as plain ASCII, and back (never through loadstring)
--
--   N<number>;   S<length>:<text>   T   F   [ values ]   { key value ... }
--
-- Text bytes outside space..~ and "%" are written %XX, so a part cut anywhere is still plain ASCII. Keys are sorted, so
-- the same table is the same text - and the same check number - on every PC.
--------------------------------------------------------------------

local function enc(s) return (s:gsub("[^ -$&-~]", function(c) return ("%%%02X"):format(c:byte()) end)) end
local function dec(s) return (s:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)) end
local function num(v)
    if v == math.floor(v) and v > -1e15 and v < 1e15 then return ("%d"):format(v) end
    return ("%.10g"):format(v)
end
local function keyOrder(a, b)
    local ta, tb = type(a), type(b)
    if ta ~= tb then return ta < tb end
    return a < b
end

local function pack(v, out, depth)
    local t = type(v)
    if t == "number" then
        if v ~= v or v == math.huge or v == -math.huge then out[#out + 1] = "N0;" else out[#out + 1] = "N" .. num(v) .. ";" end
    elseif t == "string" then
        local e = enc(v)
        out[#out + 1] = "S" .. #e .. ":" .. e
    elseif t == "boolean" then
        out[#out + 1] = v and "T" or "F"
    elseif t == "table" then
        if depth > 20 then error("too deep") end
        local n, count = #v, 0
        for _ in pairs(v) do count = count + 1 end
        if n > 0 and n == count then
            out[#out + 1] = "["
            for i = 1, n do pack(v[i], out, depth + 1) end
            out[#out + 1] = "]"
        else
            local keys = {}
            for k in pairs(v) do
                local tk = type(k)
                if (tk == "string" or tk == "number") and type(v[k]) ~= "function" then keys[#keys + 1] = k end
            end
            table.sort(keys, keyOrder)
            out[#out + 1] = "{"
            for _, k in ipairs(keys) do
                pack(k, out, depth + 1)
                pack(v[k], out, depth + 1)
            end
            out[#out + 1] = "}"
        end
    else
        out[#out + 1] = "F"                            -- a function or userdata has no place on the wire
    end
end

function RD.Pack(v)
    local out = {}
    pack(v, out, 0)
    return table.concat(out)
end

--- Back to the table, or nil for anything that does not read cleanly to the end.
function RD.Unpack(s)
    if type(s) ~= "string" then return nil end
    local pos, nodes = 1, 0
    local function read(depth)
        if depth > 22 then error("deep") end
        nodes = nodes + 1
        if nodes > 400000 then error("big") end
        local c = s:sub(pos, pos)
        if c == "N" then
            local body, after = s:match("^(%-?[%d%.eE%+%-]+);()", pos + 1)
            local n = tonumber(body)
            if not n then error("number") end
            pos = after
            return n
        elseif c == "S" then
            local len, after = s:match("^(%d+):()", pos + 1)
            len = tonumber(len)
            if not len or after + len - 1 > #s then error("text") end
            local e = s:sub(after, after + len - 1)
            pos = after + len
            return dec(e)
        elseif c == "T" then pos = pos + 1 return true
        elseif c == "F" then pos = pos + 1 return false
        elseif c == "[" then
            pos = pos + 1
            local t = {}
            while s:sub(pos, pos) ~= "]" do
                if pos > #s then error("open") end
                t[#t + 1] = read(depth + 1)
            end
            pos = pos + 1
            return t
        elseif c == "{" then
            pos = pos + 1
            local t = {}
            while s:sub(pos, pos) ~= "}" do
                if pos > #s then error("open") end
                local k = read(depth + 1)
                if type(k) ~= "string" and type(k) ~= "number" then error("key") end
                t[k] = read(depth + 1)
            end
            pos = pos + 1
            return t
        end
        error("byte")
    end
    local ok, v = pcall(read, 0)
    if not ok or pos ~= #s + 1 then return nil end
    return v
end

--- A check number over the text (the same one on every PC).
function RD.Check(text)
    local h = 5381
    for i = 1, #text do h = (h * 33 + text:byte(i)) % 4294967296 end
    return h % 1000000
end

--- Every night's check number, newest first (cached per copy of the numbers).
function RD.Checks(d)
    d = d or RD.Data()
    if not d then return {} end
    if RD._checks and RD._checks.d == d then return RD._checks.list end
    local list = {}
    for i, night in ipairs(d.nights) do list[i] = RD.Check(RD.Pack(night)) end
    RD._checks = { d = d, list = list }
    return list
end

--- The head: everything of the raider page but the nights themselves (named by check number), the armory and trees.
function RD.Head(d)
    return { at = int(d.at), from = d.from, guild = d.guild, phases = d.phases, mvp = d.mvp, nights = RD.Checks(d) }
end

--------------------------------------------------------------------
-- the guild channel
--------------------------------------------------------------------

--- The line an officer adds to its HAVE lines, or "" with nothing to offer.
function RD.HaveLine()
    local d = RD.Data()
    if not d then return "" end
    return ("%d.%d"):format(int(d.at), #d.nights)
end

--- One part at a time: out of a fight, Share's and the sims' queues empty, RD.PUMP_GAP apart.
function RD.Pump()
    if RD._armed or #RD.out == 0 then return end
    RD._armed = true
    After(RD.PUMP_GAP, function()
        RD._armed = false
        local x, lib = X(), _G.LibBiSComm
        if not (x and lib) then wipe(RD.out) return end
        local sims = ns.Sims and ns.Sims.out
        if not Fighting() and #x.out == 0 and not (sims and #sims > 0) then
            local m = table.remove(RD.out, 1)
            lib:SendTo("GUILD", x.MOD, unpack(m))
        end
        RD.Pump()
    end)
end

RD.sent = {}                          -- what went out (or was heard going out) lately: "<at>|<kind><check>" -> time

--- Queue one payload's parts. False when too big to share or already on its way.
function RD.SendPayload(at, tag, value)
    local key = at .. "|" .. tag
    if RD.sent[key] and Now() - RD.sent[key] < 60 then return false end
    local text = RD.Pack(value)
    local chunk = X().CHUNK
    local n = math.max(1, math.ceil(#text / chunk))
    if n > RD.MAX_PARTS then return false end
    RD.sent[key] = Now()
    tag = tag:sub(1, 1) .. RD.Check(text)
    for i = 1, n do RD.out[#RD.out + 1] = { "RPART", at, tag, i, n, text:sub((i - 1) * chunk + 1, i * chunk) } end
    RD.Pump()
    return true
end

--- Answer everyone who asked lately: the head, then each night somebody lacks (newest first).
function RD.Answer()
    local d = RD.Data()
    local need = RD._need
    RD._need = nil
    if not (d and need) or int(d.at) ~= need.at then return false end
    local checks, at = RD.Checks(d), int(d.at)
    RD.SendPayload(at, "H", RD.Head(d))
    for i, night in ipairs(d.nights) do
        if need.nights[checks[i]] then RD.SendPayload(at, "N" .. checks[i], night) end
    end
    return true
end

--- The nights a copy holds or has waiting, as the RWANT list.
local function HeldChecks()
    local list, seen = {}, {}
    local d = RD.Data()
    for _, c in ipairs(d and RD.Checks(d) or {}) do
        if not seen[c] and #list < RD.MAX_CHECKS then list[#list + 1] = c seen[c] = true end
    end
    for c in pairs(RD.pool or {}) do
        if not seen[c] and #list < RD.MAX_CHECKS then list[#list + 1] = c seen[c] = true end
    end
    return list
end

--- A head and all its nights in hand: the new copy goes into the book whole. The Armory cards and trees stay as they
--- were (they are not shared here).
function RD.TryAssemble()
    local head, b = RD.head, Book()
    if not (head and b) then return false end
    local have = b.raids
    if RD.Valid(have) and int(have.at) >= head.at then RD.head = nil return false end
    local mine = {}
    if RD.Valid(have) then
        local checks = RD.Checks(have)
        for i, night in ipairs(have.nights) do mine[checks[i]] = night end
    end
    local nights = {}
    for i, c in ipairs(head.nights) do
        local night = (RD.pool and RD.pool[c]) or mine[c]
        if not night then return false end
        nights[i] = night
    end
    b.raids = { v = 1, at = head.at, from = head.from, guild = head.guild, phases = head.phases, mvp = head.mvp,
                nights = nights, armory = have and have.armory, trees = have and have.trees }
    RD.head, RD.pool, RD._checks = nil, nil, nil
    if RD.OnChange then RD.OnChange() end
    return true
end

local H = ns.X and ns.X.handlers
if H then
    H.RHAVE = function(sender, line)
        local x = X()
        if not x.IsOfficer(sender) or type(line) ~= "string" then return end
        local at = tonumber(line:match("^(%d+)%.%d+$"))
        if not at then return end
        local d = RD.Data()
        if d and int(d.at) >= at then return end
        if RD._asked and RD._asked.at == at and Now() - RD._asked.t < 90 then return end
        RD._asked = { at = at, t = Now() }
        After(2 + math.random() * 4, function() x.Send("RWANT", at, table.concat(HeldChecks(), ",")) end)
    end
    H.RWANT = function(sender, at, list)
        local x = X()
        at = tonumber(at)
        if not at then return end
        RD._asked = { at = at, t = Now() }              -- somebody asked: the answer goes to all
        local d = RD.Data()
        if not d or int(d.at) ~= at or not x.IsOfficer(x.Me()) then return end
        local held = {}
        for c in tostring(list or ""):gmatch("%d+") do held[tonumber(c)] = true end
        local need = RD._need
        if not (need and need.at == at) then need = { at = at, nights = {} } RD._need = need end
        for _, c in ipairs(RD.Checks(d)) do if not held[c] then need.nights[c] = true end end
        if RD._answering then return end
        RD._answering = true
        After(1 + math.random() * 3, function()
            RD._answering = false
            RD.Answer()
        end)
    end
    RD.inbox = {}
    H.RPART = function(sender, at, tag, i, n, part)
        local x = X()
        at, i, n = tonumber(at), tonumber(i), tonumber(n)
        local kind, check = tostring(tag or ""):match("^([HN])(%d+)$")
        check = tonumber(check)
        if not (at and kind and check and i and n and i >= 1 and i <= n and n <= RD.MAX_PARTS) or type(part) ~= "string" then
            return
        end
        if not x.IsOfficer(sender) then return end
        -- another officer is sending this one: we need not (the night's own key, as RD.SendPayload writes it)
        RD.sent[at .. "|" .. (kind == "H" and "H" or ("N" .. check))] = Now()
        local d = RD.Data()
        if d and int(d.at) >= at then return end      -- we already hold these numbers or newer
        local key = sender .. "|" .. at .. "|" .. tag
        local buf = RD.inbox[key]
        if not buf or buf.n ~= n then buf = { n = n, got = 0, parts = {} } RD.inbox[key] = buf end
        if not buf.parts[i] then buf.got = buf.got + 1 end
        buf.parts[i] = part
        if buf.got < n then return end
        RD.inbox[key] = nil
        local text = table.concat(buf.parts)
        if RD.Check(text) ~= check then return end
        local v = RD.Unpack(text)
        if type(v) ~= "table" then return end
        if kind == "N" then
            RD.pool = RD.pool or {}
            RD.pool[check] = v
        else
            if type(v.nights) ~= "table" or int(v.at) ~= at then return end
            for _, c in ipairs(v.nights) do if type(c) ~= "number" then return end end
            if not (RD.head and RD.head.at >= at) then RD.head = v end
        end
        RD.TryAssemble()
    end
end

--------------------------------------------------------------------
-- the import moments: login, and the roster answering (the council part waits for it)
--------------------------------------------------------------------

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("GUILD_ROSTER_UPDATE")
ev:SetScript("OnEvent", function()
    RD.Import()
    RD.ImportCouncil()
    -- the council file has had its answer (taken or refused): the roster no longer matters here
    if RD._councilImported or _G.BiSGuildCouncil == nil then ev:UnregisterEvent("GUILD_ROSTER_UPDATE") end
end)
