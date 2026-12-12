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

local function buildButtons()
  local mw = match and Match.winner(match)
  if UI.portrait then
    local by = 1280 + UI.extraY - 108
    local bw, bh, bsz = 326, 82, 32
    buttons = {
      UI.button((match and not mw) and "Next game" or (match and "New match" or "Play again"), 360 - bw - 14, by, bw, bh, again, { size = bsz, color = { 0.16, 0.38, 0.20 } }),
      UI.button("Main menu", 360 + 14, by, bw, bh, function() SwitchScene("menu") end, { size = bsz }),
    }
    return
  end
  local pf = UI.phoneFactor
  local bw = math.floor(230 + 50 * pf + 0.5)
  local bh = math.floor(56 + 12 * pf + 0.5)
  local by = math.floor(708 - 10 * pf + 0.5)
  local bsz = math.floor(24 + 6 * pf + 0.5)
  buttons = {
    UI.button((match and not mw) and "Next game" or (match and "New match" or "Play again"), 640 - bw - 20, by, bw, bh, again, { size = bsz, color = { 0.16, 0.38, 0.20 } }),
    UI.button("Main menu", 640 + 20, by, bw, bh, function() SwitchScene("menu") end, { size = bsz }),
  }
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
  if r == 2 then opp:event("gameWon") elseif r == 1 then opp:event("gameLost") else opp:setBase("neutral") end
  if partner then
    if r == 1 then partner:event("gameWon") elseif r == 2 then partner:event("gameLost") else partner:setBase("neutral") end
  end
  counting = { countingCards(g.captured[1]), countingCards(g.captured[2]) }
  buildButtons()
end

function Result.resize()
  if game then buildButtons() end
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
  local pf, ex = UI.phoneFactor, UI.extraX
  local pop = math.min(1, t * 3)
  if UI.portrait then
    local ey = UI.extraY
    local topY = -ey
    local by = 1280 + ey - 108
    local cx = 360
    UI.text(title, 24, topY + 18 + (1 - pop) * 20, 48, { color[1], color[2], color[3], pop }, "center", 672, true)
    local us = n == 4 and ("You & " .. short(partner)) or "You"
    UI.text(us, 24, topY + 82, 23, { 0.72, 0.96, 0.72, 1 }, "center", 300, true)
    UI.text(tostring(game.scores[1]), 24, topY + 112, 42, UI.CREAM, "center", 300, true)
    UI.text("—", 324, topY + 116, 34, UI.DIM, "center", 72)
    UI.text(them, 396, topY + 82, 23, { 1, 0.76, 0.70, 1 }, "center", 300, true)
    UI.text(tostring(game.scores[2]), 396, topY + 112, 42, UI.CREAM, "center", 300, true)
    local key = Stats.key(level, n)
    local info = (n == 4 and "2 vs 2   ·   " or "") .. AI.LABELS[level] .. " difficulty   ·   " .. Stats.line(key)
    local unplayed = #game.deck
    for p = 1, game.n do unplayed = unplayed + #game.hands[p] end
    if unplayed > 0 then
      info = "Ended early — " .. unplayed .. " cards left unplayed   ·   " .. info
    end
    UI.text(info, 24, topY + 168, 20, UI.DIM, "center", 672)
    if match then
      local line = string.format("%s  ·  game %d   ·   Match:  %s %d  –  %d %s", Match.label(match.bestOf),
        Match.gameNo(match) - 1, n == 4 and "Your team" or "You", match.wins[1], match.wins[2], them)
      UI.text(line, 24, topY + (unplayed > 0 and 220 or 198), 21, UI.GOLD, "center", 672)
    end
    local ptw, py = 76, topY + (match and 308 or 284)
    local ox = partner and 190 or 360
    opp:draw(ox, py, ptw)
    opp:drawPlaque(ox, py, ptw)
    opp:drawBubble(ox - 50, py + 94, ox, py + 84)
    if partner then
      local rx = 530
      partner:draw(rx, py, ptw)
      partner:drawPlaque(rx, py, ptw)
      partner:drawBubble(rx + 50, py + 94, rx, py + 84, true)
    end
    local panelsTop = py + 132
    local gap = 22
    local panelH = math.min(276, math.max(256, math.floor((by - 20 - panelsTop - gap) / 2)))
    local totalH = panelH * 2 + gap
    local startY = panelsTop + math.max(0, math.floor((by - 20 - panelsTop - totalH) / 2))
    local rows = n == 4
      and { { "Your team's counting cards", 1, startY }, { them .. "'s counting cards", 2, startY + panelH + gap } }
      or { { "Your counting cards", 1, startY }, { opp:name() .. "'s counting cards", 2, startY + panelH + gap } }
    local px, pw = 20, 680
    local cardYOff = math.floor((44 + (panelH - 40)) / 2)
    for _, row in ipairs(rows) do
      local label, p, ry = row[1], row[2], row[3]
      local cards = counting[p]
      UI.panel(px, ry, pw, panelH, 0.55)
      UI.text(label, px + 18, ry + 12, 24, UI.GOLD, "left", pw - 36)
      UI.text(game.scores[p] .. " pts  ·  " .. #game.captured[p] .. " cards taken", px + 18, ry + panelH - 36, 22, UI.DIM, "left", pw - 36)
      local k = #cards
      local cardY = ry + cardYOff
      if k == 0 then
        UI.ctext("No counting cards", cx, cardY - 14, 26, UI.DIM)
      else
        local w = 100
        local step = (k > 1) and math.min(w + 6, (pw - 36 - w) / (k - 1)) or 0
        local x0 = cx - step * (k - 1) / 2
        for i, c in ipairs(cards) do
          local appear = math.min(1, math.max(0, (t - 0.2 - i * 0.04) * 5))
          Art.drawCard(c, x0 + (i - 1) * step, cardY + (1 - appear) * 28, w, 0, true, { alpha = appear })
        end
      end
    end
    for _, b in ipairs(buttons) do b:draw() end
    return
  end
  UI.ctext(title, 640, 26 + (1 - pop) * 20, math.floor(64 + 8 * pf + 0.5), { color[1], color[2], color[3], pop }, true)
  local us = n == 4 and ("You & " .. short(partner)) or "You"
  UI.ctext(string.format("%s  %d   —   %d  %s", us, game.scores[1], game.scores[2], them), 640, 110, math.floor(34 + 6 * pf + 0.5), UI.CREAM, true)
  local key = Stats.key(level, n)
  local info = (n == 4 and "2 vs 2   ·   " or "") .. AI.LABELS[level] .. " difficulty   ·   " .. Stats.line(key)
  -- cards still in the deck or hands mean the game was ended early
  local unplayed = #game.deck
  for p = 1, game.n do unplayed = unplayed + #game.hands[p] end
  if unplayed > 0 then
    info = "Ended early — " .. unplayed .. " cards left unplayed   ·   " .. info
  end
  UI.ctext(info, 640, 158, math.floor(16 + 6 * pf + 0.5), UI.DIM)
  if match then
    local line = string.format("%s  ·  game %d   ·   Match:  %s %d  –  %d %s", Match.label(match.bestOf),
      Match.gameNo(match) - 1, n == 4 and "Your team" or "You", match.wins[1], match.wins[2], them)
    UI.ctext(line, 640, 186, math.floor(18 + 6 * pf + 0.5), UI.GOLD)
  end

  local rows
  if n == 4 then
    rows = { { "Your team's counting cards", 1, 330 }, { them .. "'s counting cards", 2, 555 } }
  else
    rows = { { "Your counting cards", 1, 330 }, { opp:name() .. "'s counting cards", 2, 555 } }
  end
  local px = math.floor(60 - ex * 0.7)
  local pw = math.floor(1160 + ex * 1.4)
  for _, row in ipairs(rows) do
    local label, p, y = row[1], row[2], row[3]
    local cards = counting[p]
    UI.panel(px, y - 100, pw, 200, 0.55)
    UI.text(label, px + 20, y - 92, math.floor(18 + 6 * pf + 0.5), UI.GOLD)
    UI.text(game.scores[p] .. " pts  ·  " .. #game.captured[p] .. " cards taken", px + 20, y + 72 - 4 * pf, math.floor(15 + 5 * pf + 0.5), UI.DIM)
    local k = #cards
    if k == 0 then
      UI.ctext("No counting cards", 640, y - 10, math.floor(20 + 6 * pf + 0.5), UI.DIM)
    else
      local w = math.floor(74 + 24 * pf + 0.5)
      local step = math.min(w + 8, (pw - 60) / math.max(1, k))
      local x0 = 640 - step * (k - 1) / 2
      for i, c in ipairs(cards) do
        -- cards slide and fade in one after another
        local appear = math.min(1, math.max(0, (t - 0.2 - i * 0.04) * 5))
        Art.drawCard(c, x0 + (i - 1) * step, y + (1 - appear) * 30, w, 0, true, { alpha = appear })
      end
    end
  end

  -- the opponent (and your partner), with their final expressions and parting words
  local ptw = math.floor(96 + 12 * pf + 0.5)
  local ox = math.floor(130 - ex * 0.5)
  opp:draw(ox, 92, ptw)
  opp:drawPlaque(ox, 92, ptw)
  opp:drawBubble(ox - 68, 194, ox, 184)
  if partner then
    local rx = math.floor(1150 + ex * 0.5)
    partner:draw(rx, 92, ptw)
    partner:drawPlaque(rx, 92, ptw)
    partner:drawBubble(rx + 68, 194, rx, 184, true)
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
