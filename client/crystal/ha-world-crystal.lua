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
local selectedDecorKind, previousSelect = 1, false
local playerX, playerY = 78, 88
local DECOR_FILE = DIR .. "crystal-decor.txt"
-- Independent world decorations. These do not consume or replace HA entity slots.
local DECOR_LIMIT = 24
local decor = {}
local DECOR_NAMES = {"Empty", "Plant", "Lamp", "Fountain", "Sign", "Sofa", "Table", "Clock", "Flowers", "Plush"}
for i = 1, DECOR_LIMIT do decor[i] = {kind = 0, x = 0, y = 0} end
local function say(text) notice, noticeFrames = text, 150; console:log(text) end

-- mGBA 0.11 does not expose a global `storage` object. Persist decorations
-- beside state.txt using ordinary Lua file I/O instead.
local function loadDecor()
  local f = io.open(DECOR_FILE, "r")
  if not f then return end
  for i = 1, DECOR_LIMIT do
    local line = f:read("*l") or ""
    local kind, x, y = line:match("^(%-?%d+),(%-?%d+),(%-?%d+)$")
    if kind then
      kind, x, y = tonumber(kind), tonumber(x), tonumber(y)
      if kind >= 0 and kind < #DECOR_NAMES then
        decor[i] = {kind = kind, x = math.max(10, x), y = math.max(30, y)}
      end
    else
      -- Import the original eight-entry prototype format.
      local legacy = tonumber(line)
      if legacy and legacy > 0 and legacy < #DECOR_NAMES then
        local px, py = 42 + ((i - 1) % 4) * 66, 75 + ((i - 1) // 4) * 92
        decor[i] = {kind = legacy, x = px, y = py}
      end
    end
  end
  f:close()
end

local function saveDecor()
  local tmp = DECOR_FILE .. ".tmp"
  local f = io.open(tmp, "w")
  if not f then say("Cannot save decorations") return false end
  for i = 1, DECOR_LIMIT do
    local item = decor[i] or {kind = 0, x = 0, y = 0}
    f:write(string.format("%d,%d,%d\n", item.kind or 0, item.x or 0, item.y or 0))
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

-- HA devices are fixtures in the room, not cards in a dashboard.
local function entityPoint(slot)
  local w, h = layer.image.width, layer.image.height
  local margin = math.max(34, math.floor(w * 0.12))
  local col, row = slot % 4, slot // 4
  return margin + col * math.floor((w - margin * 2) / 3), math.floor(h * 0.43) + row * math.floor(h * 0.25)
end

local function nearestEntity()
  local best, bestDistance = nil, 99999
  for i = 0, 7 do
    local x, y = entityPoint(i)
    local dx, dy = playerX - x, playerY - y
    local distance = dx * dx + dy * dy
    if distance < bestDistance then best, bestDistance = i, distance end
  end
  return best, bestDistance
end

local function nearestDecoration()
  local best, bestDistance = nil, 18 * 18
  for i = 1, DECOR_LIMIT do
    local d = decor[i]
    if d and d.kind > 0 then
      local dx, dy = playerX - d.x, playerY - d.y
      local distance = dx * dx + dy * dy
      if distance < bestDistance then best, bestDistance = i, distance end
    end
  end
  return best, bestDistance
end

local function placeDecoration()
  -- A moves the nearest decoration to the player's feet, or places a new one.
  local found = nearestDecoration()
  if found then
    decor[found] = {kind = selectedDecorKind, x = playerX, y = playerY}
    saveDecor()
    say("Moved " .. DECOR_NAMES[selectedDecorKind + 1])
    return
  end
  for i = 1, DECOR_LIMIT do
    if not decor[i] or decor[i].kind == 0 then
      decor[i] = {kind = selectedDecorKind, x = playerX, y = playerY}
      saveDecor()
      say("Placed " .. DECOR_NAMES[selectedDecorKind + 1])
      return
    end
  end
  say("Decoration space is full")
end

local function draw()
  local w, h = layer.image.width, layer.image.height
  local near, distance = nearestEntity()
  local e = distance <= 28 * 28 and entities[near] or nil
  local selected = emu:read8(CURSOR)

  painter:setBlend(false)
  painter:setStrokeWidth(0)
  painter:setFill(true)

  -- Johto-inspired interior: warm timber walls, tiled floor and a central rug.
  painter:setFillColor(0xFF182A35)
  painter:drawRectangle(0, 0, w, h)
  painter:setFillColor(0xFF8B6047)
  painter:drawRectangle(0, 0, w, h - 28)
  painter:setFillColor(0xFFB88761)
  painter:drawRectangle(5, 20, w - 10, h - 53)
  local tileColors = {0xFFD6B98A, 0xFFCBAA7B, 0xFFD0B183, 0xFFC5A274}
  for y = 22, h - 34, 16 do
    for x = 7, w - 10, 16 do
      local c = tileColors[((x // 16 + y // 16) % 4) + 1]
      painter:setFillColor(c)
      painter:drawRectangle(x, y, 15, 15)
      painter:setFillColor(0xFFB58D67)
      painter:drawRectangle(x, y + 14, 15, 1)
    end
  end

  -- Wall trim, windows and doorway.
  painter:setFillColor(0xFF573C38)
  painter:drawRectangle(0, 16, w, 5)
  painter:setFillColor(0xFF294D61)
  painter:drawRectangle(math.floor(w * 0.18), 3, 48, 13)
  painter:setFillColor(0xFF8ED0D2)
  painter:drawRectangle(math.floor(w * 0.18) + 3, 6, 42, 7)
  painter:setFillColor(0xFFE8D29A)
  painter:drawRectangle(math.floor(w * 0.18) + 23, 5, 2, 9)
  painter:drawRectangle(math.floor(w * 0.18) + 4, 9, 40, 2)
  painter:setFillColor(0xFF63433B)
  painter:drawRectangle(w - 43, 2, 31, 15)
  painter:setFillColor(0xFFB98255)
  painter:drawRectangle(w - 40, 5, 25, 10)

  -- Rug gives the scene a focal point without dividing it into dashboard cells.
  painter:setFillColor(0xFF7B3947)
  painter:drawRectangle(math.floor(w * 0.28), math.floor(h * 0.48), math.floor(w * 0.44), math.floor(h * 0.27))
  painter:setFillColor(0xFFE5B879)
  painter:drawRectangle(math.floor(w * 0.28) + 4, math.floor(h * 0.48) + 4, math.floor(w * 0.44) - 8, math.floor(h * 0.27) - 8)
  painter:setFillColor(0xFF9A5360)
  painter:drawRectangle(math.floor(w * 0.28) + 8, math.floor(h * 0.48) + 8, math.floor(w * 0.44) - 16, math.floor(h * 0.27) - 16)

  -- A few permanent room fixtures establish the lived-in scale.
  painter:setFillColor(0xFF694533)
  painter:drawRectangle(12, 35, 38, 22)
  painter:setFillColor(0xFFB87C50)
  painter:drawRectangle(15, 38, 32, 16)
  painter:setFillColor(0xFF385B56)
  painter:drawRectangle(w - 54, 34, 38, 25)
  painter:setFillColor(0xFF75A69A)
  painter:drawRectangle(w - 50, 37, 30, 18)

  -- Independent decorations: no HA slot is required.
  for i = 1, DECOR_LIMIT do
    local d = decor[i]
    if d and d.kind and d.kind > 0 then
      local x, y = d.x, d.y
      if d.kind == 1 then
        painter:setFillColor(0xFF28583A); painter:drawCircle(x, y - 7, 9)
        painter:setFillColor(0xFF4C8A50); painter:drawCircle(x - 4, y - 10, 5)
        painter:setFillColor(0xFF805538); painter:drawRectangle(x - 2, y, 4, 8)
      elseif d.kind == 2 then
        painter:setFillColor(0xFF72513A); painter:drawRectangle(x - 2, y - 2, 4, 12)
        painter:setFillColor(0xFFFFD66F); painter:drawCircle(x, y - 8, 7)
        painter:setFillColor(0xFFFFF0B0); painter:drawCircle(x, y - 8, 3)
      elseif d.kind == 3 then
        painter:setFillColor(0xFF397B91); painter:drawRectangle(x - 10, y - 5, 20, 10)
        painter:setFillColor(0xFF8AD3D2); painter:drawRectangle(x - 6, y - 3, 12, 3)
      elseif d.kind == 4 then
        painter:setFillColor(0xFF79543A); painter:drawRectangle(x - 2, y - 2, 4, 12)
        painter:setFillColor(0xFFE8C77F); painter:drawRectangle(x - 9, y - 12, 18, 11)
        painter:setFillColor(0xFF6B4A39); painter:drawText("!", x - 2, y - 11)
      elseif d.kind == 5 then
        painter:setFillColor(0xFF6D3F59); painter:drawRectangle(x - 12, y - 8, 24, 15)
        painter:setFillColor(0xFFB56B75); painter:drawRectangle(x - 9, y - 6, 18, 8)
      elseif d.kind == 6 then
        painter:setFillColor(0xFF805538); painter:drawRectangle(x - 11, y - 7, 22, 5)
        painter:drawRectangle(x - 8, y - 2, 3, 9); painter:drawRectangle(x + 5, y - 2, 3, 9)
      elseif d.kind == 7 then
        painter:setFillColor(0xFF5B5147); painter:drawRectangle(x - 8, y - 12, 16, 19)
        painter:setFillColor(0xFFEAD69B); painter:drawRectangle(x - 5, y - 9, 10, 11)
        painter:setFillColor(0xFF5B5147); painter:drawRectangle(x, y - 8, 1, 5)
      elseif d.kind == 8 then
        painter:setFillColor(0xFF3D7B48); painter:drawRectangle(x - 1, y - 2, 3, 9)
        painter:setFillColor(0xFFE98B9A); painter:drawCircle(x - 4, y - 7, 4)
        painter:setFillColor(0xFFFFD66F); painter:drawCircle(x + 4, y - 8, 4)
      elseif d.kind == 9 then
        painter:setFillColor(0xFF355A75); painter:drawRectangle(x - 7, y - 10, 14, 16)
        painter:setFillColor(0xFFE6C99B); painter:drawCircle(x, y - 10, 6)
        painter:setFillColor(0xFF263C4A); painter:drawRectangle(x - 4, y - 12, 2, 2)
        painter:drawRectangle(x + 2, y - 12, 2, 2)
      end
    end
  end

  -- HA fixtures are always present in the world; their appearance follows live state.
  for i = 0, 7 do
    local x, y = entityPoint(i)
    local ent = entities[i]
    painter:setFillColor(0xFF765039)
    painter:drawRectangle(x - 9, y - 5, 18, 13)
    painter:setFillColor(ent and ent.available and (ent.on and 0xFFFFD36B or 0xFF9AB7A6) or 0xFF777777)
    painter:drawRectangle(x - 7, y - 11, 14, 8)
    painter:setFillColor(0xFF344B4B)
    painter:drawRectangle(x - 4, y - 9, 8, 4)
    if ent and ent.on then
      painter:setFillColor(0xFFFFE7A0)
      painter:drawCircle(x, y - 13, 3)
    end
    if i == selected then
      painter:setFillColor(0xFFFFF0B0)
      painter:drawRectangle(x - 12, y - 15, 24, 1)
    end
  end

  -- Player sprite, drawn last so it remains readable over the room.
  painter:setFillColor(0xFF273C4A)
  painter:drawCircle(playerX, playerY - 2, 6)
  painter:setFillColor(0xFFE9C99A)
  painter:drawCircle(playerX, playerY - 3, 4)
  painter:setFillColor(0xFFB84E58)
  painter:drawRectangle(playerX - 5, playerY + 1, 10, 7)
  painter:setFillColor(0xFF344B4B)
  painter:drawRectangle(playerX - 5, playerY + 7, 4, 3)
  painter:drawRectangle(playerX + 1, playerY + 7, 4, 3)

  -- Crystal-style message window replaces the persistent dashboard footer.
  painter:setFillColor(0xFF263C4A)
  painter:drawRectangle(2, h - 27, w - 4, 25)
  painter:setFillColor(0xFFE9E2C8)
  painter:drawRectangle(4, h - 25, w - 8, 21)
  painter:setFillColor(0xFF263C4A)
  painter:drawRectangle(6, h - 23, w - 12, 17)
  painter:setFillColor(0xFFFFF1C9)
  local label = noticeFrames > 0 and notice or (editMode and "DECORATE: A place / change" or (e and e.name or "Your room"))
  painter:drawText(label, 11, h - 20)
  painter:setFillColor(0xFFB9D9D0)
  local detail = editMode and ("SELECT: " .. DECOR_NAMES[selectedDecorKind + 1] .. "   A: place") or (e and (e.value ~= "" and e.value or (e.on and "ON" or "OFF")) or "Walk up to a device")
  painter:drawText(detail, 11, h - 10)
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
      say(editMode and "Edit: SELECT changes item, A places/moves" or "World mode: A interacts nearby")
    end
    previousB = b

    -- SELECT cycles the decoration palette while editing.
    local selectKey = emu:getKey(C.GB_KEY.SELECT) ~= 0
    if editMode and selectKey and not previousSelect then
      selectedDecorKind = (selectedDecorKind % (#DECOR_NAMES - 1)) + 1
      say("Item: " .. DECOR_NAMES[selectedDecorKind + 1])
    end
    previousSelect = selectKey
    local near, nearDistance = nearestEntity()
    if nearDistance <= 28 * 28 then emu:write8(CURSOR, near) end

    local count = emu:read8(REQ_COUNT)
    if count ~= seenReq then
      seenReq = count
      if clock > 10 then
        if editMode then
          placeDecoration()
        else
          local selected, distance = nearestEntity()
          if distance > 28 * 28 then say("Walk closer to a device")
          else activate(selected) end
        end
      end
    end
    if noticeFrames > 0 then noticeFrames = noticeFrames - 1 end
    draw()
  end)
  callbacks:oneshot("reset", stop)
end

start()
