-- Options overlay: music and sound-effect volume, window size, fullscreen, the card tracker and the deck style.
-- Opened from the main menu and the pause menu; settings are saved in the LOVE save folder.
local lg = love.graphics
local UI = require "src.ui"
local Sfx = require "src.sfx"
local Music = require "src.music"
local Art = require "src.art"
local C = require "src.cards"
local Portrait = require "src.portrait"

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
local ROW_KEY = UI.mobile and { "music", "sfx", "tracker", "quips", "deck" }
  or { "music", "sfx", "size", "full", "tracker", "deck" }
local ROWS = #ROW_KEY
local L -- responsive panel metrics, rebuilt in build()
local selected = 1
local dragging -- "music" | "sfx"
local dragTouchId
local buttons

local function makeLayout()
  if not UI.mobile then
    local px, py, pw, ph = 640 - 370, 100, 740, 600
    local rowY = { 192, 266, 340, 404, 468, 532 }
    return {
      PX = px, PY = py, PW = pw, PH = ph,
      ROW_Y = rowY,
      SLIDER_X = px + 230, SLIDER_W = 260,
      labelX = px + 40, labelW = 190, labelSize = 22,
      titleY = py + 22, titleSize = 40,
      pctGap = 24, pctW = 80,
      trackH = 10, knobR = 13, trackYOff = 14,
      noteOff = 40, noteSize = 15,
      blurbY = rowY[6] + 42, blurbSize = 15,
      fanX = px + pw - 92, fanY = 420, fanW = 62, fanStep = 28,
      bh = 40, arrowW = 44, btnSize = 20, arrowSize = 22, yOff = 6,
      closeW = 180, closeH = 48, closeY = py + ph - 92, closeSize = 22,
      hintY = py + ph - 30, hintSize = 14,
    }
  end
  if UI.portrait then
    local ey = UI.extraY
    local topY, botY = -ey, 1280 + ey
    local pw = 672
    local ph = math.min(1240, (botY - topY) - 48)
    local px, py = 24, math.floor((1280 - ph) / 2)
    local rowY = { py + 114, py + 244, py + 398, py + 502, py + 612 }
    local labelSize = 35
    local labelH = UI.textHeight(labelSize)
    local bh = 72
    local closeW, closeH = 320, 78
    return {
      portrait = true, cx = 360,
      PX = px, PY = py, PW = pw, PH = ph,
      ROW_Y = rowY,
      SLIDER_X = px + 44, SLIDER_W = pw - 88,
      labelX = px + 44, labelW = pw - 88, labelSize = labelSize,
      titleY = py + 22, titleSize = 54,
      pctGap = 0, pctW = pw - 88,
      trackH = 22, knobR = 28, trackYOff = 62,
      noteOff = 96, noteSize = 24,
      deckRowOff = 56, blurbY = rowY[5] + 140, blurbSize = 23, blurbW = pw - 64,
      fanX = 360, fanY = rowY[5] + 324,
      fanW = 120, fanStep = 74,
      bh = bh, toggleW = 220, arrowW = 92,
      btnSize = 32, arrowSize = 36,
      yOff = math.floor((bh - labelH) / 2),
      closeW = closeW, closeH = closeH, closeY = py + ph - closeH - 54,
      closeSize = 32,
      hintY = py + ph - 38, hintSize = 22,
    }
  end
  local pf, ex = UI.phoneFactor, UI.extraX
  local pw = math.min(1380, math.floor(1040 + ex * 1.55 + 40 * pf))
  local ph = math.floor(752 + 12 * pf)
  local px = math.floor(640 - pw / 2)
  local py = math.floor((800 - ph) / 2)
  local rowY = { 126, 222, 320, 416, 512 }
  local labelSize = math.floor(29 + 7 * pf + 0.5)
  local labelH = UI.textHeight(labelSize)
  local bh = math.floor(62 + 10 * pf + 0.5)
  local closeW = math.floor(250 + 50 * pf)
  local closeH = math.floor(62 + 10 * pf + 0.5)
  return {
    PX = px, PY = py, PW = pw, PH = ph,
    ROW_Y = rowY,
    SLIDER_X = px + math.floor(360 + 60 * pf),
    SLIDER_W = math.floor(380 + ex * 0.65),
    labelX = px + 48, labelW = math.floor(290 + 50 * pf), labelSize = labelSize,
    titleY = py + 16, titleSize = math.floor(48 + 8 * pf + 0.5),
    pctGap = 26, pctW = 120,
    trackH = math.floor(16 + 4 * pf + 0.5), knobR = math.floor(22 + 4 * pf + 0.5), trackYOff = math.floor(labelH / 2),
    noteOff = 50, noteSize = math.floor(19 + 5 * pf + 0.5),
    blurbY = rowY[5] + 72, blurbSize = math.floor(20 + 5 * pf + 0.5),
    fanX = px + pw - math.floor(148 + 52 * pf), fanY = 414,
    fanW = math.floor(92 + 36 * pf), fanStep = math.floor(40 + 16 * pf),
    bh = bh, arrowW = math.floor(76 + 14 * pf + 0.5),
    btnSize = math.floor(27 + 6 * pf + 0.5), arrowSize = math.floor(30 + 6 * pf + 0.5),
    yOff = math.floor((bh - labelH) / 2),
    closeW = closeW, closeH = closeH, closeY = py + ph - closeH - 54,
    closeSize = math.floor(27 + 6 * pf + 0.5),
    hintY = py + ph - 36, hintSize = math.floor(19 + 4 * pf + 0.5),
  }
end

local function rowIndex(key)
  for i, k in ipairs(ROW_KEY) do if k == key then return i end end
end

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

-- resize and re-centre the window (ignored in fullscreen or on mobile)
function Options.setWindowSize(w, h)
  if UI.mobile or love.window.getFullscreen() then return end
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
  if UI.mobile or love.window.getFullscreen() then return end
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
  if UI.mobile then return end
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
  if UI.mobile then return end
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
  if UI.mobile or love.window.getFullscreen() then return end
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

-- create the overlay's buttons for the current screen dimensions
local function build()
  L = makeLayout()
  if L.portrait then
    local sx, sw = L.SLIDER_X, L.SLIDER_W
    local bh, arrowW, yOff = L.bh, L.arrowW, L.yOff
    local rTracker = rowIndex("tracker")
    local rQuips = rowIndex("quips")
    local rDeck = rowIndex("deck")
    local tx = L.PX + L.PW - 44 - L.toggleW
    local deckY = L.ROW_Y[rDeck] + L.deckRowOff
    buttons = {
      tracker = UI.button("", tx, L.ROW_Y[rTracker] - yOff, L.toggleW, bh, function() selected = rTracker; Options.toggleTracker() end,
        { size = L.btnSize, color = { 0.12, 0.22, 0.30 } }),
      quips = UI.button("", tx, L.ROW_Y[rQuips] - yOff, L.toggleW, bh, function() selected = rQuips; Portrait.toggleQuips() end,
        { size = L.btnSize, color = { 0.12, 0.22, 0.30 } }),
      deckPrev = UI.button("<", sx, deckY, arrowW, bh, function() selected = rDeck; stepDeck(-1) end,
        { size = L.arrowSize, color = { 0.12, 0.22, 0.30 } }),
      deckNext = UI.button(">", sx + sw - arrowW, deckY, arrowW, bh, function() selected = rDeck; stepDeck(1) end,
        { size = L.arrowSize, color = { 0.12, 0.22, 0.30 } }),
      close = UI.button("Close", math.floor(L.cx - L.closeW / 2), L.closeY,
        L.closeW, L.closeH, function() Options.close() end, { size = L.closeSize }),
    }
    return
  end
  local sx, sw = L.SLIDER_X, L.SLIDER_W
  local bh, arrowW, yOff = L.bh, L.arrowW, L.yOff
  local rTracker = rowIndex("tracker")
  local rDeck = rowIndex("deck")
  buttons = {
    tracker = UI.button("", sx, L.ROW_Y[rTracker] - yOff, sw, bh, function() selected = rTracker; Options.toggleTracker() end,
      { size = L.btnSize, color = { 0.12, 0.22, 0.30 } }),
    deckPrev = UI.button("<", sx, L.ROW_Y[rDeck] - yOff, arrowW, bh, function() selected = rDeck; stepDeck(-1) end,
      { size = L.arrowSize, color = { 0.12, 0.22, 0.30 } }),
    deckNext = UI.button(">", sx + sw - arrowW, L.ROW_Y[rDeck] - yOff, arrowW, bh, function() selected = rDeck; stepDeck(1) end,
      { size = L.arrowSize, color = { 0.12, 0.22, 0.30 } }),
    close = UI.button("Close", math.floor(640 - L.closeW / 2), L.closeY,
      L.closeW, L.closeH, function() Options.close() end, { size = L.closeSize }),
  }
  if UI.mobile then
    local rQuips = rowIndex("quips")
    buttons.quips = UI.button("", sx, L.ROW_Y[rQuips] - yOff, sw, bh, function() selected = rQuips; Portrait.toggleQuips() end,
      { size = L.btnSize, color = { 0.12, 0.22, 0.30 } })
  else
    local rSize = rowIndex("size")
    local rFull = rowIndex("full")
    buttons.smaller = UI.button("<", sx, L.ROW_Y[rSize] - yOff, arrowW, bh, function() selected = rSize; stepSize(-1) end,
      { size = L.arrowSize, color = { 0.12, 0.22, 0.30 } })
    buttons.larger = UI.button(">", sx + sw - arrowW, L.ROW_Y[rSize] - yOff, arrowW, bh, function() selected = rSize; stepSize(1) end,
      { size = L.arrowSize, color = { 0.12, 0.22, 0.30 } })
    buttons.full = UI.button("", sx, L.ROW_Y[rFull] - yOff, sw, bh, function() selected = rFull; Options.toggleFullscreen() end,
      { size = L.btnSize, color = { 0.12, 0.22, 0.30 } })
  end
end

function Options.show()
  build()
  Options.open = true
  selected = 1
  dragging = nil
  dragTouchId = nil
end

function Options.resize()
  if buttons then build() end
end

function Options.close()
  Options.open = false
  dragging = nil
  dragTouchId = nil
  Options.save()
end

-- slider hit-testing and mouse x -> value
local function sliderValueAt(mx)
  return (mx - L.SLIDER_X) / L.SLIDER_W
end

local function overSlider(row, mx, my)
  local y = L.ROW_Y[row] + L.trackYOff
  local padX = UI.mobile and 28 or 12
  local padY = UI.mobile and 38 or 18
  return mx >= L.SLIDER_X - padX and mx <= L.SLIDER_X + L.SLIDER_W + padX and my >= y - padY and my <= y + padY
end

-- animate buttons, refresh their labels and follow a slider drag
function Options.update(dt)
  for _, b in pairs(buttons) do b:update(dt) end
  if buttons.full then buttons.full.label = love.window.getFullscreen() and "On" or "Off" end
  if buttons.quips then buttons.quips.label = Portrait.quips and "On" or "Off" end
  buttons.tracker.label = Options.tracker and "On" or "Off"
  if dragging and not dragTouchId then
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
  local y = L.ROW_Y[row]
  local active = selected == row
  UI.text(label, L.labelX, y, L.labelSize, active and UI.GOLD or UI.CREAM, "left", L.labelW, true)
  local ty = y + L.trackYOff
  local th = L.trackH
  local r = th / 2
  lg.setColor(0, 0, 0, 0.45)
  lg.rectangle("fill", L.SLIDER_X, ty - r, L.SLIDER_W, th, r, r)
  lg.setColor(0.86, 0.68, 0.28, 1)
  lg.rectangle("fill", L.SLIDER_X, ty - r, L.SLIDER_W * value, th, r, r)
  local kx = L.SLIDER_X + L.SLIDER_W * value
  lg.setColor(0, 0, 0, 0.35)
  lg.circle("fill", kx + 2, ty + 3, L.knobR)
  lg.setColor(active and { 1, 0.92, 0.6 } or UI.CREAM)
  lg.circle("fill", kx, ty, L.knobR)
  lg.setColor(0.45, 0.07, 0.10)
  lg.setLineWidth(UI.mobile and 3 or 2)
  lg.circle("line", kx, ty, L.knobR)
  lg.setLineWidth(1)
  UI.text(string.format("%d%%", math.floor(value * 100 + 0.5)),
    L.portrait and L.labelX or (L.SLIDER_X + L.SLIDER_W + L.pctGap), y, L.labelSize, UI.CREAM,
    L.portrait and "right" or "left", L.pctW)
end

function Options.draw()
  local cx = L.cx or 640
  lg.setColor(0, 0, 0, 0.6)
  lg.rectangle("fill", UI.left, UI.top, UI.right - UI.left, UI.bottom - UI.top)
  UI.panel(L.PX, L.PY, L.PW, L.PH, 0.95)
  UI.ctext("Options", cx, L.titleY, L.titleSize, UI.GOLD, true)

  drawSlider(1, "Music volume", Options.music)
  drawSlider(2, "Sound effects", Options.sfx)
  local note
  if Sfx.muted then note = UI.mobile and "Sound is muted" or "Sound is muted (M)"
  elseif not Music.enabled then note = UI.mobile and "Music is switched off" or "Music is switched off (N)" end
  if note then UI.ctext(note, cx, L.ROW_Y[2] + L.noteOff, L.noteSize, { 0.95, 0.85, 0.65, 0.85 }) end

  if not UI.mobile then
    local rSize, rFull = rowIndex("size"), rowIndex("full")
    local fs = love.window.getFullscreen()
    UI.text("Window size", L.labelX, L.ROW_Y[rSize], L.labelSize, selected == rSize and UI.GOLD or UI.CREAM, "left", L.labelW, true)
    local w, h = love.window.getMode()
    UI.text(fs and "Fullscreen" or string.format("%d × %d", w, h), L.SLIDER_X, L.ROW_Y[rSize], L.labelSize,
      fs and UI.DIM or UI.CREAM, "center", L.SLIDER_W)
    if not fs then
      buttons.smaller:draw()
      buttons.larger:draw()
    end

    UI.text("Fullscreen", L.labelX, L.ROW_Y[rFull], L.labelSize, selected == rFull and UI.GOLD or UI.CREAM, "left", L.labelW, true)
    buttons.full:draw()
  end

  local rTracker = rowIndex("tracker")
  UI.text("Card tracker", L.labelX, L.ROW_Y[rTracker], L.labelSize, selected == rTracker and UI.GOLD or UI.CREAM, "left", L.labelW, true)
  buttons.tracker:draw()

  if UI.mobile then
    local rQuips = rowIndex("quips")
    UI.text("Opponent quips", L.labelX, L.ROW_Y[rQuips], L.labelSize, selected == rQuips and UI.GOLD or UI.CREAM, "left", L.labelW, true)
    buttons.quips:draw()
  end

  local rDeck = rowIndex("deck")
  local st = Art.style()
  UI.text("Card deck", L.labelX, L.ROW_Y[rDeck], L.labelSize, selected == rDeck and UI.GOLD or UI.CREAM, "left", L.labelW, true)
  local deckTextY = L.portrait and (L.ROW_Y[rDeck] + L.deckRowOff + L.yOff) or L.ROW_Y[rDeck]
  UI.text(st.name, L.SLIDER_X, deckTextY, L.labelSize, UI.CREAM, "center", L.SLIDER_W)
  buttons.deckPrev:draw()
  buttons.deckNext:draw()
  if L.blurbW then
    UI.text(st.blurb, cx - L.blurbW / 2, L.blurbY, L.blurbSize, { 0.95, 0.85, 0.65, 0.85 }, "center", L.blurbW)
  else
    UI.ctext(st.blurb, cx, L.blurbY, L.blurbSize, { 0.95, 0.85, 0.65, 0.85 })
  end
  -- a fan of sample cards in the chosen style: the back, an ace, a pip card and a king
  local sample = { false, C.id(2, 1), C.id(3, 5), C.id(1, 10) }
  for i, c in ipairs(sample) do
    local k = i - 2.5
    Art.drawCard(c or nil, L.fanX + k * L.fanStep, L.fanY + math.abs(k) * 6, L.fanW, k * 0.12, c and true or false)
  end

  buttons.close:draw()
  if UI.mobile then
    UI.ctext("Tap outside to close", cx, L.hintY, L.hintSize, { 1, 1, 1, 0.45 })
  else
    UI.ctext("Up / Down choose   ·   Left / Right change   ·   Esc closes", 640, L.hintY, L.hintSize, { 1, 1, 1, 0.45 })
  end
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
  local fs = (not UI.mobile) and love.window.getFullscreen() or false
  for name, btn in pairs(buttons) do
    if (fs and (name == "smaller" or name == "larger")) then
      -- size arrows are hidden in fullscreen
    elseif btn:mousepressed(x, y, b) then return end
  end
  -- clicking outside the panel closes it
  if x < L.PX or x > L.PX + L.PW or y < L.PY or y > L.PY + L.PH then Options.close() end
end

-- finish a drag: save, and play a sample sound for the effects slider
function Options.mousereleased()
  if dragging then
    local which = dragging
    dragging = nil
    dragTouchId = nil
    Options.save()
    if which == "sfx" then Sfx.play("play") end
  end
end

function Options.touchpressed(id, x, y)
  for row, which in ipairs({ "music", "sfx" }) do
    if overSlider(row, x, y) then
      selected = row
      dragging = which
      dragTouchId = id
      setValue(which, sliderValueAt(x))
      return
    end
  end
  Options.mousepressed(x, y, 1)
end

function Options.touchmoved(id, x, y)
  if dragging and dragTouchId == id then
    setValue(dragging, sliderValueAt(x))
  end
end

function Options.touchreleased(id)
  if dragging and dragTouchId == id then
    dragTouchId = nil
    Options.mousereleased()
  end
end

function Options.keypressed(key)
  local rowKey = ROW_KEY[selected]
  if key == "escape" or key == "o" then Options.close()
  elseif key == "up" then selected = (selected - 2) % ROWS + 1
  elseif key == "down" or key == "tab" then selected = selected % ROWS + 1
  elseif key == "left" or key == "right" then
    local dir = key == "left" and -1 or 1
    if rowKey == "music" then nudge("music", dir)
    elseif rowKey == "sfx" then nudge("sfx", dir)
    elseif rowKey == "size" then stepSize(dir)
    elseif rowKey == "full" then Options.toggleFullscreen()
    elseif rowKey == "tracker" then Options.toggleTracker()
    elseif rowKey == "quips" then Portrait.toggleQuips()
    else stepDeck(dir) end
  elseif key == "return" or key == "kpenter" or key == "space" then
    if rowKey == "full" then Options.toggleFullscreen()
    elseif rowKey == "tracker" then Options.toggleTracker()
    elseif rowKey == "quips" then Portrait.toggleQuips()
    else Options.close() end
  end
end

return Options
