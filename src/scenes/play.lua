-- The table. 1 vs 1: human (seat 1, bottom) vs computer (seat 2, top).
-- 2 vs 2: human (seat 1, bottom) and partner (seat 3, top) vs seats 2 (right) and 4 (left).
local lg = love.graphics
local C = require "src.cards"
local Game = require "src.game"
local AI = require "src.ai"
local AI4 = require "src.ai4"
local Talk = require "src.talk"
local Art = require "src.art"
local UI = require "src.ui"
local Tween = require "src.tween"
local Stats = require "src.stats"
local Sfx = require "src.sfx"
local Music = require "src.music"
local Portrait = require "src.portrait"
local Options = require "src.options"
local Tracker = require "src.tracker"
local Match = require "src.match"

local Play = {}

-- the human's seat, the hand card size and the minimum "thinking" pause per difficulty
local HUMAN = 1
local CW = 112
local CH = CW * Art.H / Art.W
local AI_MIN_THINK = { easy = 0.55, medium = 0.7, hard = 0.8, insane = 0.3 }
local teamOf = Game.teamOf
local TEAM_COL = { { 0.6, 1, 0.6, 1 }, { 1, 0.65, 0.55, 1 } }

---------------------------------------------------------------- table layouts
-- A layout (L2 or L4) gives positions for the deck, capture piles, seats, hands, the
-- cards in the current trick and speech bubbles.
local L2 = {
  n = 2,
  deck = { x = 190, y = 350 },
  piles = { { x = 1120, y = 610 }, { x = 1120, y = 190 } },
  statusY = 500, toastY = 290,
  trickW = CW,
  seats = {
    [2] = { px = 958, py = 100, pw = 114 },
  },
}
local HAND_Y2 = { 800 - CH / 2 - 26, CH / 2 + 22 }
local TRICK2 = { { x = 572, y = 405, r = -0.06 }, { x = 708, y = 395, r = 0.08 } }
function L2.handPos(p, i, n)
  local x = 640 + (i - (n + 1) / 2) * 134
  local r = (i - (n + 1) / 2) * 0.035
  if p ~= HUMAN then r = -r end
  return x, HAND_Y2[p], r, CW
end
function L2.trickPos(_, slot) local t = TRICK2[slot] return t.x, t.y, t.r end
function L2.bubble(seat, pt)
  local by = seat.py + seat.pw * 7 / 12
  pt:drawBubble(seat.px + 80, by + 54, seat.px, by + 46, true)
end

local SW = 78 -- the other players' face-down cards
local L4 = {
  n = 4,
  deck = { x = 100, y = 300 },
  piles = { { x = 1120, y = 610 }, { x = 1120, y = 190 } },
  statusY = 210, toastY = 290,
  trickW = 100,
  seats = {
    [2] = { px = 924, py = 232, pw = 96, bx = 1034, by = 542, tx = 924, ty = 528, right = true },
    [3] = { px = 790, py = 80, pw = 96, bx = 850, by = 52, tx = 836, ty = 70 },
    [4] = { px = 380, py = 232, pw = 96, bx = 270, by = 542, tx = 380, ty = 528 },
  },
  humanBubble = { bx = 842, by = 598, tx = 832, ty = 614 },
}
local TRICK4 = {
  { x = 640, y = 470, r = -0.04 }, { x = 744, y = 400, r = 0.10 },
  { x = 640, y = 330, r = 0.05 }, { x = 536, y = 400, r = -0.09 },
}
function L4.handPos(p, i, n)
  local k = i - (n + 1) / 2
  if p == HUMAN then return 640 + k * 134, 800 - CH / 2 - 26, k * 0.035, CW end
  if p == 3 then return 640 - k * 42, 84, math.pi - k * 0.06, SW end
  if p == 2 then return 924, 446 + k * 42, -math.pi / 2 + k * 0.05, SW end
  return 380, 446 - k * 42, math.pi / 2 + k * 0.05, SW
end
function L4.trickPos(p) local t = TRICK4[p] return t.x, t.y, t.r end
function L4.bubble(seat, pt)
  pt:drawBubble(seat.bx, seat.by, seat.tx, seat.ty, seat.right)
end

local nextDealer = { [2] = 2, [4] = 4 } -- the human leads the first game of each mode

local S -- per-game state

---------------------------------------------------------------- sprites
-- A sprite is the on-screen version of a card: position, rotation, width, flip
-- (0 = face down, 1 = face up), hover lift and drawing order z.

-- create (or replace) the sprite for card c
local function newSprite(c, x, y, r, faceUp, w)
  local sp = { c = c, x = x, y = y, r = r or 0, w = w or CW, flip = faceUp and 1 or 0, lift = 0, z = 0 }
  S.zc = S.zc + 1
  sp.z = S.zc
  S.sprites[c] = sp
  return sp
end

-- draw this sprite above all others
local function toTop(sp) S.zc = S.zc + 1; sp.z = S.zc end

-- tween a sprite to a new place, optionally flipping or resizing it
local function moveSprite(sp, x, y, r, dur, faceUp, easing, w)
  local props = { x = x, y = y, r = r or 0 }
  if faceUp ~= nil then props.flip = faceUp and 1 or 0 end
  if w then props.w = w end
  Tween.to(sp, dur, props, easing)
end

-- slide a player's cards into their positions; only the human's are face up
local function layoutHand(p, dur)
  local hand = S.game.hands[p]
  for i, c in ipairs(hand) do
    local sp = S.sprites[c]
    local x, y, r, w = S.L.handPos(p, i, #hand)
    moveSprite(sp, x, y, r, dur or 0.35, p == HUMAN, nil, w)
  end
end

-- display name for a seat
local function nameOf(p) return p == HUMAN and "You" or S.seats[p].name end

-- The whole game runs as one coroutine (`flow`). Play.update resumes it each frame with the
-- elapsed time, so the game can be written as straight-line code that pauses to wait.
---------------------------------------------------------------- flow helpers (run inside the flow coroutine)
-- pause the flow for t seconds of game time
local function wait(t)
  local e = 0
  while e < t do e = e + coroutine.yield() end
end

-- floating message that rises and fades
local function toast(text, x, y, color)
  S.toasts[#S.toasts + 1] = { text = text, x = x, y = y, t = 0, color = color or UI.GOLD }
end

-- animate card c moving from the deck into p's hand; the last card drawn is the
-- face-up briscola, whose sprite already exists
local function drawFromDeck(p, c)
  local isTrump = (c == S.game.trumpCard and #S.game.deck == 0)
  local sp = S.sprites[c]
  if not isTrump or not sp then
    sp = newSprite(c, S.L.deck.x, S.L.deck.y, 0, false)
  end
  toTop(sp)
  Sfx.play("deal")
  layoutHand(p, 0.45)
end

-- Run the AI in its own coroutine, one slice per frame, so the screen stays animated while
-- it thinks. Waits at least AI_MIN_THINK so moves don't appear instantly.
local function aiChoose(p)
  local level = S.level
  local n = S.n
  local g = S.game:clone(true) -- include the public play history and table talk
  local co = coroutine.create(function()
    if n == 4 then return AI4.choose(g, p, level, coroutine.yield) end
    return AI.choose(g, p, level, coroutine.yield)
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

-- table talk: record it and show the speech bubble
local function speak(p, kind)
  S.game:say(p, kind)
  local text = Talk.SAY[kind]
  if p == HUMAN then
    S.humanTalk.bubble = { text = text, t = 0, dur = 3.4, talk = true }
  else
    S.seats[p].portrait:talk(text, 3.4)
  end
end

-- wait until the player picks a card; returns its hand index
local function humanChoose()
  if AUTOPLAY then -- dev mode: the medium AI plays (and talks) for the human
    wait(0.3)
    if S.n == 4 then
      local i = AI4.medium(S.game, HUMAN)
      local kind = AI4.speak(S.game, HUMAN, i, "medium")
      if kind then speak(HUMAN, kind); wait(0.8) end
      return i
    end
    return AI.medium(S.game, HUMAN)
  end
  if SHOWCASE4 then
    -- dev (--shot4): the medium AI plays the human seat at normal speed; screenshot the
    -- first turn with cards on the table and a computer player's table talk on show
    S.awaiting = true
    wait(0.5)
    local talking = false
    for p = 2, S.n do
      local b = S.seats[p].portrait.bubble
      if b and b.talk and b.t < b.dur - 1 then talking = true end
    end
    if (#S.game.table >= 2 and talking) or S.game.trickNo >= 9 then
      lg.captureScreenshot("gameplay4.png")
      wait(0.3)
      love.event.quit()
      wait(10)
    end
    S.awaiting = false
    return AI4.medium(S.game, HUMAN)
  end
  S.awaiting = true
  S.choice = nil
  while not S.choice do coroutine.yield() end
  S.awaiting = false
  S.talkOpen = false
  local i = S.choice
  S.choice = nil
  return i
end

-- A team has passed 60: ask whether to stop now or play out the remaining cards.
local function askEndEarly()
  S.prompt = { winner = S.game.scores[1] > 60 and 1 or 2, t = 0 }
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

-- play hand card i for seat p and animate it to the middle of the table
local function playCard(p, i)
  local g = S.game
  local slot = #g.table + 1
  local c = g:play(p, i)
  local sp = S.sprites[c]
  sp.lift = 0
  toTop(sp)
  local x, y, r = S.L.trickPos(p, slot)
  moveSprite(sp, x, y, r, 0.38, true, nil, S.L.trickW)
  layoutHand(p, 0.35)
  wait(0.26) -- snap as the card lands on the felt
  Sfx.play("play")
  wait(0.14)
end

-- faces react to a finished trick; at most one of them says something
local function reactToTrick(w, pts, played)
  local g = S.game
  local wt = teamOf(w)
  local speaker
  if w ~= HUMAN then
    speaker = w
  else
    local losers = {}
    for p = 2, S.n do if teamOf(p) ~= wt then losers[#losers + 1] = p end end
    speaker = losers[love.math.random(#losers)]
  end
  for p = 2, S.n do
    local seat = S.seats[p]
    local mine = teamOf(p)
    -- the running mood follows the score and recent momentum (public info only)
    seat.portrait:trick(wt == mine and pts or -pts, g.scores[mine] - g.scores[3 - mine])
    local quiet = p ~= speaker
    if wt == mine then
      -- gloat when trumping one of the other side's 10s or 11s
      local wc = played[w]
      local trumpedLoad = false
      if C.suit(wc) == g.trumpSuit then
        for q, c in pairs(played) do
          if teamOf(q) ~= mine and C.suit(c) ~= g.trumpSuit and C.points(c) >= 10 then trumpedLoad = true end
        end
      end
      if trumpedLoad and (p == w or S.n == 2) then
        seat.portrait:event("briscola", quiet)
      elseif pts >= 10 then
        seat.portrait:event("bigWin", quiet)
      end
    elseif pts >= 10 then
      seat.portrait:event("bigLoss", quiet)
    end
  end
end

-- The script of one game: deal, reveal the briscola, play tricks until the end, then
-- record the result and switch to the result screen.
local function flow()
  local g = S.game
  local n = S.n
  local first = g.dealer % n + 1
  S.status = "Shuffling..."
  Sfx.play("shuffle")
  wait(1.3)
  S.status = "Dealing..."
  -- deal 3 each, one at a time from the player after the dealer
  for k = 1, 3 do
    for j = 0, n - 1 do
      local p = (first - 1 + j) % n + 1
      local c = g.hands[p][k]
      local sp = newSprite(c, S.L.deck.x, S.L.deck.y, 0, false)
      local x, y, r, w = S.L.handPos(p, k, 3)
      moveSprite(sp, x, y, r, 0.4, p == HUMAN, nil, w)
      Sfx.play("deal")
      wait(n == 4 and 0.1 or 0.14)
    end
  end
  -- reveal briscola
  local tsp = newSprite(g.trumpCard, S.L.deck.x, S.L.deck.y, 0, false)
  tsp.z = -1
  moveSprite(tsp, S.L.deck.x + 62, S.L.deck.y, math.pi / 2, 0.5, true)
  wait(0.3)
  Sfx.play("play", 0.6)
  wait(0.55)
  S.trumpShown = true
  toast("Briscola: " .. C.SUITS[g.trumpSuit], 640, 400, UI.GOLD)
  local greeter = love.math.random(2, n)
  for p = 2, n do S.seats[p].portrait:event("start", p ~= greeter) end
  wait(0.6)

  while not g:isOver() do
    -- everyone plays one card
    while #g.table < n do
      local p = g.turn
      local leading = #g.table == 0
      if p == HUMAN then
        if leading then S.status = "Your lead — choose a card"
        elseif n == 2 then S.status = "Your turn — answer " .. nameOf(2) .. "'s card"
        else S.status = "Your turn — choose a card" end
        playCard(p, humanChoose())
      else
        local seat = S.seats[p]
        S.status = seat.name .. " is thinking..."
        S.thinking = p
        seat.portrait:setBase("thinking")
        local i = aiChoose(p)
        S.thinking = nil
        seat.portrait:setBase("neutral")
        if n == 4 then
          local kind = AI4.speak(g, p, i, S.level)
          if kind then speak(p, kind); wait(1.0) end
        end
        playCard(p, i)
      end
    end
    -- resolve trick
    S.status = ""
    wait(0.45)
    local trickCards = {}
    local played = {}
    for k, e in ipairs(g.table) do trickCards[k] = e.c; played[e.p] = e.c end
    local _, winnerCard = g:trickWinner()
    local w, pts = g:resolve()
    local wt = teamOf(w)
    S.highlight = winnerCard
    reactToTrick(w, pts, played)
    local who = (w == HUMAN) and "You take" or (nameOf(w) .. " takes")
    local msg = pts > 0 and (who .. " the trick  +" .. pts) or (who .. " the trick")
    toast(msg, 640, S.L.toastY, TEAM_COL[wt])
    wait(0.9)
    S.highlight = nil
    -- sweep the trick into the winning side's pile, slightly untidily
    local pile = S.L.piles[wt]
    for _, c in ipairs(trickCards) do
      local sp = S.sprites[c]
      toTop(sp)
      local jx, jy = love.math.random(-6, 6), love.math.random(-6, 6)
      moveSprite(sp, pile.x + jx, pile.y + jy, love.math.random() * 0.3 - 0.15, 0.45, false, "inOutCubic", CW)
      sp.pile = wt
    end
    Sfx.play("deal", 0.7) -- trick swept into the winner's pile
    wait(0.5)
    S.shownScores[wt] = g.scores[wt]
    -- winner decided before the last trick: offer to end early (asked once per game)
    if not S.decided and (g.scores[1] > 60 or g.scores[2] > 60) and not g:isOver() then
      S.decided = true
      S.status = ""
      local winTeam = g.scores[1] > 60 and 1 or 2
      local speaker = love.math.random(2, n)
      for p = 2, n do
        S.seats[p].portrait:event(teamOf(p) == winTeam and "gameWon" or "gameLost", p ~= speaker)
      end
      if askEndEarly() == "end" then break end
    end
    -- draw
    local draws = g:drawPhase()
    for _, d in ipairs(draws) do
      drawFromDeck(d.p, d.c)
      wait(n == 4 and 0.16 or 0.22)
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
  local outcome = r == 1 and "w" or (r == 2 and "l" or "d")
  if not AUTOPLAY then Stats.record(Stats.key(S.level, n), outcome) end
  if S.match then Match.record(S.match, r) end
  SwitchScene("result", g, S.level, { n = n, seats = S.seats, match = S.match })
end

---------------------------------------------------------------- scene API
-- table talk: 2 vs 2 only, on the human's turn, once per trick
local function canTalk()
  return S.n == 4 and S.awaiting and not S.paused and not S.prompt and not S.game:spokeThisTrick(HUMAN)
end

-- talk menu geometry
local TALK_X, TALK_W, TALK_ROW = 850, 410, 42
-- top edge and height of the talk menu
local function talkRows()
  local n = #Talk.KINDS
  local h = 44 + n * TALK_ROW + 8
  local y0 = 690 - h
  return y0, h
end

-- say talk menu entry k, if allowed
local function chooseTalk(k)
  local kind = Talk.KINDS[k]
  if kind and canTalk() and Talk.allowed(S.game, HUMAN, kind) then
    speak(HUMAN, kind)
    S.talkOpen = false
    return true
  end
  return false
end

-- match: a Match table to continue (see src/match.lua), or nil for a single game
function Play.enter(level, n, match)
  Music.newSong() -- a different tune for every match
  Music.setPlaying(true)
  n = (n == 4) and 4 or 2
  -- everything about the current game lives in S, replaced for each new game
  S = {
    level = level or "medium",
    n = n,
    L = n == 4 and L4 or L2,
    sprites = {},
    zc = 0,
    toasts = {},
    status = "",
    awaiting = false,
    shownScores = { 0, 0 },
    paused = false,
    hoverIndex = nil,
    humanTalk = {},
    talkOpen = false,
    match = match,
  }
  S.seats = {}
  for p = 2, n do
    local who = (n == 4) and Portrait.CAST4[S.level][p] or S.level
    local pt = Portrait.new(who)
    S.seats[p] = { portrait = pt, name = pt:name(), partner = (n == 4 and p == 3) }
  end
  -- the lead rotates to the next seat from game to game
  S.game = Game.new(os.time() + love.math.random(1, 1e6), nextDealer[n], n)
  nextDealer[n] = nextDealer[n] % n + 1
  S.flow = coroutine.create(flow)
  local cx = 640
  S.pauseButtons = {
    UI.button("Resume", cx - 130, 360, 260, 60, function() S.paused = false end),
    UI.button("Options", cx - 130, 440, 260, 60, function() Options.show() end, { color = { 0.12, 0.22, 0.30 } }),
    UI.button("Main menu", cx - 130, 520, 260, 60, function() SwitchScene("menu") end),
  }
  S.menuButton = UI.button("Menu", 18, 744, 100, 40, function() S.paused = true end, { size = 18 })
  S.promptButtons = {
    UI.button("End now", cx - 250, 440, 230, 60, function() S.promptChoice = "end" end,
      { size = 24, color = { 0.45, 0.07, 0.10 } }),
    UI.button("Play it out", cx + 20, 440, 230, 60, function() S.promptChoice = "continue" end,
      { size = 24, color = { 0.16, 0.38, 0.20 } }),
  }
  S.talkButton = UI.button("Talk to partner", 862, 704, 186, 44, function() S.talkOpen = not S.talkOpen end,
    { size = 19, color = { 0.12, 0.22, 0.30 } })
end

-- overlay offering to end a decided game early
local function drawPrompt()
  local p = S.prompt
  local a = math.min(1, p.t * 4)
  lg.setColor(0, 0, 0, 0.55 * a)
  lg.rectangle("fill", 0, 0, UI.VW, UI.VH)
  UI.panel(640 - 320, 250, 640, 280, 0.94)
  local title, score
  if S.n == 2 then
    if p.winner == 1 then title = "You've reached 61 — the game is yours!"
    else title = nameOf(2) .. " has reached 61 and wins" end
    score = string.format("You  %d   —   %d  %s", S.game.scores[1], S.game.scores[2], nameOf(2))
  else
    if p.winner == 1 then title = "Your team has reached 61 — the game is yours!"
    else title = Portrait.SHORT[S.seats[2].portrait.level] .. " & " .. Portrait.SHORT[S.seats[4].portrait.level] .. " reach 61 and win" end
    score = string.format("Your team  %d   —   %d  Opponents", S.game.scores[1], S.game.scores[2])
  end
  UI.ctext(title, 640, 272, 28, TEAM_COL[p.winner], true)
  UI.ctext(score, 640, 324, 24, UI.CREAM)
  UI.ctext("End the game now, or play out the remaining cards for the final score?", 640, 376, 17, UI.DIM)
  for _, b in ipairs(S.promptButtons) do b:draw() end
  UI.ctext("Enter: end now   ·   P: play it out", 640, 506, 13, { 1, 1, 1, 0.45 })
end

-- which of the human's cards is under the mouse, if they may play now
local function hoveredHandIndex()
  if not S.awaiting or S.paused or S.talkOpen then return nil end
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

-- which talk menu row is under the mouse
local function hoveredTalkRow()
  if not S.talkOpen then return nil end
  local mx, my = UI.mouse()
  local y0 = talkRows()
  if mx < TALK_X or mx > TALK_X + TALK_W then return nil end
  local k = math.floor((my - (y0 + 44)) / TALK_ROW) + 1
  if k >= 1 and k <= #Talk.KINDS then return k end
  return nil
end

-- per frame: portraits, buttons, animations, card hover and the game flow
function Play.update(dt)
  if S.paused then
    for _, b in ipairs(S.pauseButtons) do b:update(dt) end
    return
  end
  for p = 2, S.n do S.seats[p].portrait:update(dt) end
  local hb = S.humanTalk.bubble
  if hb then
    hb.t = hb.t + dt
    if hb.t > hb.dur then S.humanTalk.bubble = nil end
  end
  S.menuButton:update(dt)
  if not canTalk() then S.talkOpen = false end
  if canTalk() then S.talkButton:update(dt) end
  if S.prompt then
    S.prompt.t = S.prompt.t + dt
    for _, b in ipairs(S.promptButtons) do b:update(dt) end
  end
  -- holding Space fast-forwards animations and waits
  local speed = (love.keyboard.isDown("space") and not S.talkOpen) and 4 or 1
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
-- draw one card sprite; the flip value is shown by squashing it horizontally and
-- swapping face for back halfway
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
  Art.drawCard(sp.c, sp.x, sp.y - lift, sp.w, sp.r, faceUp, opts)
end

-- the face-down pile and the count of remaining cards
local function drawDeck()
  local g = S.game
  local dx, dy = S.L.deck.x, S.L.deck.y
  -- trump card sits under the pile (drawn via its sprite, low z)
  local n = #g.deck
  if S.trumpShown then n = n - 1 end -- the trump is shown separately
  if n < 0 then n = 0 end
  local layers = math.ceil(n / 3)
  for i = 0, layers - 1 do
    Art.drawCard(nil, dx - i * 0.6, dy - i * 1.2, CW, 0, false, { shadow = i == 0 })
  end
  local remain = #g.deck
  if remain > 0 then
    UI.ctext(remain .. (remain == 1 and " card" or " cards"), dx + 20, dy + CH / 2 + 30, 18, UI.CREAM, true)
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

-- panel listing card points, strongest first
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

-- the card tracker (Options / C): the legend, with each counting card marked by suit
local TRACK_ROWS = { { 1, "Asso (1)", "11" }, { 3, "Tre (3)", "10" }, { 10, "Re (10)", "4" }, { 9, "Cavallo (9)", "3" }, { 8, "Fante (8)", "2" } }

-- tracker symbol: "out" = gold dot, "hand" = ring, anything else (played) = faint dot
local function marker(kind, cx, cy)
  if kind == "out" then
    lg.setColor(0.95, 0.76, 0.32, 1)
    lg.circle("fill", cx, cy, 6)
  elseif kind == "hand" then
    lg.setColor(0.98, 0.94, 0.84, 1)
    lg.setLineWidth(2)
    lg.circle("line", cx, cy, 5.5)
    lg.setLineWidth(1)
  else
    lg.setColor(1, 1, 1, 0.22)
    lg.circle("fill", cx, cy, 2)
  end
end

-- grid of counting cards by suit, plus the totals still out
local function drawTracker()
  local g = S.game
  local info = Tracker.summary(g, HUMAN)
  local x, w, rowH = 18, 320, 19
  local h = 30 + 24 + 6 * rowH + 50
  local y = 736 - h
  UI.panel(x, y, w, h, 0.75)
  UI.text("CARD TRACKER", x + 12, y + 8, 15, UI.GOLD)
  UI.text("C hides", x, y + 10, 12, UI.DIM, "right", w - 12)
  local function colX(s) return x + 172 + (s - 1) * 38 end
  local hy = y + 30
  -- the briscola column is shaded
  lg.setColor(0.86, 0.68, 0.28, 0.16)
  lg.rectangle("fill", colX(g.trumpSuit) - 17, hy - 2, 34, 24 + 6 * rowH + 4, 6, 6)
  for s = 1, 4 do Art.symbol(s, colX(s), hy + 10, 0.32) end
  for i = 1, 6 do
    local ry = hy + 24 + (i - 1) * rowH
    if i % 2 == 1 then
      lg.setColor(1, 1, 1, 0.05)
      lg.rectangle("fill", x + 6, ry - 1, w - 12, rowH)
    end
    local row = TRACK_ROWS[i]
    if row then
      UI.text(row[2], x + 14, ry, 16, UI.CREAM)
      UI.text(row[3], x, ry, 16, UI.GOLD, "right", 140)
      for s = 1, 4 do marker(info.status[C.id(s, row[1])], colX(s), ry + rowH / 2) end
    else
      -- the 0-point cards: how many of each suit are still out (of 5)
      UI.text("7 6 5 4 2", x + 14, ry, 16, UI.DIM)
      UI.text("0", x, ry, 16, UI.DIM, "right", 140)
      for s = 1, 4 do
        local k = info.low[s]
        UI.text(tostring(k), colX(s) - 15, ry, 16, k > 0 and UI.CREAM or UI.DIM, "center", 30)
      end
    end
  end
  local fy = hy + 24 + 6 * rowH + 4
  UI.text(string.format("%d pts  ·  %d briscol%s still out", info.points, info.trumps,
    info.trumps == 1 and "a" or "e"), x, fy, 14, UI.CREAM, "center", w)
  -- key
  local ky = fy + 22
  marker("out", x + 44, ky + 7); UI.text("still out", x + 54, ky, 13, UI.DIM)
  marker("hand", x + 138, ky + 7); UI.text("in your hand", x + 148, ky, 13, UI.DIM)
  marker("played", x + 248, ky + 7); UI.text("played", x + 256, ky, 13, UI.DIM)
end

-- running match score, under the briscola panel
local function drawMatch()
  local m = S.match
  if not m then return end
  UI.panel(18, 118, 230, 74, 0.7)
  UI.text("MATCH", 30, 126, 15, UI.GOLD)
  UI.text(Match.label(m.bestOf) .. "  ·  game " .. Match.gameNo(m), 30, 128, 12, UI.DIM, "right", 206)
  local us = S.n == 4 and "Us" or "You"
  local them = S.n == 4 and "Them" or (Portrait.SHORT[S.seats[2].portrait.level] or nameOf(2))
  UI.text(us, 30, 154, 18, UI.CREAM, "left", 90)
  UI.text(m.wins[1] .. " – " .. m.wins[2], 30 + UI.textWidth(us, 18) + 14, 150, 22, UI.GOLD, "left", 90, true)
  UI.text(them, 30, 154, 18, UI.CREAM, "right", 206)
end

-- opponents' portraits and name plaques (and the partner's in 2 vs 2)
local function drawSeats()
  for p = 2, S.n do
    local seat, pos = S.seats[p], S.L.seats[p]
    local pt = seat.portrait
    pt:draw(pos.px, pos.py, pos.pw)
    local sub
    if S.n == 2 then
      sub = AI.LABELS[S.level] .. " difficulty"
    else
      sub = (seat.partner and "Your partner" or "Opponent") .. "  ·  " .. AI.LABELS[S.level]
    end
    pt:drawPlaque(pos.px, pos.py, pos.pw, sub)
    -- standing announcements ("I have the Asso di briscola") stay on show until played
    if S.n == 4 then
      local live = Talk.liveClaims(S.game, p)
      if #live > 0 then
        local text = "holds " .. table.concat(live, " & ") .. " di briscola"
        UI.text(text, pos.px - 110, pos.py + pos.pw * 7 / 12 + 48, 13, UI.GOLD, "center", 220)
      end
    end
  end
end

-- the fixed table furniture: legend or tracker, match score, briscola, seats and piles
local function drawHud()
  local g = S.game
  if Options.tracker then drawTracker() else drawLegend() end
  drawMatch()
  -- trump indicator
  UI.panel(18, 18, 230, 92)
  UI.text("BRISCOLA", 30, 26, 15, UI.GOLD)
  Art.symbol(g.trumpSuit, 52, 72, 0.6)
  UI.text(C.SUITS[g.trumpSuit], 84, 48, 26, UI.CREAM, nil, nil, true)
  UI.text(C.SUIT_EN[g.trumpSuit], 86, 80, 15, UI.DIM)

  drawSeats()

  -- capture piles, one per side
  for t = 1, 2 do
    local px, py = S.L.piles[t].x, S.L.piles[t].y
    local has = #g.captured[t] > 0
    if not has then
      lg.setColor(1, 1, 1, 0.12)
      lg.setLineWidth(2)
      lg.rectangle("line", px - CW / 2, py - CH / 2, CW, CH, 10, 10)
      lg.setLineWidth(1)
    end
    local label
    if S.n == 2 then label = t == 1 and "Your tricks" or (nameOf(2) .. "'s tricks")
    else label = t == 1 and "Your team" or "Opponents" end
    local ty = t == 1 and (py - CH / 2 - 52) or (py + CH / 2 + 14)
    UI.ctext(label, px, ty, 16, UI.DIM, true)
    UI.ctext(S.shownScores[t] .. " pts", px, ty + 18, 22, UI.GOLD, true)
  end
end

-- list of things to say; ones not currently allowed are dimmed
local function drawTalkMenu()
  local y0, h = talkRows()
  UI.panel(TALK_X, y0, TALK_W, h, 0.95)
  UI.text("TABLE TALK", TALK_X + 16, y0 + 10, 16, UI.GOLD)
  UI.text("everyone hears it", TALK_X, y0 + 12, 13, UI.DIM, "right", TALK_W - 16)
  local hover = hoveredTalkRow()
  for k, kind in ipairs(Talk.KINDS) do
    local ry = y0 + 44 + (k - 1) * TALK_ROW
    local ok = Talk.allowed(S.game, HUMAN, kind)
    if ok and hover == k then
      lg.setColor(1, 0.85, 0.4, 0.16)
      lg.rectangle("fill", TALK_X + 6, ry, TALK_W - 12, TALK_ROW - 2, 6, 6)
    end
    local a = ok and 1 or 0.32
    UI.text(tostring(k), TALK_X + 14, ry + 9, 17, { UI.GOLD[1], UI.GOLD[2], UI.GOLD[3], a })
    local m = Talk.MENU[kind]
    UI.text(m[1], TALK_X + 40, ry + 2, 17, { UI.CREAM[1], UI.CREAM[2], UI.CREAM[3], a })
    UI.text(m[2], TALK_X + 40, ry + 22, 13, { UI.DIM[1], UI.DIM[2], UI.DIM[3], a * 0.9 })
  end
end

-- draw the table back to front: cards, status, bubbles, messages, then overlays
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
      text = nameOf(S.thinking) .. " is thinking" .. string.rep(".", dots)
    end
    local w = math.max(320, UI.textWidth(text, 20) + 40)
    UI.panel(640 - w / 2, S.L.statusY, w, 38, 0.6)
    UI.ctext(text, 640, S.L.statusY + 8, 20, UI.CREAM)
  end
  if S.awaiting then
    local talk = S.n == 4 and "   ·   T talks" or ""
    UI.ctext("Click a card or press 1–3" .. talk .. "   ·   hold Space to speed up   ·   M " ..
      (Sfx.muted and "unmutes" or "mutes") .. " sound   ·   N music   ·   Q quips " ..
      (Portrait.quips and "off" or "on") .. "   ·   C tracker", 640, 776, 14, { 1, 1, 1, 0.45 })
  end

  -- speech bubbles
  for p = 2, S.n do S.L.bubble(S.L.seats[p], S.seats[p].portrait) end
  if S.n == 4 and S.humanTalk.bubble then
    local hb = S.L.humanBubble
    Portrait.drawBubble(S.humanTalk, hb.bx, hb.by, hb.tx, hb.ty)
  end

  -- toasts
  for _, t in ipairs(S.toasts) do
    local a = 1
    if t.t < 0.2 then a = t.t / 0.2 elseif t.t > 1.3 then a = math.max(0, 1 - (t.t - 1.3) / 0.5) end
    local col = { t.color[1], t.color[2], t.color[3], a }
    UI.ctext(t.text, t.x, t.y - t.t * 18, 30, col, true)
  end

  S.menuButton:draw()
  if canTalk() then
    S.talkButton:draw()
    if S.talkOpen then drawTalkMenu() end
  end

  if S.prompt then drawPrompt() end

  if S.paused then
    lg.setColor(0, 0, 0, 0.6)
    lg.rectangle("fill", 0, 0, UI.VW, UI.VH)
    UI.panel(640 - 180, 260, 360, 350, 0.92)
    UI.ctext("Paused", 640, 285, 40, UI.GOLD, true)
    for _, b in ipairs(S.pauseButtons) do b:draw() end
  end
end

-- dev (--shots4): open the talk menu for a screenshot
function Play.devOpenTalk() if canTalk() then S.talkOpen = true end end

---------------------------------------------------------------- input
-- clicks are offered in priority order: pause menu, Menu button, prompt, talk, cards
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
  if canTalk() then
    if S.talkButton:mousepressed(x, y, b) then return end
    if S.talkOpen then
      local k = hoveredTalkRow()
      if k then chooseTalk(k) else S.talkOpen = false end
      return
    end
  end
  if b == 1 and S.awaiting then
    local i = hoveredHandIndex()
    if i then S.choice = i end
  end
end

-- keys follow the same priority: talk menu, pause, end-early prompt, then normal play
function Play.keypressed(key)
  if S.talkOpen then
    if key == "escape" or key == "t" then S.talkOpen = false return end
    local k = tonumber(key)
    if k then chooseTalk(k) end
    return
  end
  if key == "escape" then S.paused = not S.paused return end
  if S.paused then return end
  if S.prompt then
    if key == "return" or key == "kpenter" then S.promptChoice = "end"
    elseif key == "p" then S.promptChoice = "continue" end
    return
  end
  if key == "q" then
    Portrait.toggleQuips()
    if not Portrait.quips then
      for p = 2, S.n do
        local pt = S.seats[p].portrait
        if pt.bubble and not pt.bubble.talk then pt.bubble = nil end
      end
    end
    return
  end
  if key == "t" and canTalk() then S.talkOpen = true return end
  if key == "c" then Options.toggleTracker() return end
  local n = tonumber(key)
  if n and S.awaiting and n >= 1 and n <= #S.game.hands[HUMAN] then
    S.choice = n
  end
end

return Play
