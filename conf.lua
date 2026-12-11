-- LÖVE configuration, read before main.lua. With "--test" the game runs headless:
-- no window and no audio.
local TEST = false
for _, a in ipairs(arg or {}) do
  if a == "--test" then TEST = true end
end

function love.conf(t)
  -- name of the save folder holding settings and stats
  t.identity = "briscola"
  t.version = "11.5"
  t.console = false
  if TEST then
    t.window = false
    t.modules.audio = false
    t.modules.sound = false
    return
  end
  local mobile = love._os == "Android" or love._os == "iOS"
  t.window.title = "Briscola"
  t.window.width = 1280
  t.window.height = 800
  t.window.minwidth = 800
  t.window.minheight = 500
  t.window.resizable = not mobile
  t.window.fullscreen = mobile
  t.window.vsync = 1
  t.window.msaa = 4
  t.window.highdpi = true
end
