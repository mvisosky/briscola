-- The table: human (player 1, bottom) vs computer (player 2, top).
local lg = love.graphics
local C = require "src.cards"
local Game = require "src.game"
local AI = require "src.ai"
local Art = require "src.art"
local UI = require "src.ui"
local Tween = require "src.tween"
local Stats = require "src.stats"
local Sfx = require "src.sfx"
local Music = require "src.music"
local Portrait = require "src.portrait"

local Play = {}

local HUMAN, CPU = 1, 2
local CW = 112
local CH = CW * Art.H / Art.W
local HAND_Y = { 800 - CH / 2 - 26, CH / 2 + 22 }
local HAND_GAP = 134
local DECK_X, DECK_Y = 190, 400
local TRUMP_X = DECK_X + 62
local TRICK_POS = { { x = 572, y = 405, r = -0.06 }, { x = 708, y = 395, r = 0.08 } }
local PILE = { { x = 1120, y = 610 }, { x = 1120, y = 190 } }
local PORTRAIT_X, PORTRAIT_Y, PORTRAIT_W = 958, 100, 114
local AI_MIN_THINK = { easy = 0.55, medium = 0.7, hard = 0.8, insane = 0.3 }

local nextDealer = CPU -- the human leads the first game

local S -- per-game state

---------------------------------------------------------------- sprites
local function newSprite(c, x, y, r, faceUp)
  local sp = { c = c, x = x, y = y, r = r or 0, flip = faceUp and 1 or 0, lift = 0, z = 0 }
  S.zc = S.zc + 1
  sp.z = S.zc
  S.sprites[c] = sp
  return sp
end

local function toTop(sp) S.zc = S.zc + 1; sp.z = S.zc end

local function moveSprite(sp, x, y, r, dur, faceUp, easing)
  local props = { x = x, y = y, r = r or 0 }
  if faceUp ~= nil then props.flip = faceUp and 1 or 0 end
  Tween.to(sp, dur, props, easing)
end

local function handPos(p, i, n)
  local x = 640 + (i - (n + 1) / 2) * HAND_GAP
  local r = (i - (n + 1) / 2) * 0.035
  if p == CPU then r = -r end
  return x, HAND_Y[p], r
end

local function layoutHand(p, dur)
  local hand = S.game.hands[p]
  for i, c in ipairs(hand) do
    local sp = S.sprites[c]
    local x, y, r = handPos(p, i, #hand)
    moveSprite(sp, x, y, r, dur or 0.35, p == HUMAN)
  end
end

---------------------------------------------------------------- flow helpers (run inside the flow coroutine)
local function wait(t)
  local e = 0
  while e < t do e = e + coroutine.yield() end
end

local function waitTweens()
  while Tween.anyActive() do coroutine.yield() end
end

local function toast(text, x, y, color)
  S.toasts[#S.toasts + 1] = { text = text, x = x, y = y, t = 0, color = color or UI.GOLD }
end

local function drawFromDeck(p, c)
  local isTrump = (c == S.game.trumpCard and #S.game.deck == 0)
  local sp = S.sprites[c]
  if not isTrump or not sp then
    sp = newSprite(c, DECK_X, DECK_Y, 0, false)
  end
  toTop(sp)
  Sfx.play("deal")
  layoutHand(p, 0.45)
end

local function aiChoose()
  local level = S.level
  local g = S.game:clone(true) -- include the public play history (used by Insane)
  local co = coroutine.create(function()
    return AI.choose(g, CPU, level, coroutine.yield)
  end)
  local elapsed = 0
  local result
  while true do
    local ok, r = coroutine.resume(co)
    if not ok then error(r) end
    if coroutine.status(co) == "dead" then result = r break end
    elapsed = elapsed + coroutine.yield()
  end
  local minT = AI_MIN_THINK[level] or 0.6
  if elapsed < minT then wait(minT - elapsed) end
  return result
end

local function humanChoose()
  if AUTOPLAY then -- dev mode: the medium AI plays for the human
    wait(0.3)
    return AI.medium(S.game, HUMAN)
  end
  S.awaiting = true
  S.choice = nil
  while not S.choice do coroutine.yield() end
  S.awaiting = false
  local i = S.choice
  S.choice = nil
  return i
end

-- Someone has passed 60: ask whether to stop now or play out the remaining cards.
local function askEndEarly()
  S.prompt = { winner = S.game.scores[HUMAN] > 60 and HUMAN or CPU, t = 0 }
  if AUTOPLAY then -- dev mode exercises the early-end path
    wait(1.5)
    lg.captureScreenshot("prompt.png")
    wait(0.5)
    S.prompt = nil
    return "end"
  end
  S.promptChoice = nil
  while not S.promptChoice do coroutine.yield() end
  local choice = S.promptChoice
  S.prompt, S.promptChoice = nil, nil
  return choice
end

local function playCard(p, i)
  local g = S.game
  local slot = #g.table + 1
  local c = g:play(p, i)
  local sp = S.sprites[c]
  sp.lift = 0
  toTop(sp)
  local pos = TRICK_POS[slot]
  moveSprite(sp, pos.x, pos.y, pos.r, 0.38, true)
  layoutHand(p, 0.35)
  wait(0.26) -- snap as the card lands on the felt
  Sfx.play("play")
  wait(0.14)
end

local function flow()
  local g = S.game
  -- deal: 3 each, alternating from the non-dealer
  local first = 3 - g.dealer
  S.status = "Shuffling..."
  Sfx.play("shuffle")
  wait(1.3)
  S.status = "Dealing..."
  -- remember the initial hands and hide them until dealt
  local order = {}
  for k = 1, 3 do
    order[#order + 1] = { p = first, c = g.hands[first][k], k = k }
    order[#order + 1] = { p = g.dealer, c = g.hands[g.dealer][k], k = k }
  end
  S.dealt = { [HUMAN] = 0, [CPU] = 0 }
  for _, d in ipairs(order) do
    local sp = newSprite(d.c, DECK_X, DECK_Y, 0, false)
    S.dealt[d.p] = S.dealt[d.p] + 1
    local x, y, r = handPos(d.p, d.k, 3)
    moveSprite(sp, x, y, r, 0.4, d.p == HUMAN)
    Sfx.play("deal")
    wait(0.14)
  end
  -- reveal briscola
  local tsp = newSprite(g.trumpCard, DECK_X, DECK_Y, 0, false)
  tsp.z = -1
  moveSprite(tsp, TRUMP_X, DECK_Y, math.pi / 2, 0.5, true)
  wait(0.3)
  Sfx.play("play", 0.6)
  wait(0.55)
  S.trumpShown = true
  toast("Briscola: " .. C.SUITS[g.trumpSuit], 640, 400, UI.GOLD)
  S.opp:event("start")
  wait(0.6)

  while not g:isOver() do
    -- each player plays one card
    while #g.table < 2 do
      local p = g.turn
      local leading = #g.table == 0
      if p == HUMAN then
        S.status = leading and "Your lead — choose a card" or ("Your turn — answer " .. S.oppName .. "'s card")
        playCard(p, humanChoose())
      else
        S.status = S.oppName .. " is thinking..."
        S.thinking = true
        S.opp:setBase("thinking")
        local i = aiChoose()
        S.thinking = false
        S.opp:setBase("neutral")
        playCard(p, i)
      end
    end
    -- resolve trick
    S.status = ""
    wait(0.45)
    local trickCards = { g.table[1].c, g.table[2].c }
    local played = {}
    for _, e in ipairs(g.table) do played[e.p] = e.c end
    local winnerCard = g.table[1].c
    if g:trickWinner() ~= g.table[1].p then winnerCard = g.table[2].c end
    local w, pts = g:resolve()
    S.highlight = winnerCard
    -- the opponent's running mood follows the score and recent momentum (public info only)
    S.opp:trick(w == CPU and pts or -pts, g.scores[CPU] - g.scores[HUMAN])
    -- the opponent reacts to big tricks, and gloats when trumping one of your 10s or 11s
    if w == CPU then
      local cc, hc = played[CPU], played[HUMAN]
      if C.suit(cc) == g.trumpSuit and C.suit(hc) ~= g.trumpSuit and C.points(hc) >= 10 then
        S.opp:event("briscola")
      elseif pts >= 10 then
        S.opp:event("bigWin")
      end
    elseif pts >= 10 then
      S.opp:event("bigLoss")
    end
    local msg
    if w == HUMAN then msg = pts > 0 and ("You take the trick  +" .. pts) or "You take the trick"
    else msg = pts > 0 and (S.oppName .. " takes the trick  +" .. pts) or (S.oppName .. " takes the trick") end
    toast(msg, 640, 290, w == HUMAN and { 0.6, 1, 0.6, 1 } or { 1, 0.65, 0.55, 1 })
    wait(0.9)
    S.highlight = nil
    for _, c in ipairs(trickCards) do
      local sp = S.sprites[c]
      toTop(sp)
      local jx, jy = love.math.random(-6, 6), love.math.random(-6, 6)
      moveSprite(sp, PILE[w].x + jx, PILE[w].y + jy, love.math.random() * 0.3 - 0.15, 0.45, false, "inOutCubic")
      sp.pile = w
    end
    Sfx.play("deal", 0.7) -- trick swept into the winner's pile
    wait(0.5)
    S.shownScores[w] = g.scores[w]
    -- winner decided before the last trick: offer to end early (asked once per game)
    if not S.decided and (g.scores[HUMAN] > 60 or g.scores[CPU] > 60) and not g:isOver() then
      S.decided = true
      S.status = ""
      S.opp:event(g.scores[CPU] > 60 and "gameWon" or "gameLost")
      if askEndEarly() == "end" then break end
    end
    -- draw
    local draws = g:drawPhase()
    for _, d in ipairs(draws) do
      drawFromDeck(d.p, d.c)
      wait(0.22)
    end
    if #draws > 0 then
      if #g.deck == 0 then
        toast("The deck is empty — last three cards!", 640, 400, UI.CREAM)
      end
      wait(0.3)
    end
  end

  -- game over
  wait(0.6)
  local r = g:result()
  local outcome = r == HUMAN and "w" or (r == CPU and "l" or "d")
  if not AUTOPLAY then Stats.record(S.level, outcome) end
  SwitchScene("result", g, S.level, S.opp)
end

---------------------------------------------------------------- scene API
function Play.enter(level)
  Music.setPlaying(true)
  S = {
    level = level or "medium",
    sprites = {},
    zc = 0,
    toasts = {},
    status = "",
    awaiting = false,
    shownScores = { 0, 0 },
    paused = false,
    hoverIndex = nil,
  }
  S.opp = Portrait.new(S.level)
  S.oppName = S.opp:name()
  S.game = Game.new(os.time() + love.math.random(1, 1e6), nextDealer)
  nextDealer = 3 - nextDealer
  S.flow = coroutine.create(flow)
  local cx = 640
  S.pauseButtons = {
    UI.button("Resume", cx - 130, 360, 260, 60, function() S.paused = false end),
    UI.button("Main menu", cx - 130, 440, 260, 60, function() SwitchScene("menu") end),
  }
  S.menuButton = UI.button("Menu", 18, 744, 100, 40, function() S.paused = true end, { size = 18 })
  S.promptButtons = {
    UI.button("End now", cx - 250, 440, 230, 60, function() S.promptChoice = "end" end,
      { size = 24, color = { 0.45, 0.07, 0.10 } }),
    UI.button("Play it out", cx + 20, 440, 230, 60, function() S.promptChoice = "continue" end,
      { size = 24, color = { 0.16, 0.38, 0.20 } }),
  }
end

local function drawPrompt()
  local p = S.prompt
  local a = math.min(1, p.t * 4)
  lg.setColor(0, 0, 0, 0.55 * a)
  lg.rectangle("fill", 0, 0, UI.VW, UI.VH)
  UI.panel(640 - 320, 250, 640, 280, 0.94)
  local title, color
  if p.winner == HUMAN then
    title, color = "You've reached 61 — the game is yours!", { 0.65, 1, 0.6, 1 }
  else
    title, color = S.oppName .. " has reached 61 and wins", { 1, 0.65, 0.55, 1 }
  end
  UI.ctext(title, 640, 272, 28, color, true)
  UI.ctext(string.format("You  %d   —   %d  %s", S.game.scores[HUMAN], S.game.scores[CPU], S.oppName), 640, 324, 24, UI.CREAM)
  UI.ctext("End the game now, or play out the remaining cards for the final score?", 640, 376, 17, UI.DIM)
  for _, b in ipairs(S.promptButtons) do b:draw() end
  UI.ctext("Enter: end now   ·   P: play it out", 640, 506, 13, { 1, 1, 1, 0.45 })
end

local function hoveredHandIndex()
  if not S.awaiting or S.paused then return nil end
  local mx, my = UI.mouse()
  local hand = S.game.hands[HUMAN]
  -- test from rightmost (drawn on top) to leftmost
  for i = #hand, 1, -1 do
    local sp = S.sprites[hand[i]]
    if sp and math.abs(mx - sp.x) <= CW / 2 and my >= sp.y - CH / 2 - 30 and my <= sp.y + CH / 2 then
      return i
    end
  end
  return nil
end

function Play.update(dt)
  if S.paused then
    for _, b in ipairs(S.pauseButtons) do b:update(dt) end
    return
  end
  S.opp:update(dt)
  S.menuButton:update(dt)
  if S.prompt then
    S.prompt.t = S.prompt.t + dt
    for _, b in ipairs(S.promptButtons) do b:update(dt) end
  end
  local speed = love.keyboard.isDown("space") and 4 or 1
  if AUTOPLAY then speed = AUTOPLAY end
  local sdt = dt * speed
  Tween.update(sdt)

  S.hoverIndex = hoveredHandIndex()
  for i, c in ipairs(S.game.hands[HUMAN]) do
    local sp = S.sprites[c]
    if sp then
      local target = (S.hoverIndex == i) and 1 or 0
      sp.lift = sp.lift + (target - sp.lift) * math.min(1, dt * 14)
    end
  end

  for i = #S.toasts, 1, -1 do
    local t = S.toasts[i]
    t.t = t.t + sdt
    if t.t > 1.8 then table.remove(S.toasts, i) end
  end

  if S.flow and coroutine.status(S.flow) ~= "dead" then
    local ok, err = coroutine.resume(S.flow, sdt)
    if not ok then error(err) end
  end
end

---------------------------------------------------------------- drawing
local function drawSprite(sp)
  local f = sp.flip
  local squash = math.abs(2 * f - 1)
  local faceUp = f >= 0.5
  local lift = sp.lift * 26
  local opts = { squash = math.max(squash, 0.02), lift = lift }
  if S.highlight == sp.c then opts.glow = { 1, 0.85, 0.3, 0.95 } end
  local hand = S.game.hands[HUMAN]
  if S.awaiting and not S.paused then
    for _, c in ipairs(hand) do
      if c == sp.c and sp.lift > 0.5 then opts.glow = { 1, 0.95, 0.6, 0.8 * sp.lift } end
    end
  end
  Art.drawCard(sp.c, sp.x, sp.y - lift, CW, sp.r, faceUp, opts)
end

local function drawDeck()
  local g = S.game
  -- trump card sits under the pile (drawn via its sprite, low z)
  local n = #g.deck
  if S.trumpShown then n = n - 1 end -- the trump is shown separately
  if n < 0 then n = 0 end
  local layers = math.ceil(n / 3)
  for i = 0, layers - 1 do
    Art.drawCard(nil, DECK_X - i * 0.6, DECK_Y - i * 1.2, CW, 0, false, { shadow = i == 0 })
  end
  local remain = #g.deck
  if remain > 0 then
    UI.ctext(remain .. (remain == 1 and " card" or " cards"), DECK_X + 20, DECK_Y + CH / 2 + 30, 18, UI.CREAM, true)
  end
end

local LEGEND = {
  { "Asso (1)", "11" },
  { "Tre (3)", "10" },
  { "Re (10)", "4" },
  { "Cavallo (9)", "3" },
  { "Fante (8)", "2" },
  { "7  6  5  4  2", "0" },
}

local function drawLegend()
  local x, y, w = 18, 556, 230
  local rowH = 19
  local h = 30 + #LEGEND * rowH + 26
  UI.panel(x, y, w, h, 0.7)
  UI.text("CARD POINTS", x + 12, y + 8, 15, UI.GOLD)
  UI.text("strongest first", x, y + 10, 12, UI.DIM, "right", w - 12)
  for i, row in ipairs(LEGEND) do
    local ry = y + 30 + (i - 1) * rowH
    if i % 2 == 1 then
      lg.setColor(1, 1, 1, 0.05)
      lg.rectangle("fill", x + 6, ry - 1, w - 12, rowH)
    end
    UI.text(row[1], x + 14, ry, 16, UI.CREAM)
    UI.text(row[2], x, ry, 16, row[2] == "0" and UI.DIM or UI.GOLD, "right", w - 14)
  end
  UI.text("120 in total  ·  61 to win", x, y + h - 22, 13, UI.DIM, "center", w)
end

local function drawHud()
  local g = S.game
  drawLegend()
  -- trump indicator
  UI.panel(18, 18, 230, 92)
  UI.text("BRISCOLA", 30, 26, 15, UI.GOLD)
  Art.symbol(g.trumpSuit, 52, 72, 0.6)
  UI.text(C.SUITS[g.trumpSuit], 84, 48, 26, UI.CREAM, nil, nil, true)
  UI.text(C.SUIT_EN[g.trumpSuit], 86, 80, 15, UI.DIM)

  -- opponent portrait and name plaque
  S.opp:draw(PORTRAIT_X, PORTRAIT_Y, PORTRAIT_W)
  S.opp:drawPlaque(PORTRAIT_X, PORTRAIT_Y, PORTRAIT_W, AI.LABELS[S.level] .. " difficulty")

  -- capture piles
  for p = 1, 2 do
    local px, py = PILE[p].x, PILE[p].y
    local has = #g.captured[p] > 0
    if not has then
      lg.setColor(1, 1, 1, 0.12)
      lg.setLineWidth(2)
      lg.rectangle("line", px - CW / 2, py - CH / 2, CW, CH, 10, 10)
      lg.setLineWidth(1)
    end
    local label = p == HUMAN and "Your tricks" or (S.oppName .. "'s tricks")
    local ty = p == HUMAN and (py - CH / 2 - 52) or (py + CH / 2 + 14)
    UI.ctext(label, px, ty, 16, UI.DIM, true)
    UI.ctext(S.shownScores[p] .. " pts", px, ty + 18, 22, UI.GOLD, true)
  end
end

function Play.draw()
  -- the face-up briscola lies beneath the draw pile while the pile lasts
  local trumpSp = S.sprites[S.game.trumpCard]
  local trumpUnder = trumpSp and S.trumpShown and #S.game.deck > 0
  if trumpUnder then drawSprite(trumpSp) end
  drawDeck()
  drawHud()

  -- sprites sorted by z
  local list = {}
  for _, sp in pairs(S.sprites) do
    if not (trumpUnder and sp == trumpSp) then list[#list + 1] = sp end
  end
  table.sort(list, function(a, b) return a.z < b.z end)
  for _, sp in ipairs(list) do drawSprite(sp) end

  -- status
  if S.status ~= "" then
    local text = S.status
    if S.thinking then
      local dots = math.floor(love.timer.getTime() * 3) % 4
      text = S.oppName .. " is thinking" .. string.rep(".", dots)
    end
    local w = math.max(320, UI.textWidth(text, 20) + 40)
    UI.panel(640 - w / 2, 500, w, 38, 0.6)
    UI.ctext(text, 640, 508, 20, UI.CREAM)
  end
  if S.awaiting then
    UI.ctext("Click a card or press 1–3   ·   hold Space to speed up   ·   M " ..
      (Sfx.muted and "unmutes" or "mutes") .. " sound   ·   N music   ·   Q quips " ..
      (Portrait.quips and "off" or "on"), 640, 776, 14, { 1, 1, 1, 0.45 })
  end

  -- opponent's speech bubble, below the name plaque
  S.opp:drawBubble(PORTRAIT_X + 80, PORTRAIT_Y + PORTRAIT_W * 7 / 12 + 54,
    PORTRAIT_X, PORTRAIT_Y + PORTRAIT_W * 7 / 12 + 46, true)

  -- toasts
  for _, t in ipairs(S.toasts) do
    local a = 1
    if t.t < 0.2 then a = t.t / 0.2 elseif t.t > 1.3 then a = math.max(0, 1 - (t.t - 1.3) / 0.5) end
    local col = { t.color[1], t.color[2], t.color[3], a }
    UI.ctext(t.text, t.x, t.y - t.t * 18, 30, col, true)
  end

  S.menuButton:draw()

  if S.prompt then drawPrompt() end

  if S.paused then
    lg.setColor(0, 0, 0, 0.6)
    lg.rectangle("fill", 0, 0, UI.VW, UI.VH)
    UI.panel(640 - 180, 260, 360, 270, 0.92)
    UI.ctext("Paused", 640, 285, 40, UI.GOLD, true)
    for _, b in ipairs(S.pauseButtons) do b:draw() end
  end
end

---------------------------------------------------------------- input
function Play.mousepressed(x, y, b)
  if S.paused then
    for _, btn in ipairs(S.pauseButtons) do if btn:mousepressed(x, y, b) then return end end
    return
  end
  if S.menuButton:mousepressed(x, y, b) then return end
  if S.prompt then
    for _, btn in ipairs(S.promptButtons) do if btn:mousepressed(x, y, b) then return end end
    return
  end
  if b == 1 and S.awaiting then
    local i = hoveredHandIndex()
    if i then S.choice = i end
  end
end

function Play.keypressed(key)
  if key == "escape" then S.paused = not S.paused return end
  if S.paused then return end
  if S.prompt then
    if key == "return" or key == "kpenter" then S.promptChoice = "end"
    elseif key == "p" then S.promptChoice = "continue" end
    return
  end
  if key == "q" then
    Portrait.toggleQuips()
    if not Portrait.quips then S.opp.bubble = nil end
    return
  end
  local n = tonumber(key)
  if n and S.awaiting and n >= 1 and n <= #S.game.hands[HUMAN] then
    S.choice = n
  end
end

return Play
