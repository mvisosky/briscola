-- Result screen: final score, each side's counting cards, match standing and the
-- opponents' parting reactions.
local lg = love.graphics
local C = require "src.cards"
local Art = require "src.art"
local UI = require "src.ui"
local AI = require "src.ai"
local Stats = require "src.stats"
local Portrait = require "src.portrait"
local Match = require "src.match"

local Result = {}
local game, level, buttons, t, counting, opp, partner, n, match

-- Enter / Play again: the next game of the match, a new match of the same length, or another single game
local function again()
  if match and not Match.winner(match) then SwitchScene("play", level, n, match)
  else SwitchScene("play", level, n, match and Match.new(match.bestOf)) end
end

-- the cards worth points, most valuable first
local function countingCards(list)
  local r = {}
  for _, c in ipairs(list) do if C.points(c) > 0 then r[#r + 1] = c end end
  table.sort(r, function(a, b)
    if C.points(a) ~= C.points(b) then return C.points(a) > C.points(b) end
    return a < b
  end)
  return r
end

-- ctx: { n = 2|4, seats = { [p] = { portrait = , name = } }, match = Match or nil } from the play scene
function Result.enter(g, lvl, ctx)
  game, level, t = g, lvl, 0
  ctx = ctx or {}
  n = ctx.n or 2
  match = ctx.match
  local seats = ctx.seats or {}
  opp = seats[2] and seats[2].portrait or Portrait.new(lvl)
  partner = (n == 4 and seats[3]) and seats[3].portrait or nil
  Result.others = (n == 4 and seats[4]) and seats[4].portrait or nil
  local r = g:result()
  local mw = match and Match.winner(match)
  if r == 2 then opp:event("gameWon") elseif r == 1 then opp:event("gameLost") else opp:setBase("neutral") end
  if partner then
    if r == 1 then partner:event("gameWon") elseif r == 2 then partner:event("gameLost") else partner:setBase("neutral") end
  end
  counting = { countingCards(g.captured[1]), countingCards(g.captured[2]) }
  buttons = {
    UI.button((match and not mw) and "Next game" or (match and "New match" or "Play again"), 640 - 250, 708, 230, 56, again, { size = 24, color = { 0.16, 0.38, 0.20 } }),
    UI.button("Main menu", 640 + 20, 708, 230, 56, function() SwitchScene("menu") end, { size = 24 }),
  }
end

-- animate portraits and buttons (in autoplay: screenshot, then quit)
function Result.update(dt)
  t = t + dt
  opp:update(dt)
  if partner then partner:update(dt) end
  if AUTOPLAY and t > 2 and not Result.shot then
    Result.shot = true
    lg.captureScreenshot("result.png")
  elseif AUTOPLAY and t > 3 then
    love.event.quit()
  end
  for _, b in ipairs(buttons) do b:update(dt) end
end

-- short opponent name for headings
local function short(pt) return Portrait.SHORT[pt.level] or pt:name() end

-- headline, score line, info lines, the two card rows, portraits and buttons
function Result.draw()
  local r = game:result()
  local title, color
  local them = n == 4 and (short(opp) .. " & " .. short(Result.others)) or opp:name()
  if r == 1 then title, color = n == 4 and "Your team wins!" or "You win!", { 0.65, 1, 0.6, 1 }
  elseif r == 2 then title, color = them .. (n == 4 and " win" or " wins"), { 1, 0.6, 0.5, 1 }
  else title, color = "A draw — 60 each", UI.GOLD end
  local mw = match and Match.winner(match)
  if mw == 1 then title, color = n == 4 and "Your team wins the match!" or "You win the match!", { 0.65, 1, 0.6, 1 }
  elseif mw == 2 then title, color = them .. (n == 4 and " win the match" or " wins the match"), { 1, 0.6, 0.5, 1 } end
  local pop = math.min(1, t * 3)
  UI.ctext(title, 640, 30 + (1 - pop) * 20, 64, { color[1], color[2], color[3], pop }, true)
  local us = n == 4 and ("You & " .. short(partner)) or "You"
  UI.ctext(string.format("%s  %d   —   %d  %s", us, game.scores[1], game.scores[2], them), 640, 112, 34, UI.CREAM, true)
  local key = Stats.key(level, n)
  local info = (n == 4 and "2 vs 2   ·   " or "") .. AI.LABELS[level] .. " difficulty   ·   " .. Stats.line(key)
  -- cards still in the deck or hands mean the game was ended early
  local unplayed = #game.deck
  for p = 1, game.n do unplayed = unplayed + #game.hands[p] end
  if unplayed > 0 then
    info = "Ended early — " .. unplayed .. " cards left unplayed   ·   " .. info
  end
  UI.ctext(info, 640, 158, 16, UI.DIM)
  if match then
    local line = string.format("%s  ·  game %d   ·   Match:  %s %d  –  %d %s", Match.label(match.bestOf),
      Match.gameNo(match) - 1, n == 4 and "Your team" or "You", match.wins[1], match.wins[2], them)
    UI.ctext(line, 640, 184, 18, UI.GOLD)
  end

  local rows
  if n == 4 then
    rows = { { "Your team's counting cards", 1, 330 }, { them .. "'s counting cards", 2, 555 } }
  else
    rows = { { "Your counting cards", 1, 330 }, { opp:name() .. "'s counting cards", 2, 555 } }
  end
  for _, row in ipairs(rows) do
    local label, p, y = row[1], row[2], row[3]
    local cards = counting[p]
    UI.panel(60, y - 100, 1160, 200, 0.55)
    UI.text(label, 80, y - 92, 18, UI.GOLD)
    UI.text(game.scores[p] .. " pts  ·  " .. #game.captured[p] .. " cards taken", 80, y + 72, 15, UI.DIM)
    local k = #cards
    if k == 0 then
      UI.ctext("No counting cards", 640, y - 10, 20, UI.DIM)
    else
      local w = 74
      local step = math.min(w + 8, 1080 / math.max(1, k))
      local x0 = 640 - step * (k - 1) / 2
      for i, c in ipairs(cards) do
        -- cards slide and fade in one after another
        local appear = math.min(1, math.max(0, (t - 0.2 - i * 0.04) * 5))
        Art.drawCard(c, x0 + (i - 1) * step, y + (1 - appear) * 30, w, 0, true, { alpha = appear })
      end
    end
  end

  -- the opponent (and your partner), with their final expressions and parting words
  opp:draw(130, 92, 96)
  opp:drawPlaque(130, 92, 96)
  opp:drawBubble(62, 194, 130, 184)
  if partner then
    partner:draw(1150, 92, 96)
    partner:drawPlaque(1150, 92, 96)
    partner:drawBubble(1218, 194, 1150, 184, true)
  end

  for _, b in ipairs(buttons) do b:draw() end
end

-- input: buttons, Enter/Space to play again, Esc for the menu
function Result.mousepressed(x, y, b)
  for _, btn in ipairs(buttons) do if btn:mousepressed(x, y, b) then return end end
end

function Result.keypressed(key)
  if key == "return" or key == "space" then again()
  elseif key == "escape" then SwitchScene("menu") end
end

return Result
