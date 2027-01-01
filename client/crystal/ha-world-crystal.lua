-- HA WORLD for Pokemon Crystal (English) - sandbox, for mGBA 0.11.
-- DEVELOPMENT SHORTCUT: this writes the program straight into RAM and jumps to it.
-- Stand somewhere outdoors or in a room, close all menus, then load this file in Tools > Scripting.
-- Arrows: first press turns, next press walks. Placed objects block the way.
-- PLAY (red frame):    A uses the object in front, START builds.
-- BUILD (yellow):      A places the brush in front (same thing again: tidy away),
--                      B picks a look, SELECT links entity 1-8, START plays.
-- PICK (blue):         A takes the look, SELECT takes it as the ON look only, B cancels.
-- The garden is saved per starting screen in ~/ha-world/. Reset the game to go back.

-- BEGIN GENERATED (src/crystal/build.py)
local CODE = [[
f331f0cff040cb7f2806f044fe9038faf040ea18ceafe040e0262100ce011800
cd94c42100c8016801cd94c4cd00c10e0006002100c80971215ac809710c79fe
5a20ee3e2cea0bcecdb2c22100fe06282afe4c200f7efe48200a2c2c7ee60fea
0dce18062c2c2c0520e62100fe01a000afcd94c4e04f21f087119ec406081a13
22220520f9afe042e0430e00c579cd50c1c10c79fe5a20f43e01ea0ace3e82e0
40f044fe9030faf044fe9038facdc8c1fa04cefe02fa09ce2807fa0ecefe5a30
03cd50c10604c5fa08ce3cfe5a3801afea08cecd50c1c10520eccd05c3cd60c4
18bf78e61f6f2600292929292979e61fb56ffa18cecb5f3e9828023e9c8467c9
1100c5f042cb3fcb3fcb3f473e09f5f043cb3fcb3fcb3f4f3e0af5afcd34c13e
01cd34c10c0cf13d20f00404f13d20deafe04fc9e04fcd49c10ccd49c10d04cd
49c10ccd49c10d05c9cde2c07e1213c94f0600fa04cefe0279282421b4c8097e
a7280c3d5f16002110ce19cb561806210ec909cb462100c82803215ac8097e6f
26002929291100c519e5791600fe0a3805d60a1418f7875f7a0f0fe6c0b35f7a
cb3fcb3fc69857e1afcdb5c13e01cdb5c1afe04fc9e04fd52a121c2a127bc61f
5f2a121c2a12d1c92100fefa04cefe022808cd5bc2fa0ece180daf011000cd94
c42110fefa09ce2110fefe5a3809af011000cd94c4181fcd33c23e071e00cd49
c23e271e00cd49c23e471e08cd49c23e671e08cd49c23ebee06afa04ce111f00
a728093d11ff03280311007c7be06b7ae06bc90610fe0a380ad60a4f78c61047
7918f2cb37c6084fc95778832279cb6a2802c608223e7f227a22c9fa0bcecd33
c278d60447fa0ccefe03280987875ffa0dce5718081e08fa0dcef62057d53e00
cd94c23e01cd94c23e02cd94c23e03cd94c2d1c9f5cb4f782802c60822f1f5e6
01cb6a2802ee018787878122f183227a22c9fa0bce47fe0a3804d60a18f84ffa
0ccea7281e3d28143d280979fe09281a783c181879a72812783d181078d60a38
09180978c60afe5a38023effea0ecec92100c8197ebbc0215ac8197ebbc021b4
c8197ea7c93e20e000f000f000f0002fe60fcb37473e10e000f000f000f0002f
e60fb047fa03ce2fa04f78ea03cefa04cefe02284779e6f028320603cb61200b
05cb69200605cb71200105fa0cceb8280778ea0ccec3b2c2fa0ecefe5ad05f16
00cdf0c2c07bea0bcec3b2c2fa0ece5f1600fa04cea7cac2c3c3edc3fa09cecb
6128013ccb692802c659cb712802c650cb792802c60afe5a3804d65a18f8ea09
ce5fcb4128097bea05ceea06ce180dcb5128067bea06ce1803cb49c83e01ea04
cec9cb5928063e01ea04cec9cb41c87bfe5ad021b4c8197ea728093dea00ce21
01ce34c9210ec9197eee0177c9cb592805afea04cec9cb4928063e02ea04cec9
7bfe5ad0cb4128442100c819fa05cebe2022215ac819fa06cebe20182100c819
73215ac8197321b4c8193600210ec919360018272100c819fa05ce77215ac819
fa06ce77210ec9193600180fcb51c821b4c8197e3cfe093801af772107ce34c9
3e10e00000f000f000f0002fe60fcb374700f000f000f0002fe60fb000473e30
e000cb48c878cb370fe6075f16002110ce1970c95772230b78b120f97ac9fcfc
c0c0c0c00000
]]
local HiBegin = 0xC464
local LoBegin = 0xC471
local DataEnd = 0xC47C
-- END GENERATED

local DIR = (os.getenv("USERPROFILE") or os.getenv("HOME") or ".") .. "/ha-world/"
local REQ_SLOT, REQ_COUNT, CURSOR = 0xCE00, 0xCE01, 0xCE02
local MODE, EDITS, PICK, READY, TARGET = 0xCE04, 0xCE07, 0xCE09, 0xCE0A, 0xCE0E
local SNAP, LAYOUT, LINKS, LAYOUT_SIZE = 0xC500, 0xC800, 0xC8B4, 270
local COVER, SCENE, SENSOR = 1, 2, 3

assert(emu and emu:getGameTitle():find("PM_CRYSTAL"), "Load Pokemon Crystal first")
assert(math.floor(emu:read8(0xFF40) / 16) % 2 == 0, "Load this while walking around, with no menu open")

local entities, status, online, lastMsg = {}, "bridge offline", false, nil
local clock, commandNo, notice, noticeFrames = 0, 0, "", 0
local seenReq, nextSlot, saved, nibbles = 0, 0, nil, 0
local seenEdits, file = 0, nil
local layer = canvas:newLayer(canvas:screenWidth(), canvas:screenHeight())
local painter = image.newPainter(layer.image)
painter:loadDefaultFont()
painter:setFontSize(8)

local function say(text) notice, noticeFrames = text, 150; console:log(text) end

local function split(line)
  local t = {}
  for field in (line .. "|"):gmatch("([^|]*)|") do t[#t + 1] = field end
  return t
end

-- Same state.txt / cmd-*.txt format as the NES script, so bridge.py and the app are unchanged.
local function refresh()
  local f = io.open(DIR .. "state.txt", "r")
  local text = f and f:read("*a")
  if f then f:close() end
  if not text or not text:find("\nEND") then return end
  local lines = {}
  for line in text:gmatch("[^\r\n]+") do lines[#lines + 1] = line end
  local head = split(lines[1] or "")
  if head[1] ~= "HAW1" then return end
  local fresh = math.abs(os.time() - (tonumber(head[2]) or 0)) <= 5
  status = fresh and head[3] or "bridge offline"
  online = status == "ok"
  if lastMsg and head[4] ~= lastMsg and head[5] ~= "" then say("HA: " .. head[5]) end
  lastMsg = head[4]
  local old = entities
  entities = {}
  if not online then return end
  for i = 2, #lines - 1 do
    local p = split(lines[i])
    local slot, kind = tonumber(p[1]), tonumber(p[3])
    if slot and kind and slot >= 0 and slot < 8 then
      entities[slot] = { key = p[2], kind = kind, on = p[4] == "1", available = p[5] == "1",
                         name = p[6], value = p[7] or "" }
      local o = old[slot]
      if kind == SCENE and o and o.key == p[2] then entities[slot].on, entities[slot].timer = o.on, o.timer end
    end
  end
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
  local e = entities[slot]
  if not online then say("HA: " .. status)
  elseif not e then return
  elseif not e.available then say(e.name .. " is unavailable")
  elseif e.kind == SENSOR then say(e.name .. ": " .. (e.value ~= "" and e.value or (e.on and "ON" or "OFF")))
  elseif not command(slot, e.key) then say("cannot write to " .. DIR)
  elseif e.kind == SCENE then e.on, e.timer = true, 60; say("Scene: " .. e.name) end
end

local function packet(slot)
  local e = entities[slot]
  return slot * 32 + (e and e.kind * 8 + (e.on and 4 or 0) or 0) + 2
end

local function draw()
  painter:setBlend(false)
  painter:setStrokeWidth(0)
  painter:setFill(true)
  painter:setFillColor(0x00000000)
  painter:drawRectangle(0, 0, layer.image.width, layer.image.height)
  painter:setBlend(true)
  painter:setFillColor(0xFF000000)
  local mode = emu:read8(MODE)
  local cell = emu:read8(mode == 2 and PICK or TARGET)
  if mode ~= 2 then
    for i = 0, 89 do
      local link = emu:read8(LINKS + i)
      if link > 0 then painter:drawText(tostring(link), (i % 10) * 16 + 5, math.floor(i / 10) * 16 + 2) end
    end
  end
  local link = (mode ~= 2 and cell < 90) and emu:read8(LINKS + cell) or 0
  local e = link > 0 and entities[link - 1]
  local info = ({ [0] = "", "BUILD", "PICK" })[mode] or ""
  if link > 0 then info = info .. " " .. (e and (e.name .. " " .. e.value) or (link .. ":-")) end
  local low = cell < 90 and cell >= 60
  if info ~= "" then painter:drawText(info, 2, low and 10 or 142) end
  if noticeFrames > 0 or not online then
    painter:drawText(noticeFrames > 0 and notice or "HA: " .. status, 2, low and 20 or 132)
  end
  layer:update()
end

-- One file per starting screen: the stamps only make sense with the tiles of that place.
local function layoutFile()
  local sum = 0
  for i = 0, 719 do sum = (sum * 31 + emu:read8(SNAP + i)) % 1000000007 end
  return DIR .. "crystal-" .. sum .. ".txt"
end

local function load()
  file = layoutFile()
  local f = io.open(file, "r")
  if not f then return end
  local s = f:read("*a"):gsub("%s", "")
  f:close()
  if #s ~= LAYOUT_SIZE * 2 or s:find("[^0-9a-f]") then return end
  for i = 0, LAYOUT_SIZE - 1 do emu:write8(LAYOUT + i, tonumber(s:sub(2 * i + 1, 2 * i + 2), 16)) end
end

local function save()
  local f = io.open(file, "w")
  if not f then say("cannot save " .. file) return end
  for i = 0, LAYOUT_SIZE - 1 do f:write(string.format("%02x", emu:read8(LAYOUT + i))) end
  f:close()
end

local function start()
  local hex = CODE:gsub("%s+", "")
  for i = 0, #hex / 2 - 1 do emu:write8(0xC000 + i, tonumber(hex:sub(2 * i + 1, 2 * i + 2), 16)) end
  emu:write8(READY, 0)
  emu:writeRegister("pc", 0xC000)

  local breaks = {}
  local function restore()
    if saved then emu:setKeys(saved); saved = nil end
  end
  breaks[1] = emu:setBreakpoint(function()
    saved, nibbles = emu:getKeys(), packet(nextSlot)
    emu:setKeys(nibbles // 16)
    nextSlot = (nextSlot + 1) % 8
  end, HiBegin)
  breaks[2] = emu:setBreakpoint(function() emu:setKeys(nibbles % 16) end, LoBegin)
  breaks[3] = emu:setBreakpoint(restore, DataEnd)

  local frame
  local function stop()
    restore()
    for _, id in ipairs(breaks) do emu:clearBreakpoint(id) end
    callbacks:remove(frame)
  end
  frame = callbacks:add("frame", function()
    clock = clock + 1
    if clock % 20 == 1 then refresh() end
    for _, e in pairs(entities) do
      if e.timer then e.timer = e.timer - 1; if e.timer <= 0 then e.on, e.timer = false, nil end end
    end
    if emu:read8(READY) ~= 1 then return end
    if not file then load(); seenReq, seenEdits = emu:read8(REQ_COUNT), emu:read8(EDITS) end
    if emu:read8(EDITS) ~= seenEdits then seenEdits = emu:read8(EDITS); save() end
    local count = emu:read8(REQ_COUNT)
    if count ~= seenReq then
      seenReq = count
      activate(emu:read8(REQ_SLOT))
    end
    if noticeFrames > 0 then noticeFrames = noticeFrames - 1 end
    draw()
  end)
  callbacks:oneshot("reset", stop)
end

start()
