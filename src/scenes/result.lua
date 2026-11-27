local lg = love.graphics
local C = require "src.cards"
local Art = require "src.art"
local UI = require "src.ui"
local AI = require "src.ai"
local Stats = require "src.stats"

local Result = {}
local game, level, buttons, t, counting

local function countingCards(list)
  local r = {}
  for _, c in ipairs(list) do if C.points(c) > 0 then r[#r + 1] = c end end
  table.sort(r, function(a, b)
    if C.points(a) ~= C.points(b) then return C.points(a) > C.points(b) end
    return a < b
  end)
  return r
end

function Result.enter(g, lvl)
  game, level, t = g, lvl, 0
  counting = { countingCards(g.captured[1]), countingCards(g.captured[2]) }
  buttons = {
    UI.button("Play again", 640 - 250, 700, 230, 60, function() SwitchScene("play", level) end, { size = 24, color = { 0.16, 0.38, 0.20 } }),
    UI.button("Main menu", 640 + 20, 700, 230, 60, function() SwitchScene("menu") end, { size = 24 }),
  }
end

function Result.update(dt)
  t = t + dt
  if AUTOPLAY and t > 2 and not Result.shot then
    Result.shot = true
    lg.captureScreenshot("result.png")
  elseif AUTOPLAY and t > 3 then
    love.event.quit()
  end
  for _, b in ipairs(buttons) do b:update(dt) end
end

function Result.draw()
  local r = game:result()
  local title, color
  if r == 1 then title, color = "You win!", { 0.65, 1, 0.6, 1 }
  elseif r == 2 then title, color = "The computer wins", { 1, 0.6, 0.5, 1 }
  else title, color = "A draw — 60 each", UI.GOLD end
  local pop = math.min(1, t * 3)
  UI.ctext(title, 640, 30 + (1 - pop) * 20, 64, { color[1], color[2], color[3], pop }, true)
  UI.ctext(string.format("You  %d   —   %d  Computer", game.scores[1], game.scores[2]), 640, 112, 34, UI.CREAM, true)
  local info = AI.LABELS[level] .. " difficulty   ·   " .. Stats.line(level)
  local unplayed = #game.deck + #game.hands[1] + #game.hands[2]
  if unplayed > 0 then
    info = "Ended early — " .. unplayed .. " cards left unplayed   ·   " .. info
  end
  UI.ctext(info, 640, 158, 16, UI.DIM)

  local rows = { { "Your counting cards", 1, 300 }, { "Computer's counting cards", 2, 530 } }
  for _, row in ipairs(rows) do
    local label, p, y = row[1], row[2], row[3]
    local cards = counting[p]
    UI.panel(60, y - 100, 1160, 200, 0.55)
    UI.text(label, 80, y - 92, 18, UI.GOLD)
    UI.text(game.scores[p] .. " pts  ·  " .. #game.captured[p] .. " cards taken", 80, y + 72, 15, UI.DIM)
    local n = #cards
    if n == 0 then
      UI.ctext("No counting cards", 640, y - 10, 20, UI.DIM)
    else
      local w = 74
      local step = math.min(w + 8, 1080 / math.max(1, n))
      local x0 = 640 - step * (n - 1) / 2
      for i, c in ipairs(cards) do
        local appear = math.min(1, math.max(0, (t - 0.2 - i * 0.04) * 5))
        Art.drawCard(c, x0 + (i - 1) * step, y + (1 - appear) * 30, w, 0, true, { alpha = appear })
      end
    end
  end

  for _, b in ipairs(buttons) do b:draw() end
end

function Result.mousepressed(x, y, b)
  for _, btn in ipairs(buttons) do if btn:mousepressed(x, y, b) then return end end
end

function Result.keypressed(key)
  if key == "return" or key == "space" then SwitchScene("play", level)
  elseif key == "escape" then SwitchScene("menu") end
end

return Result
