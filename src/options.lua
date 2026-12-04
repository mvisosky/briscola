-- Options overlay: music and sound-effect volume, window size, fullscreen, the card tracker and the deck style.
-- Opened from the main menu and the pause menu; settings are saved in the LOVE save folder.
local lg = love.graphics
local UI = require "src.ui"
local Sfx = require "src.sfx"
local Music = require "src.music"
local Art = require "src.art"
local C = require "src.cards"

local Options = {}
local FILE = "options.lua"

Options.open = false
Options.music = 1      -- 0..1, multiplies the music's own level
Options.sfx = 1        -- 0..1, multiplies every sound effect
Options.width, Options.height = nil, nil -- saved windowed size (nil = conf.lua default)
Options.fullscreen = false
Options.tracker = false -- show which counting cards are still out during a game
Options.deck = "classico" -- card deck style (an Art.STYLES id)

-- windowed sizes offered, all 16:10 like the virtual layout
local PRESETS = {
  { 960, 600 }, { 1120, 700 }, { 1280, 800 }, { 1440, 900 }, { 1680, 1050 }, { 1920, 1200 }, { 2560, 1600 },
}

-- overlay layout and interaction state
local STEP = 0.05
local PX, PY, PW, PH = 640 - 370, 100, 740, 600
local ROW_Y = { 192, 266, 340, 404, 468, 532 } -- music, sfx, window size, fullscreen, card tracker, deck
local ROWS = #ROW_Y
local SLIDER_X, SLIDER_W = PX + 230, 260
local selected = 1
local dragging -- "music" | "sfx"
local buttons

---------------------------------------------------------------- persistence
-- limit a value to the range 0..1
local function clamp01(v) return math.max(0, math.min(1, v)) end

-- settings are stored as a small Lua file that returns a table
function Options.save()
  local w, h = Options.width, Options.height
  local s = string.format("return { music = %.2f, sfx = %.2f, fullscreen = %s, tracker = %s, deck = %q%s }\n",
    Options.music, Options.sfx, tostring(Options.fullscreen), tostring(Options.tracker), Options.deck,
    (w and h) and string.format(", width = %d, height = %d", w, h) or "")
  pcall(love.filesystem.write, FILE, s)
end

-- Read saved settings, validating each field. The file runs with an empty environment.
function Options.load()
  if love.filesystem.getInfo(FILE) then
    local ok, chunk = pcall(love.filesystem.load, FILE)
    if ok and chunk then
      local ok2, t = pcall(setfenv(chunk, {}))
      if ok2 and type(t) == "table" then
        Options.music = clamp01(tonumber(t.music) or 1)
        Options.sfx = clamp01(tonumber(t.sfx) or 1)
        Options.fullscreen = t.fullscreen == true
        Options.tracker = t.tracker == true
        if type(t.deck) == "string" then Options.deck = t.deck end
        local w, h = tonumber(t.width), tonumber(t.height)
        if w and h and w >= 800 and h >= 500 then Options.width, Options.height = math.floor(w), math.floor(h) end
      end
    end
  end
  Options.applyVolumes()
end

-- push the volume settings into the audio modules
function Options.applyVolumes()
  Sfx.volume = Options.sfx
  Music.volume = Options.music
end

---------------------------------------------------------------- window
-- redraw the card canvases and re-fit the layout after the window changes
local function afterModeChange()
  require("src.art").reload()
  if love.resize then love.resize(lg.getDimensions()) end
end

-- size of the monitor the window is currently on
local function desktopSize()
  local _, _, display = love.window.getPosition()
  return love.window.getDesktopDimensions(display or 1)
end

-- presets that fit on the current monitor (with room for the title bar and taskbar)
local function fittingPresets()
  local dw, dh = desktopSize()
  local list = {}
  for _, p in ipairs(PRESETS) do
    if p[1] <= dw and p[2] <= dh - 80 then list[#list + 1] = p end
  end
  if #list == 0 then list[1] = PRESETS[1] end
  return list
end

-- resize and re-centre the window (ignored in fullscreen)
function Options.setWindowSize(w, h)
  if love.window.getFullscreen() then return end
  local _, _, display = love.window.getPosition()
  local dw, dh = desktopSize()
  love.window.updateMode(w, h, {
    x = math.max(0, math.floor((dw - w) / 2)), y = math.max(30, math.floor((dh - h) / 2)), display = display,
  })
  Options.width, Options.height = w, h
  Options.save()
  afterModeChange()
end

-- step through the size presets: dir = -1 smaller, +1 larger
local function stepSize(dir)
  if love.window.getFullscreen() then return end
  local w, h = love.window.getMode()
  local list = fittingPresets()
  local pick
  if dir > 0 then
    for _, p in ipairs(list) do if p[1] > w then pick = p break end end
  else
    for i = #list, 1, -1 do if list[i][1] < w then pick = list[i] break end end
  end
  if pick then Options.setWindowSize(pick[1], pick[2]) end
end

function Options.setFullscreen(on)
  love.window.setFullscreen(on)
  Options.fullscreen = love.window.getFullscreen()
  Options.save()
  afterModeChange()
end

-- set the card style before the cards are first drawn (an unknown id keeps the default)
function Options.applyDeck()
  if not Art.setStyle(Options.deck) then Options.deck = Art.style().id end
end

-- step through the deck styles: dir = -1 or +1
local function stepDeck(dir)
  local list = Art.STYLES
  local k = 1
  for i, s in ipairs(list) do if s.id == Art.style().id then k = i end end
  k = (k - 1 + dir) % #list + 1
  Art.setStyle(list[k].id)
  Options.deck = list[k].id
  Options.save()
end

function Options.toggleTracker()
  Options.tracker = not Options.tracker
  Options.save()
end

function Options.toggleFullscreen() Options.setFullscreen(not love.window.getFullscreen()) end

-- restore the saved window size / fullscreen at startup
function Options.applyWindow()
  local w, h = love.window.getMode()
  if Options.width and (Options.width ~= w or Options.height ~= h) then
    local dw, dh = desktopSize()
    if Options.width <= dw and Options.height <= dh then
      Options.setWindowSize(Options.width, Options.height)
    end
  end
  if Options.fullscreen then Options.setFullscreen(true) end
end

-- remember a size the player picked by dragging the window edges
function Options.rememberWindow()
  if love.window.getFullscreen() then return end
  local w, h = love.window.getMode()
  if w ~= Options.width or h ~= Options.height then
    Options.width, Options.height = w, h
    Options.save()
  end
end

---------------------------------------------------------------- overlay
-- set a volume ("music" or "sfx"), snapped to 5% steps
local function setValue(which, v)
  v = clamp01(math.floor(v / STEP + 0.5) * STEP)
  if Options[which] == v then return end
  Options[which] = v
  Options.applyVolumes()
end

-- keyboard adjustment: one step, saved at once
local function nudge(which, dir)
  setValue(which, Options[which] + dir * STEP)
  Options.save()
  if which == "sfx" then Sfx.play("play") end
end

-- create the overlay's buttons (done once, the first time it is shown)
local function build()
  local sx = PX + 230
  buttons = {
    smaller = UI.button("<", sx, ROW_Y[3] - 6, 44, 40, function() selected = 3; stepSize(-1) end,
      { size = 22, color = { 0.12, 0.22, 0.30 } }),
    larger = UI.button(">", sx + SLIDER_W - 44, ROW_Y[3] - 6, 44, 40, function() selected = 3; stepSize(1) end,
      { size = 22, color = { 0.12, 0.22, 0.30 } }),
    full = UI.button("", sx, ROW_Y[4] - 6, SLIDER_W, 40, function() selected = 4; Options.toggleFullscreen() end,
      { size = 20, color = { 0.12, 0.22, 0.30 } }),
    tracker = UI.button("", sx, ROW_Y[5] - 6, SLIDER_W, 40, function() selected = 5; Options.toggleTracker() end,
      { size = 20, color = { 0.12, 0.22, 0.30 } }),
    deckPrev = UI.button("<", sx, ROW_Y[6] - 6, 44, 40, function() selected = 6; stepDeck(-1) end,
      { size = 22, color = { 0.12, 0.22, 0.30 } }),
    deckNext = UI.button(">", sx + SLIDER_W - 44, ROW_Y[6] - 6, 44, 40, function() selected = 6; stepDeck(1) end,
      { size = 22, color = { 0.12, 0.22, 0.30 } }),
    close = UI.button("Close", 640 - 90, PY + PH - 92, 180, 48, function() Options.close() end, { size = 20 }),
  }
end

function Options.show()
  if not buttons then build() end
  Options.open = true
  selected = 1
  dragging = nil
end

function Options.close()
  Options.open = false
  dragging = nil
  Options.save()
end

-- slider hit-testing and mouse x -> value
local function sliderValueAt(mx)
  return (mx - SLIDER_X) / SLIDER_W
end

local function overSlider(row, mx, my)
  local y = ROW_Y[row] + 14
  return mx >= SLIDER_X - 12 and mx <= SLIDER_X + SLIDER_W + 12 and my >= y - 18 and my <= y + 18
end

-- animate buttons, refresh their labels and follow a slider drag
function Options.update(dt)
  for _, b in pairs(buttons) do b:update(dt) end
  buttons.full.label = love.window.getFullscreen() and "On" or "Off"
  buttons.tracker.label = Options.tracker and "On" or "Off"
  if dragging then
    if love.mouse.isDown(1) then
      local mx = UI.mouse()
      setValue(dragging, sliderValueAt(mx))
    else
      Options.mousereleased()
    end
  end
end

-- label, track, filled part, knob and percentage for one volume row
local function drawSlider(row, label, value)
  local y = ROW_Y[row]
  local active = selected == row
  UI.text(label, PX + 40, y, 22, active and UI.GOLD or UI.CREAM, "left", 190, true)
  local ty = y + 14
  lg.setColor(0, 0, 0, 0.45)
  lg.rectangle("fill", SLIDER_X, ty - 5, SLIDER_W, 10, 5, 5)
  lg.setColor(0.86, 0.68, 0.28, 1)
  lg.rectangle("fill", SLIDER_X, ty - 5, SLIDER_W * value, 10, 5, 5)
  local kx = SLIDER_X + SLIDER_W * value
  lg.setColor(0, 0, 0, 0.35)
  lg.circle("fill", kx + 2, ty + 3, 13)
  lg.setColor(active and { 1, 0.92, 0.6 } or UI.CREAM)
  lg.circle("fill", kx, ty, 13)
  lg.setColor(0.45, 0.07, 0.10)
  lg.setLineWidth(2)
  lg.circle("line", kx, ty, 13)
  lg.setLineWidth(1)
  UI.text(string.format("%d%%", math.floor(value * 100 + 0.5)), SLIDER_X + SLIDER_W + 24, y, 22, UI.CREAM, "left", 80)
end

function Options.draw()
  lg.setColor(0, 0, 0, 0.6)
  lg.rectangle("fill", 0, 0, UI.VW, UI.VH)
  UI.panel(PX, PY, PW, PH, 0.95)
  UI.ctext("Options", 640, PY + 22, 40, UI.GOLD, true)

  drawSlider(1, "Music volume", Options.music)
  drawSlider(2, "Sound effects", Options.sfx)
  local note
  if Sfx.muted then note = "Sound is muted (M)"
  elseif not Music.enabled then note = "Music is switched off (N)" end
  if note then UI.ctext(note, 640, ROW_Y[2] + 40, 15, { 0.95, 0.85, 0.65, 0.85 }) end

  local fs = love.window.getFullscreen()
  UI.text("Window size", PX + 40, ROW_Y[3], 22, selected == 3 and UI.GOLD or UI.CREAM, "left", 190, true)
  local w, h = love.window.getMode()
  UI.text(fs and "Fullscreen" or string.format("%d × %d", w, h), SLIDER_X, ROW_Y[3], 22,
    fs and UI.DIM or UI.CREAM, "center", SLIDER_W)
  if not fs then
    buttons.smaller:draw()
    buttons.larger:draw()
  end

  UI.text("Fullscreen", PX + 40, ROW_Y[4], 22, selected == 4 and UI.GOLD or UI.CREAM, "left", 190, true)
  buttons.full:draw()

  UI.text("Card tracker", PX + 40, ROW_Y[5], 22, selected == 5 and UI.GOLD or UI.CREAM, "left", 190, true)
  buttons.tracker:draw()

  local st = Art.style()
  UI.text("Card deck", PX + 40, ROW_Y[6], 22, selected == 6 and UI.GOLD or UI.CREAM, "left", 190, true)
  UI.text(st.name, SLIDER_X, ROW_Y[6], 22, UI.CREAM, "center", SLIDER_W)
  buttons.deckPrev:draw()
  buttons.deckNext:draw()
  UI.ctext(st.blurb, 640, ROW_Y[6] + 42, 15, { 0.95, 0.85, 0.65, 0.85 })
  -- a fan of sample cards in the chosen style: the back, an ace, a pip card and a king
  local cx, cy = PX + PW - 92, 420
  local sample = { false, C.id(2, 1), C.id(3, 5), C.id(1, 10) }
  for i, c in ipairs(sample) do
    local k = i - 2.5
    Art.drawCard(c or nil, cx + k * 28, cy + math.abs(k) * 6, 62, k * 0.12, c and true or false)
  end

  buttons.close:draw()
  UI.ctext("Up / Down choose   ·   Left / Right change   ·   Esc closes", 640, PY + PH - 30, 14, { 1, 1, 1, 0.45 })
end

-- sliders first, then buttons, then click-outside-to-close
function Options.mousepressed(x, y, b)
  if b ~= 1 then return end
  for row, which in ipairs({ "music", "sfx" }) do
    if overSlider(row, x, y) then
      selected = row
      dragging = which
      setValue(which, sliderValueAt(x))
      return
    end
  end
  local fs = love.window.getFullscreen()
  for name, btn in pairs(buttons) do
    if (fs and (name == "smaller" or name == "larger")) then
      -- size arrows are hidden in fullscreen
    elseif btn:mousepressed(x, y, b) then return end
  end
  -- clicking outside the panel closes it
  if x < PX or x > PX + PW or y < PY or y > PY + PH then Options.close() end
end

-- finish a drag: save, and play a sample sound for the effects slider
function Options.mousereleased()
  if dragging then
    local which = dragging
    dragging = nil
    Options.save()
    if which == "sfx" then Sfx.play("play") end
  end
end

function Options.keypressed(key)
  if key == "escape" or key == "o" then Options.close()
  elseif key == "up" then selected = (selected - 2) % ROWS + 1
  elseif key == "down" or key == "tab" then selected = selected % ROWS + 1
  elseif key == "left" or key == "right" then
    local dir = key == "left" and -1 or 1
    if selected == 1 then nudge("music", dir)
    elseif selected == 2 then nudge("sfx", dir)
    elseif selected == 3 then stepSize(dir)
    elseif selected == 4 then Options.toggleFullscreen()
    elseif selected == 5 then Options.toggleTracker()
    else stepDeck(dir) end
  elseif key == "return" or key == "kpenter" or key == "space" then
    if selected == 4 then Options.toggleFullscreen()
    elseif selected == 5 then Options.toggleTracker()
    else Options.close() end
  end
end

return Options
