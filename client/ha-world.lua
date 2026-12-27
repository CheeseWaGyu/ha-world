-- HA WORLD: a small platformer injected into Super Mario Bros. (World). For FCEUX 2.8.1.
-- Set Emulation > RAM Init > Fill $00, load the game, open File > Load Lua Script, choose this file, press Start.
-- After about a minute: arrows move, A jumps (keys F), B runs (D), Down uses the block you stand on.
-- Hit a block from below to use it. SELECT (S) switches edit mode: arrows move the box, B picks, A puts or takes.
-- Run bridge.py on this computer to connect it to the HA World app in Home Assistant.
-- The layout is saved to ~/ha-world-layout.txt. It never writes to the game's memory; the ROM is unchanged.
-- The glitch and first loader are Mikola Lysenko's (ratnes), taken from NICE PIPES.

local IMAGE = [[
000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000a5022940f00ce614a514c90a9004a901
8514a613a5024a9001e84a9001ca4a90058a186910aa4a90058a38e910aae0109006e0d0b0028613a502103ea5132000059007a9009d1801f02aa505851820ab
00f027a50518690f851820ab00f01ba217bd1801f004ca10f860a5139d0001a5149d1801e615a513850c60a504186902850f20c200f00aa50418690d850f20c2
0060a50f4a4a4a4a850ea51829f0050ec513602c02202c022010fb608517186504850f203106b00da90f38e517186504850f2031066000000000000000000000
0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000002424242445454747b4b5b6b753545556
5758595a60636467a5a6a7a8abadacae040506070000010303050607010203012236170f2227170f22291a0f2230100f221627183a374f4f3233343536373839
32414243a9018d16404a8d1640a208ad16402903c9012600ad174029014a2603cad0eca50149ff25008502a5008501a5032902f01ba5034a4a4a4a4aaaa5034a
4a4a29039d4004a5034a4a29019d4804600000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
8518290f850fa518c9d0a002a900b034a518200005a000a9009029bd1801c902b007a001a9004c4403aabd460448bd3e04aa68d009bc5001bd54014c4403bc58
01bd5c01851a980a0aaaa5184a4a4a4a4a4a0920851ba51829300a0a8517a50f0a05178517a51b8d0620a5178d0620bd30018d0720bd31018d0720a51b8d0620
a51709208d0620bd32018d0720bd33018d0720a51829e04a4a8517a50f4a0517aaa51829104a4a4a851ba50f2901051ba8a903851b88300b061b061b061a061a
4cb503a51b49ff3d0004051a9d0004a9238d06208a09c08d0620bd00048d07206000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
a217dd0001d005bc1801d005ca10f318603860a50e2000059010bd180138e90290088510e611a50e850c6000000000000000000000000000000000000078d8a2
ff9aa9008d002020d300a9008d0120a21f9500ca10fba24f9d0004ca10faa93f8d0620a9008d0620aabd60018d0720e8e014d0f5a9f0a2009d0002e8d0faa920
8d0620a9008d0620a004a9248d0720e8d0fa88d0f7a9238d0620a9c08d0620a240a9008d0720cad0faa50e200003e60ea50ec9f0d0f3a9788504a9c08505a901
8514850aa9ff850c8516a967851320d300a9008d0320a9028d1440a50cc9ffd015e60da50dc9189004a900850daabd1801f00abd0001a2ff860c200003a9108d
0020a9008d05208d0520a91e8d0120208401a5022920f006a51249018512a512f0062030004c2b062061062081074cce05a50f4a4a4a4a850ea51829f0050e85
0ec9d0b018c91090142000059011bd1801c9029008aabd3e04c902f00238601860a5051869108518a90320dc00a9002a8509f023a5022904f00da50418690885
0f203106201305a5022980f075a9fb8508a90085078509a50718694085079002e608a5083008c9049004a9048508a5061865078506a5086900f04730188519a5
051869108518a90320dc00b02de605c619d0ecf02d8519a605ca8618a504186908850f203106b00fa90320dc00b008c605e619d0e2f00b201305a90085078508
8506a5002903f05ac901f002a900850aa5002940f002a9011869018519e60ba604a50ac901f00de000f039ca86178a186902d00be0f0b02ce886178a18690d85
0fa51748a5058518203106b00aa50518690f851820310668b00a8504c619d0bff002850ba504186908850fa5051869088518203106a50ec516f0058516201305
60a200a509d004a20cd00ca50bf008a2042904f002a208a00098290818650538e901990002bd7401990102a50ac901f002a94029409902028517982904f002a9
08a417f0024908186504488a29030a0aa868990302e8c8c8c8c8c010d0bb60000000000000000000000000000000000000000000000000000000000000000000
]]
local band, bor, bxor, rshift = bit.band, bit.bor, bit.bxor, bit.rshift
local floor = math.floor
local getreg, setreg, readbyte = memory.getregister, memory.setregister, memory.readbyte
local C, Z, V, N = 0x01, 0x02, 0x40, 0x80

local D -- recorded buttons, two hex digits per byte (filled in at the bottom)
local n, p1, p2, i1, i2, strobe, on = -1, 0, 0, 0, 0, 0, false
local TOTAL = 4851
local cur = 0              -- address of the instruction being executed
local pend, npend = {}, 0  -- corrections waiting to be applied, keyed by stack pointer

local function byte(k) return tonumber(D:sub(2 * k + 1, 2 * k + 2), 16) or 0 end

-- What each instruction that can read a controller does with the value it reads.
local KIND = {}
local function kind(name, ...) for _, op in ipairs({...}) do KIND[op] = name end end
kind("LDA", 0xAD, 0xBD, 0xB9, 0xA1, 0xB1)
kind("LDX", 0xAE, 0xBE)
kind("LDY", 0xAC, 0xBC)
kind("LAX", 0xAF, 0xBF, 0xA3, 0xB3)
kind("BIT", 0x2C)
kind("AND", 0x2D, 0x3D, 0x39, 0x21, 0x31)
kind("ORA", 0x0D, 0x1D, 0x19, 0x01, 0x11)
kind("EOR", 0x4D, 0x5D, 0x59, 0x41, 0x51)
kind("ADC", 0x6D, 0x7D, 0x79, 0x61, 0x71)
kind("SBC", 0xED, 0xFD, 0xF9, 0xE1, 0xF1)
kind("CMP", 0xCD, 0xDD, 0xD9, 0xC1, 0xD1)
kind("CPX", 0xEC)
kind("CPY", 0xCC)
-- Stores and no-ops only make a dummy read: the bit is used up, no register changes.
kind("NONE", 0x8D, 0x9D, 0x99, 0x81, 0x91, 0x8C, 0x8E, 0x0C, 0x1C, 0x3C, 0x5C, 0x7C, 0xDC, 0xFC)

local function zn(r) return bor(r == 0 and Z or 0, band(r, N)) end

-- Result of instruction `k` reading `m`, given the registers BEFORE it ran.
-- Returns: new A, new X, new Y (nil = unchanged), mask of affected flags, their new values.
local function effect(k, m, a, x, y, p)
  if k == "LDA" then return m, nil, nil, Z + N, zn(m) end
  if k == "LDX" then return nil, m, nil, Z + N, zn(m) end
  if k == "LDY" then return nil, nil, m, Z + N, zn(m) end
  if k == "LAX" then return m, m, nil, Z + N, zn(m) end
  if k == "AND" then local r = band(a, m); return r, nil, nil, Z + N, zn(r) end
  if k == "ORA" then local r = bor(a, m); return r, nil, nil, Z + N, zn(r) end
  if k == "EOR" then local r = bxor(a, m); return r, nil, nil, Z + N, zn(r) end
  if k == "BIT" then
    return nil, nil, nil, Z + V + N, bor(band(a, m) == 0 and Z or 0, band(m, V + N))
  end
  if k == "ADC" or k == "SBC" then
    if k == "SBC" then m = 255 - m end -- A - M - (1 - C) == A + ~M + C
    local s = a + m + band(p, C)
    local r = band(s, 0xFF)
    local f = zn(r)
    if s > 0xFF then f = f + C end
    if band(bxor(a, r), bxor(m, r), 0x80) ~= 0 then f = f + V end
    return r, nil, nil, C + Z + V + N, f
  end
  if k == "CMP" or k == "CPX" or k == "CPY" then
    local reg = (k == "CMP" and a) or (k == "CPX" and x) or y
    local f = zn(band(reg - m, 0xFF))
    if reg >= m then f = f + C end
    return nil, nil, nil, C + Z + N, f
  end
  return nil, nil, nil, 0, 0
end

-- The CPU is reading a controller port. `v` is what FCEUX itself is about to return.
local function serve(v, b)
  local op = readbyte(cur)
  local k = KIND[op]
  if not k then error(string.format("unsupported opcode $%02X reads a controller at $%04X", op, cur)) end
  if k == "NONE" then return end
  local m = bor(band(v, 0xFE), b)
  if m == v then return end -- FCEUX already returns the right value
  local a, x, y, mask, f = effect(k, m, getreg("a"), getreg("x"), getreg("y"), getreg("p"))
  local s = getreg("s")
  if not pend[s] then npend = npend + 1 end
  pend[s] = { pc = getreg("pc"), a = a, x = x, y = y, mask = mask, f = f }
end

local function read1(_, _, v)
  if not on then return end
  local b = i1 > 7 and 1 or band(rshift(p1, 7 - i1), 1)
  i1 = i1 + 1
  serve(v, b)
end

local function read2(_, _, v)
  if not on then return end
  local b = i2 > 7 and 1 or band(rshift(p2, 7 - i2), 1)
  i2 = i2 + 1
  serve(v, b)
end

local function wrote(_, _, v)
  v = band(v, 1)
  if strobe == 1 and v == 0 and on then
    n = n + 1; p1, p2, i1, i2 = byte(2 * n), byte(2 * n + 1), 0, 0
    if n >= TOTAL then on = false end -- loaded: hand the controllers back
  end
  strobe = v
end

-- Runs before every instruction. A correction is applied when execution reaches the
-- instruction after the read, at the same stack depth (so an interrupt in between is safe).
local function step(addr)
  cur = addr
  if npend == 0 then return end
  local s = getreg("s")
  local c = pend[s]
  if not c or c.pc ~= addr then return end
  pend[s], npend = nil, npend - 1
  if c.a then setreg("a", c.a) end
  if c.x then setreg("x", c.x) end
  if c.y then setreg("y", c.y) end
  setreg("p", bor(band(getreg("p"), 0xFF - c.mask), c.f))
end

-- The CPU fetches the reset vector: same as Mesen's "reset" event.
local function start()
  n, p1, p2, i1, i2, strobe, on = -1, 0, 0, 0, 0, 0, true
  pend, npend = {}, 0
end


---------------------------------------------------------------- layout (saved next to your home folder)
local LAYOUT = (os.getenv("HOME") or ".") .. "/ha-world-layout.txt"
local function unhex(s) local t = {} for h in s:gsub("%s", ""):gmatch("..") do t[#t + 1] = tonumber(h, 16) end return t end

local function loadLayout()
  local f = io.open(LAYOUT, "r")
  if not f then return nil end
  local s = f:read("*a"):gsub("%s", "")
  f:close()
  if #s == 96 and not s:find("[^0-9a-f]") then return unhex(s) end
end

-- The first 3955 controller strobes (the glitch and the first loader) are not part of this file.
-- They are read from your own copy of nice-pipes.lua, kept next to this script or in <home>/ha-world.
local function readPrefix()
  local here = debug.getinfo(1, "S").source:match("^@(.*[/\\])") or ""
  local home = os.getenv("USERPROFILE") or os.getenv("HOME") or "."
  local f = io.open(here .. "nice-pipes.lua", "rb") or io.open(home .. "/ha-world/nice-pipes.lua", "rb")
  if not f then error("Put nice-pipes.lua next to this script, or in " .. home .. "/ha-world") end
  local text = f:read("*a")
  f:close()
  local a = text:find("D = [[", 1, true)
  local b = a and text:find("]]", a + 6, true)
  local d = b and text:sub(a + 6, b - 1):gsub("%s+", "")
  local sum, k = 0, 0
  if d and #d >= 15820 then
    d = d:sub(1, 15820)
    for h in d:gmatch("..") do sum = (sum + (k % 251 + 1) * (tonumber(h, 16) or 0)) % 1000000007; k = k + 1 end
  end
  if sum ~= 26370574 then error("This nice-pipes.lua is not the version this script was made for") end
  return d
end

-- The buttons the loader receives: the recorded run, then our program (pages 0,1,2,3,5,6,7, each byte XOR $C0).
local function build()
  local image, layout = unhex(IMAGE), loadLayout()
  if layout then for i = 1, 48 do image[0x100 + i] = layout[i] end end
  local t = { readPrefix() }
  for _, page in ipairs({ 0, 1, 2, 3, 5, 6, 7 }) do
    for i = 1, 256 do t[#t + 1] = string.format("%02x", bxor(image[page * 256 + i], 0xC0)) end
  end
  D = table.concat(t)
end

---------------------------------------------------------------- Home Assistant, through bridge.py
-- The bridge writes state.txt; we drop one small file per command. Both live in <home>/ha-world.
local DIR = (os.getenv("USERPROFILE") or os.getenv("HOME") or ".") .. "/ha-world/"
local SWITCH, COVER, SCENE, SENSOR = 0, 1, 2, 3
local entities = {} -- [1..8], filled from the bridge
local status, online, lastMsg, clock, commandNo = "bridge offline", false, nil, 0, 0
local notice, noticeFrames = "", 0

local function say(text) notice, noticeFrames = text, 150; print(text) end

local function split(line)
  local t = {}
  for field in (line .. "|"):gmatch("([^|]*)|") do t[#t + 1] = field end
  return t
end

local function refresh()
  local f = io.open(DIR .. "state.txt", "r")
  local text = f and f:read("*a")
  if f then f:close() end
  if not text then return end
  if not text:find("\nEND") then return end -- half written
  local lines = {}
  for line in text:gmatch("[^\r\n]+") do lines[#lines + 1] = line end
  local head = split(lines[1] or "")
  if head[1] ~= "HAW1" then return end
  local fresh = math.abs(os.time() - (tonumber(head[2]) or 0)) <= 5
  local was = status
  status = fresh and head[3] or "bridge offline"
  online = status == "ok"
  if status ~= was then say(online and "HA connected" or "HA: " .. status) end
  if lastMsg and head[4] ~= lastMsg and head[5] ~= "" then say("HA: " .. head[5]) end
  lastMsg = head[4]
  if not online then
    for _, e in pairs(entities) do e.on, e.available = false, false end
    return
  end
  local next = {}
  for i = 2, #lines - 1 do
    local p = split(lines[i])
    local slot, kind = tonumber(p[1]), tonumber(p[3])
    if slot and kind and slot >= 0 and slot < 8 then
      local e = { key = p[2], kind = kind, on = p[4] == "1", available = p[5] == "1", name = p[6], value = p[7] or "" }
      local old = entities[slot + 1]
      if kind == SCENE then e.on, e.timer = old and old.on or false, old and old.timer
      elseif old and old.key == e.key and old.available and e.available and old.on ~= e.on and kind ~= SENSOR then
        say(e.name .. (kind == COVER and (e.on and " opened" or " closed") or (e.on and " ON" or " OFF")))
      end
      next[slot + 1] = e
    end
  end
  entities = next
end

local function command(slot, key)
  commandNo = commandNo + 1
  local name = string.format("%scmd-%d-%04d", DIR, os.time(), commandNo % 10000)
  local f = io.open(name .. ".tmp", "w")
  if not f then return false end
  f:write(os.time(), "|", slot, "|", key)
  f:close()
  return os.rename(name .. ".tmp", name .. ".txt")
end

local function activate(slot)
  local e = entities[slot + 1]
  if not online then say("HA: " .. status) return end
  if not e then return end
  if not e.available then say(e.name .. " is unavailable")
  elseif e.kind == SENSOR then say(e.name .. ": " .. (e.value ~= "" and e.value or (e.on and "ON" or "OFF")))
  elseif command(slot, e.key) then
    if e.kind == SCENE then e.on, e.timer = true, 60; say("Scene: " .. e.name) end
  else say("cannot write to " .. DIR) end
end

local function update()
  clock = clock + 1
  if clock % 20 == 1 then refresh() end
  for _, e in pairs(entities) do
    if e.timer then e.timer = e.timer - 1; if e.timer <= 0 then e.on, e.timer = false, nil end end
  end
end

---------------------------------------------------------------- talking to the game
local BUTTONS = { "A", "B", "select", "start", "up", "down", "left", "right" } -- bit 7 first
local function sendPort2(value)
  local pad = {}
  for i, name in ipairs(BUTTONS) do pad[name] = band(value, rshift(0x80, i - 1)) ~= 0 end
  joypad.set(2, pad)
end

local ready, seenReq, seenEdit, slot = 0, 0, 0, 0

local function saveLayout()
  local f = io.open(LAYOUT, "w")
  if not f then say("cannot save " .. LAYOUT) return end
  for i = 0, 47 do f:write(string.format("%02x", readbyte(0x100 + i))) end
  f:close()
end

local function label(item)
  if item == 1 then return "Brick" end
  local e = entities[item - 1]
  if not e then return nil end
  if not e.available then return e.name .. "?" end
  return e.value ~= "" and e.name .. " " .. e.value or e.name
end

local function draw()
  local editing, cursor, item = readbyte(0x12) == 1, readbyte(0x13), readbyte(0x14)
  for i = 0, 23 do
    local pos, it = readbyte(0x100 + i), readbyte(0x118 + i)
    if it >= 2 and label(it) then
      local x, y = (pos % 16) * 16, floor(pos / 16) * 16
      gui.text(math.min(x, 256 - 6 * #label(it)), y - 8, label(it))
    end
  end
  if editing then
    local x, y = (cursor % 16) * 16, floor(cursor / 16) * 16
    gui.box(x, y, x + 15, y + 15, "clear", "white")
    gui.text(4, 216, "EDIT  B: " .. (label(item) or "?") .. "  A: put/take")
  else
    gui.text(4, 216, noticeFrames > 0 and notice or online and "SELECT: edit" or "HA: " .. status)
  end
end

local function world()
  if readbyte(0x53D) ~= 0x78 or readbyte(0x53E) ~= 0xD8 then ready = 0 return end
  ready = ready + 1
  if ready < 10 then seenReq, seenEdit = readbyte(0x11), readbyte(0x15) return end
  update()
  if readbyte(0x11) ~= seenReq then seenReq = readbyte(0x11); activate(readbyte(0x10)) end
  if readbyte(0x15) ~= seenEdit then seenEdit = readbyte(0x15); saveLayout() end
  slot = slot % 8 + 1
  local e = entities[slot]
  sendPort2((slot - 1) * 32 + (e and e.kind * 8 + (e.on and 4 or 0) or 0) + 2)
  if noticeFrames > 0 then noticeFrames = noticeFrames - 1 end
  draw()
end

build()
memory.registerexec(0x0000, 0x10000, step)
memory.registerwrite(0x4016, wrote)
memory.registerread(0x4016, read1)
memory.registerread(0x4017, read2)
memory.registerread(0xFFFC, start)

emu.frameadvance()
emu.softreset()
while true do
  if not on and n >= TOTAL then world() end
  emu.frameadvance()
end
