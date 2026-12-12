-- Briscola entry point: LÖVE callbacks, scene switching and developer command-line flags.
--
-- "--test" is checked first so the headless test run can skip loading graphics and audio.
local TEST = false
for _, a in ipairs(arg or {}) do if a == "--test" then TEST = true end end

if TEST then
  function love.load(args)
    local code = require("tests.run")(args)
    love.event.quit(code)
  end
  return
end

local lg = love.graphics
local UI = require "src.ui"
local Art = require "src.art"
local Tween = require "src.tween"
local Stats = require "src.stats"
local Sfx = require "src.sfx"
local Music = require "src.music"
local C = require "src.cards"
local Options = require "src.options"

-- Each scene is a table with optional enter/update/draw/mousepressed/keypressed functions.
local scenes = {
  menu = require "src.scenes.menu",
  play = require "src.scenes.play",
  result = require "src.scenes.result",
}
-- the active scene, and whether the F2 card gallery is covering it
local current
local gallery = false

-- Global so any scene can change screens; extra arguments go to the new scene's enter().
function SwitchScene(name, ...)
  Tween.clear()
  current = scenes[name]
  if current.enter then current.enter(...) end
end

-- A shot plan is a timed script: once `t` seconds have passed, a step runs f() and/or saves
-- a screenshot, then the next step becomes current. `shots` is the index of that step.
local shots -- dev: --shots captures screenshots of key screens and quits
local shotT = 0
local shotPlan = {
  { t = 0.5, f = function() gallery = true end },
  { t = 1.0, shot = "gallery.png" },
  { t = 1.2, f = function() gallery = false end },
  { t = 1.8, shot = "menu.png" },
  { t = 1.9, f = function() Options.show() end },
  { t = 2.2, shot = "options.png" },
  { t = 2.3, f = function() Options.open = false end }, -- close without saving settings
  { t = 2.4, f = function() SwitchScene("play", "hard") end },
  { t = 8.4, shot = "play.png" },
  { t = 7.0, f = function() love.event.quit() end },
}

-- Parse developer flags (each may replace the shot plan), then set up settings, assets and
-- the main menu.
function love.load(args)
  for _, a in ipairs(args or {}) do
    if a == "--shots" then shots = 1 end
    local shots4 = a:match("^%-%-shots4=?(%w*)$")
    if shots4 then
      -- dev: screenshots of the 2 vs 2 menu, table and talk menu
      shotPlan = {
        { t = 0.3, f = function() scenes.menu.keypressed("tab") end },
        { t = 0.8, shot = "menu4.png" },
        { t = 0.85, f = function() scenes.menu.mousepressed(520, 685, 1) end }, -- How to play
        { t = 0.95, shot = "rules4.png" },
        { t = 1.0, f = function() SwitchScene("play", shots4 ~= "" and shots4 or "hard", 4) end },
        { t = 6.5, shot = "table4.png" },
        { t = 6.7, f = function() scenes.play.devOpenTalk() end },
        { t = 7.2, shot = "talk4.png" },
        { t = 7.4, f = function() scenes.menu.keypressed("tab") love.event.quit() end },
      }
      shots = 1
    end
    if a == "--decks" then
      -- dev: the 40-card gallery in every deck style (deck_<id>.png), with render times
      shotPlan = {}
      local t = 0.3
      for _, st in ipairs(Art.STYLES) do
        shotPlan[#shotPlan + 1] = { t = t, f = function()
          local t0 = love.timer.getTime()
          Art.setStyle(st.id)
          print(string.format("%-11s rendered in %.0f ms", st.name, (love.timer.getTime() - t0) * 1000))
          gallery = true
        end }
        shotPlan[#shotPlan + 1] = { t = t + 0.3, shot = "deck_" .. st.id .. ".png" }
        t = t + 0.5
      end
      shotPlan[#shotPlan + 1] = { t = t, f = function() love.event.quit() end }
      shots = 1
    end
    local shot4 = a:match("^%-%-shot4=?(%w*)$")
    if shot4 then
      -- dev: play a 2 vs 2 game and save a README-style gameplay screenshot (gameplay4.png)
      SHOWCASE4 = true
      shotPlan = { { t = 0.3, f = function() SwitchScene("play", shot4 ~= "" and shot4 or "hard", 4) end } }
      shots = 1
    end
    local auto4 = a:match("^%-%-autoplay4=?(%w*)$")
    if auto4 then
      -- dev: a hands-off 2 vs 2 game (the human seat plays and talks with the medium AI)
      AUTOPLAY = 3
      shotPlan = {
        { t = 0.3, f = function() SwitchScene("play", auto4 ~= "" and auto4 or "medium", 4) end },
        { t = 7.0, shot = "midgame4a.png" },
        { t = 12.0, shot = "midgame4b.png" },
        { t = 300, f = function() love.event.quit() end },
      }
      shots = 1
    end
    local wavSecs, wavSong = a:match("^%-%-musicwav=?(%d*),?(%d*)$")
    if wavSecs then
      -- dev: render each song (or just song N) offline to musicN.wav in the save folder, print stats, quit
      local M = require("src.music")
      local songs = {}
      if wavSong ~= "" then songs[1] = math.max(1, math.min(#M.STYLES, tonumber(wavSong)))
      else for i = 1, #M.STYLES do songs[i] = i end end
      for _, i in ipairs(songs) do
        local name = "music" .. i .. ".wav"
        local stats = M.renderWav(name, tonumber(wavSecs) or 107, i)
        print(string.format("%-18s rendered in %.2fs  peak %.3f  rms %.3f  -> %s/%s", M.STYLES[i].name,
          stats.renderSeconds, stats.peak, stats.rms, love.filesystem.getSaveDirectory(), name))
      end
      love.event.quit()
      return
    end
    local autoLevel = a:match("^%-%-autoplay=(%w+)$")
    if a == "--autoplay" or autoLevel then
      -- dev: play a whole game hands-off at 3x speed, screenshot mid-game and the result, then quit
      AUTOPLAY = 3
      shotPlan = {
        { t = 0.3, f = function() SwitchScene("play", autoLevel or "hard") end },
        { t = 9.0, shot = "midgame.png" },
        { t = 300, f = function() love.event.quit() end },
      }
      shots = 1
    end
  end
  lg.setDefaultFilter("linear", "linear")
  love.math.setRandomSeed(os.time())
  Options.load()
  Options.applyDeck() -- before Art.load draws the cards
  if not shots and not UI.mobile then Options.applyWindow() end -- dev screenshots and mobile keep native window size
  UI.resize(lg.getDimensions())
  Art.largeIndices = UI.phoneFactor > 0.5
  Art.buildFelt(lg.getDimensions())
  Art.load() -- after any window-mode change, which can wipe canvases
  Stats.load()
  Sfx.load()
  Music.load()
  Options.applyVolumes()
  require("src.portrait").loadSettings()
  SwitchScene("menu")
end

-- Keep the virtual layout and the felt background matched to the window.
function love.resize(w, h)
  UI.resize(w, h)
  local wantLarge = UI.phoneFactor > 0.5
  if Art.largeIndices ~= wantLarge then
    Art.largeIndices = wantLarge
    Art.reload()
  end
  Art.buildFelt(w, h)
  if Options.resize then Options.resize() end
  if current and current.resize then current.resize() end
end

-- Per frame: music, the developer shot plan, then either the Options overlay or the scene.
function love.update(dt)
  -- cap long frames (window drag, loading hitch) so animations don't jump
  dt = math.min(dt, 1 / 20)
  Music.update(dt, Sfx.muted)
  if shots then
    shotT = shotT + dt
    local step = shotPlan[shots]
    if step and shotT >= step.t then
      shots = shots + 1
      if step.f then step.f() end
      if step.shot then lg.captureScreenshot(step.shot) end
    end
  end
  -- the overlay pauses whatever is underneath
  if Options.open then Options.update(dt) return end
  if current.update then current.update(dt) end
end

function love.quit()
  if not shots and not UI.mobile then Options.rememberWindow() end -- dev runs and mobile don't save window size
end

-- F2 view: all 40 card faces, one suit per row.
local function drawGallery()
  lg.setColor(0.02, 0.09, 0.05, 0.98)
  lg.rectangle("fill", 0, 0, UI.VW, UI.VH)
  local w = 104
  local h = w * Art.H / Art.W
  for s = 1, 4 do
    for r = 1, 10 do
      Art.drawCard(C.id(s, r), 80 + (r - 1) * 124, 100 + (s - 1) * 182, w, 0, true, { shadow = false })
    end
  end
  UI.ctext("All 40 cards  —  F2 to close", 640, 770, 18, UI.GOLD)
  return h
end

-- The felt is drawn in real pixels; everything else is drawn in the 1280x800 virtual
-- space, scaled and centred in the window.
function love.draw()
  Art.drawFelt()
  lg.push()
  lg.translate(UI.ox, UI.oy)
  lg.scale(UI.scale)
  if current.draw then current.draw() end
  if Options.open then Options.draw() end
  if gallery then drawGallery() end
  lg.pop()
end

local lastTouchAt, lastTouchX, lastTouchY = -1, 0, 0
local lastTouchRelAt = -1

-- Input goes to the topmost layer only: gallery, then Options, then the current scene.
function love.mousepressed(x, y, b, istouch)
  if UI.mobile and istouch then return end
  if UI.mobile and (love.timer.getTime() - lastTouchAt) < 0.05 and math.abs(x - lastTouchX) < 16 and math.abs(y - lastTouchY) < 16 then return end
  if gallery then gallery = false return end
  local vx, vy = UI.toVirtual(x, y)
  if Options.open then Options.mousepressed(vx, vy, b) return end
  if current.mousepressed then current.mousepressed(vx, vy, b) end
end

function love.mousereleased(x, y, b, istouch)
  if UI.mobile and (istouch or (love.timer.getTime() - lastTouchRelAt) < 0.05) then return end
  if Options.open then Options.mousereleased() end
end

function love.touchpressed(id, x, y)
  lastTouchAt, lastTouchX, lastTouchY = love.timer.getTime(), x, y
  if gallery then gallery = false return end
  local vx, vy = UI.toVirtual(x, y)
  if Options.open then
    if Options.touchpressed then Options.touchpressed(id, vx, vy)
    else Options.mousepressed(vx, vy, 1) end
    return
  end
  if current.touchpressed then current.touchpressed(id, vx, vy)
  elseif current.mousepressed then current.mousepressed(vx, vy, 1) end
end

function love.touchmoved(id, x, y)
  local vx, vy = UI.toVirtual(x, y)
  if Options.open then
    if Options.touchmoved then Options.touchmoved(id, vx, vy) end
    return
  end
  if current.touchmoved then current.touchmoved(id, vx, vy) end
end

function love.touchreleased(id, x, y)
  lastTouchRelAt = love.timer.getTime()
  local vx, vy = UI.toVirtual(x, y)
  if Options.open then
    if Options.touchreleased then Options.touchreleased(id, vx, vy) end
    return
  end
  if current.touchreleased then current.touchreleased(id, vx, vy) end
end

-- F2, F11, M and N work everywhere; other keys go to the topmost layer.
function love.keypressed(key)
  if key == "f2" then gallery = not gallery return end
  if key == "f11" then Options.toggleFullscreen() return end
  if key == "m" then Sfx.toggleMute() return end
  if key == "n" then Music.toggle() return end
  if gallery then if key == "escape" then gallery = false end return end
  if Options.open then Options.keypressed(key) return end
  if current.keypressed then current.keypressed(key) end
end
