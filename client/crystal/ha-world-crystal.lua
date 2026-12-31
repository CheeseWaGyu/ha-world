-- HA WORLD for Pokemon Crystal (English) - stage 1 prototype, for mGBA 0.11.
-- DEVELOPMENT SHORTCUT: this writes the program straight into RAM and jumps to it.
-- The arbitrary code execution glitch will replace that part later.
-- Run client/bridge.py, start the game, then load this file in Tools > Scripting.
-- Left/Right: choose a block. A: use it. Reset the game to go back to Pokemon.

-- BEGIN GENERATED (src/crystal/build.py)
local CODE = [[
f331f0cff040cb7f2809f044fe9038faafe040afe0262100ce012000cd28c13e
01e04f210098010004afcd28c1e04f210098010004cd28c1210080110000cd32
c111ff00cd32c11100ffcd32c111ffffcd32c13e80e068213cc106082ae06905
20faafe042e0433e91e040f044fe9030faf044fe9038facd82c0cdaec0cdf4c0
18e92102991110ce0e001a13cb573e0128023e0277e57dc6406ffa02ceb93e03
2801af77e123230c79fe0820ddc93e20e000f000f000f0002fe60fcb37473e10
e000f000f000f0002fe60fb047fa03ce2fa04f78ea03cefa02cecb6128013ccb
6928013de607ea02cecb41c8ea00ce2101ce34c93e10e00000f000f000f0002f
e60fcb374700f000f000f0002fe60fb000473e30e000cb48c878cb370fe6075f
16002110ce1970c95772230b78b120f97ac906087b227a220520f9c9ca7e1042
ff031f00
]]
local HiBegin = 0xC0F8
local LoBegin = 0xC105
local DataEnd = 0xC110
-- END GENERATED

local DIR = (os.getenv("USERPROFILE") or os.getenv("HOME") or ".") .. "/ha-world/"
local REQ_SLOT, REQ_COUNT, CURSOR = 0xCE00, 0xCE01, 0xCE02
local COVER, SCENE, SENSOR = 1, 2, 3

assert(emu and emu:getGameTitle():find("PM_CRYSTAL"), "Load Pokemon Crystal first")

local entities, status, online, lastMsg = {}, "bridge offline", false, nil
local clock, commandNo, notice, noticeFrames = 0, 0, "", 0
local seenReq, nextSlot, saved, nibbles = 0, 0, nil, 0
local editMode, previousB, moveCooldown = false, false, 0
local playerX, playerY = 20, 42
local DECOR_FILE = DIR .. "crystal-decor.txt"
local decor = {0, 0, 0, 0, 0, 0, 0, 0}
local DECOR_NAMES = {"Empty", "Tree", "Lamp", "Fountain", "Sign"}
local function say(text) notice, noticeFrames = text, 150; console:log(text) end

-- mGBA 0.11 does not expose a global `storage` object. Persist decorations
-- beside state.txt using ordinary Lua file I/O instead.
local function loadDecor()
  local f = io.open(DECOR_FILE, "r")
  if not f then return end
  for i = 1, 8 do
    local line = f:read("*l") or ""
    local kind, x, y = line:match("^(%-?%d+),(%-?%d+),(%-?%d+)$")
    if kind then
      kind, x, y = tonumber(kind), tonumber(x), tonumber(y)
      if kind >= 0 and kind < #DECOR_NAMES then decor[i] = {kind = kind, x = x, y = y} end
    else
      local legacy = tonumber(line)
      if legacy and legacy >= 0 and legacy < #DECOR_NAMES then decor[i] = legacy end
    end
  end
  f:close()
end

local function saveDecor()
  local tmp = DECOR_FILE .. ".tmp"
  local f = io.open(tmp, "w")
  if not f then say("Cannot save decorations") return false end
  for i = 1, 8 do
    local item = decor[i] or 0
    if type(item) == "table" then
      f:write(string.format("%d,%d,%d\n", item.kind or 0, item.x or 20, item.y or 42))
    else
      f:write(string.format("%d,20,42\n", item))
    end
  end
  f:close()
  if not os.rename(tmp, DECOR_FILE) then say("Cannot update decoration file") return false end
  return true
end

loadDecor()
local layer = canvas:newLayer(canvas:screenWidth(), canvas:screenHeight())
local painter = image.newPainter(layer.image)
painter:loadDefaultFont()
painter:setFontSize(8)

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
  entities = {}
  if not online then return end
  for i = 2, #lines - 1 do
    local p = split(lines[i])
    local slot, kind = tonumber(p[1]), tonumber(p[3])
    if slot and kind and slot >= 0 and slot < 8 then
      entities[slot] = { key = p[2], kind = kind, on = p[4] == "1", available = p[5] == "1",
                         name = p[6], value = p[7] or "" }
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
  elseif e.kind == SCENE then say("Scene: " .. e.name) end
end

local function packet(slot)
  local e = entities[slot]
  return slot * 32 + (e and e.kind * 8 + (e.on and 4 or 0) or 0) + 2
end

local function plotCenter(slot)
  return 5 + (slot % 4) * 39 + 15, 25 + (slot // 4) * 48 + 17
end

local function nearestPlot()
  local best, bestDistance = nil, 99999
  for i = 0, 7 do
    local x, y = plotCenter(i)
    local dx, dy = playerX - x, playerY - y
    local distance = dx * dx + dy * dy
    if distance < bestDistance then best, bestDistance = i, distance end
  end
  return best, bestDistance
end

local function draw()
  -- Crystal-inspired pocket world rendered by mGBA's Lua canvas.
  -- The Game Boy-side program remains responsible for input/slot transport.
  local w, h = layer.image.width, layer.image.height
  local slot = emu:read8(CURSOR)
  local sx, sy = slot % 4, slot // 4

  painter:setBlend(false)
  painter:setStrokeWidth(0)
  painter:setFill(true)
  painter:setFillColor(0xFF182C38)
  painter:drawRectangle(0, 0, w, h)

  -- Grass-and-water checkerboard background.
  for y = 0, 7 do
    for x = 0, 9 do
      local water = ((x + y) % 5 == 0)
      painter:setFillColor(water and 0xFF315D70 or 0xFF426B4A)
      painter:drawRectangle(x * 16, y * 16, 16, 16)
    end
  end

  -- Header and world frame.
  painter:setFillColor(0xFF17232B)
  painter:drawRectangle(0, 0, w, 17)
  painter:setFillColor(0xFFFFE8A3)
  painter:drawText("HA WORLD  /  CRYSTAL", 4, 4)

  -- Eight little plots. Left/right in the game moves the player between them.
  for i = 0, 7 do
    local x, y = 5 + (i % 4) * 39, 25 + (i // 4) * 48
    local e = entities[i]
    local selected = i == slot
    painter:setFillColor(selected and 0xFFFFD36B or 0xFF243C43)
    painter:drawRectangle(x - 2, y - 2, 35, 39)
    painter:setFillColor(e and (e.available and 0xFF79B98A or 0xFF9A7777) or 0xFF78966B)
    painter:drawRectangle(x, y, 31, 35)
    painter:setFillColor(0xFF20352E)
    painter:drawRectangle(x + 3, y + 4, 25, 8)
    painter:setFillColor(0xFFFFF2D0)
    painter:drawText(string.format("%02d", i + 1), x + 4, y + 4)
    painter:setFillColor(e and (e.on and 0xFFFFD36B or 0xFFB9D9D0) or 0xFF4D7657)
    painter:drawRectangle(x + 10, y + 17, 11, 11)
    if e then
      painter:setFillColor(0xFF17232B)
      painter:drawText(e.kind == SENSOR and "S" or (e.kind == SCENE and "*" or "H"), x + 13, y + 19)
    else
      painter:setFillColor(0xFF315D70)
      painter:drawRectangle(x + 13, y + 20, 5, 5)
    end
    -- Decorative props are local to the Lua world and do not alter HA entities.
    local item = decor[i + 1] or 0
    local prop = type(item) == "table" and item.kind or item
    local propX = type(item) == "table" and item.x or (x + 15)
    local propY = type(item) == "table" and item.y or (y + 17)
    if prop == 1 then
      painter:setFillColor(0xFF245A36)
      painter:drawCircle(propX, propY - 8, 12)
      painter:setFillColor(0xFF8B633D)
      painter:drawRectangle(propX - 1, propY, 3, 10)
    elseif prop == 2 then
      painter:setFillColor(0xFFFFE58A)
      painter:drawCircle(propX, propY - 8, 8)
      painter:setFillColor(0xFF594A35)
      painter:drawRectangle(propX - 1, propY, 3, 11)
    elseif prop == 3 then
      painter:setFillColor(0xFF75C7D5)
      painter:drawCircle(propX, propY, 10)
      painter:setFillColor(0xFFB5E8E8)
      painter:drawRectangle(propX - 3, propY - 1, 7, 2)
    elseif prop == 4 then
      painter:setFillColor(0xFFFFE8A3)
      painter:drawRectangle(propX - 8, propY - 5, 17, 9)
      painter:setFillColor(0xFF493D32)
      painter:drawText("!", propX - 2, propY - 5)
    end
  end

  -- Player avatar walks around the miniature garden.
  painter:setFillColor(0xFF17232B)
  painter:drawCircle(playerX, playerY, 5)
  painter:setFillColor(0xFFFFFFFF)
  painter:drawCircle(playerX, playerY - 1, 3)
  painter:setFillColor(0xFFCE5260)
  painter:drawRectangle(playerX - 3, playerY + 1, 6, 4)

  -- Context panel.
  painter:setFillColor(0xFF17232B)
  painter:drawRectangle(0, h - 29, w, 29)
  painter:setFillColor(0xFFFFE8A3)
  local near, distance = nearestPlot()
  local e = (distance <= 22 * 22) and entities[near] or nil
  painter:drawText(e and e.name or (distance <= 22 * 22 and ("Plot " .. (near + 1)) or "Walk to an object"), 4, h - 25)
  painter:setFillColor(0xFFE5F1E8)
  painter:drawText(e and (e.value ~= "" and e.value or (e.on and "ON" or "OFF")) or "A: interact", 4, h - 14)
  painter:setFillColor(0xFFFFD36B)
  local hint = editMode and "EDIT: A place/change" or "B: edit / A: use nearby"
  painter:drawText(noticeFrames > 0 and notice or hint, 83, h - 14)
  layer:update()
end

local function start()
  local hex = CODE:gsub("%s+", "")
  for i = 0, #hex / 2 - 1 do emu:write8(0xC000 + i, tonumber(hex:sub(2 * i + 1, 2 * i + 2), 16)) end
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

    -- Walk the avatar with the D-pad. Movement is handled in Lua so the
    -- existing Game Boy-side HA packet transport and bridge remain untouched.
    local left = emu:getKey(C.GB_KEY.LEFT) ~= 0
    local right = emu:getKey(C.GB_KEY.RIGHT) ~= 0
    local up = emu:getKey(C.GB_KEY.UP) ~= 0
    local down = emu:getKey(C.GB_KEY.DOWN) ~= 0
    local b = emu:getKey(C.GB_KEY.B) ~= 0
    if moveCooldown > 0 then moveCooldown = moveCooldown - 1 end
    if moveCooldown == 0 then
      local moved = false
      if left then playerX = math.max(7, playerX - 8); moved = true
      elseif right then playerX = math.min(layer.image.width - 7, playerX + 8); moved = true
      elseif up then playerY = math.max(22, playerY - 8); moved = true
      elseif down then playerY = math.min(layer.image.height - 35, playerY + 8); moved = true end
      if moved then moveCooldown = 5 end
    end
    local b = emu:getKey(C.GB_KEY.B) ~= 0
    if b and not previousB then
      editMode = not editMode
      say(editMode and "Edit mode: A changes nearby decor" or "World mode: A interacts nearby")
    end
    previousB = b
    local near, nearDistance = nearestPlot()
    if nearDistance <= 22 * 22 then emu:write8(CURSOR, near) end

    local count = emu:read8(REQ_COUNT)
    if count ~= seenReq then
      seenReq = count
      if clock > 10 then
        local selected, distance = nearestPlot()
        if distance > 22 * 22 then
          say("Move closer to an object")
        elseif editMode then
          local old = decor[selected + 1] or 0
          local oldKind = type(old) == "table" and old.kind or old
          local nextKind = (oldKind + 1) % #DECOR_NAMES
          decor[selected + 1] = {kind = nextKind, x = playerX, y = playerY}
          saveDecor()
          say("Placed " .. DECOR_NAMES[nextKind + 1] .. " here")
        else
          activate(selected)
        end
      end
    end
    if noticeFrames > 0 then noticeFrames = noticeFrames - 1 end
    draw()
  end)
  callbacks:oneshot("reset", stop)
end

start()
