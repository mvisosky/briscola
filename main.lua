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

local scenes = {
  menu = require "src.scenes.menu",
  play = require "src.scenes.play",
  result = require "src.scenes.result",
}
local current
local gallery = false

function SwitchScene(name, ...)
  Tween.clear()
  current = scenes[name]
  if current.enter then current.enter(...) end
end

local shots -- dev: --shots captures screenshots of key screens and quits
local shotT = 0
local shotPlan = {
  { t = 0.5, f = function() gallery = true end },
  { t = 1.0, shot = "gallery.png" },
  { t = 1.2, f = function() gallery = false end },
  { t = 1.8, shot = "menu.png" },
  { t = 2.0, f = function() SwitchScene("play", "hard") end },
  { t = 8.0, shot = "play.png" },
  { t = 7.0, f = function() love.event.quit() end },
}

function love.load(args)
  for _, a in ipairs(args or {}) do
    if a == "--shots" then shots = 1 end
    local wavSecs = a:match("^%-%-musicwav=?(%d*)$")
    if wavSecs then
      -- dev: render the music offline to music.wav in the save folder, print stats, quit
      local stats = require("src.music").renderWav("music.wav", tonumber(wavSecs) or 107)
      print(string.format("rendered in %.2fs  peak %.3f  rms %.3f  -> %s/music.wav",
        stats.renderSeconds, stats.peak, stats.rms, love.filesystem.getSaveDirectory()))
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
  UI.resize(lg.getDimensions())
  Art.buildFelt(lg.getDimensions())
  Art.load()
  Stats.load()
  Sfx.load()
  Music.load()
  require("src.portrait").loadSettings()
  SwitchScene("menu")
end

function love.resize(w, h)
  UI.resize(w, h)
  Art.buildFelt(w, h)
end

function love.update(dt)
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
  if current.update then current.update(dt) end
end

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

function love.draw()
  Art.drawFelt()
  lg.push()
  lg.translate(UI.ox, UI.oy)
  lg.scale(UI.scale)
  if current.draw then current.draw() end
  if gallery then drawGallery() end
  lg.pop()
end

function love.mousepressed(x, y, b)
  if gallery then gallery = false return end
  local vx, vy = UI.toVirtual(x, y)
  if current.mousepressed then current.mousepressed(vx, vy, b) end
end

function love.keypressed(key)
  if key == "f2" then gallery = not gallery return end
  if key == "f11" then love.window.setFullscreen(not love.window.getFullscreen()) return end
  if key == "m" then Sfx.toggleMute() return end
  if key == "n" then Music.toggle() return end
  if gallery then if key == "escape" then gallery = false end return end
  if current.keypressed then current.keypressed(key) end
end
