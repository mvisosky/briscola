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

-- the human's seat, card aspect ratio and the minimum "thinking" pause per difficulty
local HUMAN = 1
local RATIO = Art.H / Art.W
local CW = 112
local CH = CW * RATIO
local AI_MIN_THINK = { easy = 0.55, medium = 0.7, hard = 0.8, insane = 0.3 }
local teamOf = Game.teamOf
local TEAM_COL = { { 0.6, 1, 0.6, 1 }, { 1, 0.65, 0.55, 1 } }

---------------------------------------------------------------- table layouts
-- Build a layout for 2 or 4 players. Desktop keeps the exact original 1280x800 geometry;
-- mobile scales cards smoothly between phones (UI.phoneFactor = 1) and tablets (= 0)
-- and expands side HUD panels into extra safe-area width (UI.extraX) on widescreen displays.
local function makeLayout(n, hasMatch)
  if UI.portrait then
    local ey = UI.extraY
    local topY = -ey
    local botY = 1280 + ey
    local handW = 216
    local handH = handW * RATIO
    local handStep = 230
    local handY = botY - 18 - handH / 2
    local barY = math.floor(handY - handH / 2 - 88)

    if n == 2 then
      local deckW = 100
      local deckH = deckW * RATIO
      local oppW = 64
      local oppH = oppW * RATIO
      local oppY = topY + 94 + oppH / 2
      local deckY = topY + 278 + math.floor(ey * 0.12)
      local deckBottom = deckY + deckH / 2 + 26
      local trickW = math.min(266, math.floor(236 + ey * 0.18))
      local trickY = math.floor((deckBottom + barY) / 2)
      local trickDX = math.floor(trickW * 0.56 + 0.5)
      local trick2 = {
        { x = 360 - trickDX, y = trickY + 8, r = -0.05 },
        { x = 360 + trickDX, y = trickY - 8, r = 0.06 },
      }
      return {
        n = 2, portrait = true, cx = 360, topY = topY, botY = botY, barY = barY,
        handW = handW, handH = handH, deckW = deckW, deckH = deckH, pileW = 44, pileH = 44 * RATIO,
        hudL = 16, hudScale = 1, trumpDX = 58, talkBtnX = 474, talkMenuX = 30,
        deck = { x = 86, y = deckY },
        piles = { { x = 626, y = barY + 36 }, { x = 351, y = topY + 53 } },
        statusY = barY,
        toastY = trickY - math.floor(trickW * RATIO * 0.5) - 36,
        trickW = trickW,
        seats = { [2] = { px = 210, py = topY + 53, pw = 48 } },
        handPos = function(p, i, count)
          local k = i - (count + 1) / 2
          if p == HUMAN then return 360 + k * handStep, handY, k * 0.035, handW end
          return 360 + k * 60, oppY, -k * 0.04, oppW
        end,
        trickPos = function(_, slot) local t = trick2[slot] return t.x, t.y, t.r end,
        bubble = function(seat, pt)
          pt:drawBubble(120, topY + 104, seat.px, topY + 90)
        end,
      }
    else
      local deckW = 86
      local deckH = deckW * RATIO
      local deckY = topY + 174
      local oppPortY = topY + 340 + math.floor(ey * 0.12)
      local trickW = math.min(202, math.floor(172 + ey * 0.18))
      local trickCY = math.floor((oppPortY + 86 + barY) / 2)
      local trickDY = math.floor(trickW * 0.52 + 0.5)
      local trickDX = math.floor(trickW * 0.94 + 0.5)
      local trick4 = {
        { x = 360, y = trickCY + trickDY, r = -0.04 },
        { x = 360 + trickDX, y = trickCY, r = 0.08 },
        { x = 360, y = trickCY - trickDY, r = 0.04 },
        { x = 360 - trickDX, y = trickCY, r = -0.07 },
      }
      return {
        n = 4, portrait = true, cx = 360, topY = topY, botY = botY, barY = barY,
        handW = handW, handH = handH, deckW = deckW, deckH = deckH, pileW = 40, pileH = 40 * RATIO,
        hudL = 16, hudScale = 1, trumpDX = 50, talkBtnX = 474, talkMenuX = 30,
        deck = { x = 64, y = deckY },
        piles = { { x = 536, y = topY + 224 }, { x = 536, y = topY + 224 } },
        statusY = barY,
        toastY = trickCY - trickDY - math.floor(trickW * RATIO * 0.5) - 24,
        trickW = trickW,
        seats = {
          [2] = { px = 642, py = oppPortY, pw = 74, bx = 684, by = oppPortY + 88, tx = 642, ty = oppPortY + 74, right = true },
          [3] = { px = 210, py = topY + 53, pw = 48, bx = 120, by = topY + 104, tx = 210, ty = topY + 90 },
          [4] = { px = 78, py = oppPortY, pw = 74, bx = 36, by = oppPortY + 88, tx = 78, ty = oppPortY + 74 },
        },
        humanBubble = { bx = 468, by = barY - 62, tx = 580, ty = barY - 4 },
        handPos = function(p, i, count)
          local k = i - (count + 1) / 2
          if p == HUMAN then return 360 + k * handStep, handY, k * 0.035, handW end
          if p == 3 then return 360, topY + 53, math.pi, 40 end
          if p == 2 then return 642, oppPortY, -math.pi / 2, 40 end
          return 78, oppPortY, math.pi / 2, 40
        end,
        trickPos = function(p) local t = trick4[p] return t.x, t.y, t.r end,
        bubble = function(seat, pt) pt:drawBubble(seat.bx, seat.by, seat.tx, seat.ty, seat.right) end,
      }
    end
  end

  if not UI.mobile then
    local deckY = hasMatch and 304 or 284

  if n == 2 then
      local handY = { 800 - CH / 2 - 26, CH / 2 + 22 }
      local trick2 = { { x = 572, y = 405, r = -0.06 }, { x = 708, y = 395, r = 0.08 } }
      return {
        n = 2,
        handW = CW, handH = CH, deckW = CW, deckH = CH, pileW = CW, pileH = CH,
        hudL = 18, hudScale = 1, trumpDX = 62, talkBtnX = 862, talkMenuX = 850,
        deck = { x = 190, y = 350 },
        piles = { { x = 1120, y = 610 }, { x = 1120, y = 190 } },
        statusY = 500, toastY = 290,
        trickW = CW,
        seats = { [2] = { px = 958, py = 100, pw = 114 } },
        handPos = function(p, i, count)
          local x = 640 + (i - (count + 1) / 2) * 134
          local r = (i - (count + 1) / 2) * 0.035
          if p ~= HUMAN then r = -r end
          return x, handY[p], r, CW
        end,
        trickPos = function(_, slot) local t = trick2[slot] return t.x, t.y, t.r end,
        bubble = function(seat, pt)
          local by = seat.py + seat.pw * 7 / 12
          pt:drawBubble(seat.px + 80, by + 54, seat.px, by + 46, true)
        end,
      }
    else
      local sw = 78
      local trick4 = {
        { x = 640, y = 470, r = -0.04 }, { x = 744, y = 400, r = 0.10 },
        { x = 640, y = 330, r = 0.05 }, { x = 536, y = 400, r = -0.09 },
      }
      return {
        n = 4,
        handW = CW, handH = CH, deckW = CW, deckH = CH, pileW = CW, pileH = CH,
        hudL = 18, hudScale = 1, trumpDX = 62, talkBtnX = 862, talkMenuX = 850,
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
        handPos = function(p, i, count)
          local k = i - (count + 1) / 2
          if p == HUMAN then return 640 + k * 134, 800 - CH / 2 - 26, k * 0.035, CW end
          if p == 3 then return 640 - k * 42, 84, math.pi - k * 0.06, sw end
          if p == 2 then return 924, 446 + k * 42, -math.pi / 2 + k * 0.05, sw end
          return 380, 446 - k * 42, math.pi / 2 + k * 0.05, sw
        end,
        trickPos = function(p) local t = trick4[p] return t.x, t.y, t.r end,
        bubble = function(seat, pt) pt:drawBubble(seat.bx, seat.by, seat.tx, seat.ty, seat.right) end,
      }
    end
  end

  -- Responsive mobile layout (phones & tablets)
  local pf = UI.phoneFactor
  local ex = UI.extraX
  local hudScale = 1.14 + 0.20 * pf
  local handW = math.floor(122 + (n == 2 and 46 or 42) * pf + 0.5)
  local handH = handW * RATIO
  local handStep = math.floor(handW * 1.14 + 0.5)
  local handY = 776 - handH / 2
  local deckW = math.floor(122 + (hasMatch and 10 or 18) * pf + 0.5)
  local deckH = deckW * RATIO
  local pileW = math.floor(104 - 4 * pf + 0.5)
  local pileH = pileW * RATIO
  local hudL = math.floor(18 - ex + 0.5)
  local pileX = math.floor(1120 + ex + 0.5)
  local trumpDX = math.floor(deckW * 0.56 + 0.5)

  local deckY = hasMatch and math.floor(304 + 12 * pf + 0.5) or math.floor(284 - 10 * pf + 0.5)

  if n == 2 then
    local oppW = math.floor(104 - 16 * pf + 0.5)
    local oppH = oppW * RATIO
    local oppY = 14 + oppH / 2
    local oppStep = math.floor(oppW * 1.22 + 0.5)
    local trickW = math.floor(114 + 34 * pf + 0.5)
    local trickY = math.floor(372 - 72 * pf + 0.5)
    local trickDX = math.floor(trickW * 0.62 + 0.5)
    local trick2 = {
      { x = 640 - trickDX, y = trickY + 4, r = -0.06 },
      { x = 640 + trickDX, y = trickY - 4, r = 0.08 },
    }
    return {
      n = 2,
      handW = handW, handH = handH, deckW = deckW, deckH = deckH, pileW = pileW, pileH = pileH,
      hudL = hudL, hudScale = hudScale, trumpDX = trumpDX, talkBtnX = 862, talkMenuX = 850,
      deck = { x = math.floor(hudL + 148 + 24 * pf + 0.5), y = deckY },
      piles = { { x = pileX, y = 610 }, { x = pileX, y = 190 } },
      statusY = math.floor(498 - 64 * pf + 0.5),
      toastY = math.floor(290 - 50 * pf + 0.5),
      trickW = trickW,
      seats = { [2] = { px = math.floor(958 + ex * 0.45 + 0.5), py = 100, pw = math.floor(114 + 10 * pf + 0.5) } },
      handPos = function(p, i, count)
        local k = i - (count + 1) / 2
        if p == HUMAN then return 640 + k * handStep, handY, k * 0.035, handW end
        return 640 + k * oppStep, oppY, -k * 0.035, oppW
      end,
      trickPos = function(_, slot) local t = trick2[slot] return t.x, t.y, t.r end,
      bubble = function(seat, pt)
        local by = seat.py + seat.pw * 7 / 12
        pt:drawBubble(seat.px + 80, by + 54, seat.px, by + 46, true)
      end,
    }
  else
    local sideW = math.floor(78 + 4 * pf + 0.5)
    local trickW = math.floor(102 + 16 * pf + 0.5)
    local trickCY = math.floor(392 - 42 * pf + 0.5)
    local trickDY = math.floor(66 - 22 * pf + 0.5)
    local trickDX = math.floor(104 + 16 * pf + 0.5)
    local trick4 = {
      { x = 640, y = trickCY + trickDY, r = -0.04 },
      { x = 640 + trickDX, y = trickCY, r = 0.10 },
      { x = 640, y = trickCY - trickDY, r = 0.05 },
      { x = 640 - trickDX, y = trickCY, r = -0.09 },
    }
    local s2x = math.floor(924 + ex * 0.85 + 0.5)
    local s4x = math.floor(380 - ex * 0.15 + 0.5)
    local s3x = math.floor(816 + ex * 0.62 + 0.5)
    local s3y = math.floor(74 - 8 * pf + 0.5)
    local sidePy = math.floor(226 - 16 * pf + 0.5)
    local sideHandY = math.floor(438 - 14 * pf + 0.5)
    local sideStep = math.floor(40 - 6 * pf + 0.5)
    local sideBy = math.floor(536 - 16 * pf + 0.5)
    local sideTy = math.floor(522 - 16 * pf + 0.5)
    local talkBtnX = math.max(854, 640 + math.floor(handStep * 1.5) + 22)
    local talkW = math.floor(410 + 70 * pf + 0.5)
    local talkMenuX = math.min(math.floor(UI.right - talkW - 18), math.max(850, talkBtnX - 100))
    return {
      n = 4,
      handW = handW, handH = handH, deckW = deckW, deckH = deckH, pileW = pileW, pileH = pileH,
      hudL = hudL, hudScale = hudScale, trumpDX = trumpDX, talkBtnX = talkBtnX, talkMenuX = talkMenuX,
      deck = { x = math.floor(100 - ex * 0.80 + 0.5), y = deckY },
      piles = { { x = pileX, y = 610 }, { x = pileX, y = 190 } },
      statusY = math.floor(210 - 52 * pf + 0.5),
      toastY = math.floor(284 - 26 * pf + 0.5),
      trickW = trickW,
      seats = {
        [2] = { px = s2x, py = sidePy, pw = math.floor(96 + 8 * pf + 0.5), bx = s2x + 110, by = sideBy, tx = s2x, ty = sideTy, right = true },
        [3] = { px = s3x, py = s3y, pw = math.floor(90 + 8 * pf + 0.5), bx = s3x + 60, by = s3y - 26, tx = s3x + 46, ty = s3y - 10 },
        [4] = { px = s4x, py = sidePy, pw = math.floor(96 + 8 * pf + 0.5), bx = s4x - 110, by = sideBy, tx = s4x, ty = sideTy },
      },
      humanBubble = { bx = talkBtnX - 12, by = 590, tx = talkBtnX - 22, ty = 606 },
      handPos = function(p, i, count)
        local k = i - (count + 1) / 2
        if p == HUMAN then return 640 + k * handStep, handY, k * 0.035, handW end
        if p == 3 then return 640 - k * 40, 76, math.pi - k * 0.06, sideW end
        if p == 2 then return s2x, sideHandY + k * sideStep, -math.pi / 2 + k * 0.05, sideW end
        return s4x, sideHandY - k * sideStep, math.pi / 2 + k * 0.05, sideW
      end,
      trickPos = function(p) local t = trick4[p] return t.x, t.y, t.r end,
      bubble = function(seat, pt) pt:drawBubble(seat.bx, seat.by, seat.tx, seat.ty, seat.right) end,
    }
  end
end

local nextDealer = { [2] = 2, [4] = 4 } -- the human leads the first game of each mode

local S -- per-game state

---------------------------------------------------------------- sprites
-- A sprite is the on-screen version of a card: position, rotation, width, flip
-- (0 = face down, 1 = face up), hover lift and drawing order z.

-- create (or replace) the sprite for card c
local function newSprite(c, x, y, r, faceUp, w)
  local sp = { c = c, x = x, y = y, r = r or 0, w = w or (S and S.L.deckW or CW), flip = faceUp and 1 or 0, lift = 0, z = 0 }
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
  if S.bufferedCard and (love.timer.getTime() - (S.bufferedAt or 0)) <= 0.35 then
    for idx, c in ipairs(S.game.hands[HUMAN]) do
      if c == S.bufferedCard then
        S.bufferedCard, S.bufferedAt = nil, nil
        return idx
      end
    end
  end
  S.bufferedCard, S.bufferedAt = nil, nil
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
  local tsp = newSprite(g.trumpCard, S.L.deck.x, S.L.deck.y, 0, false, S.L.deckW)
  tsp.z = -1
  moveSprite(tsp, S.L.deck.x + S.L.trumpDX, S.L.deck.y, math.pi / 2, 0.5, true, nil, S.L.deckW)
  wait(0.3)
  Sfx.play("play", 0.6)
  wait(0.55)
  S.trumpShown = true
  toast("Briscola: " .. C.SUITS[g.trumpSuit], UI.VW / 2, UI.VH / 2, UI.GOLD)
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
    toast(msg, UI.VW / 2, S.L.toastY, TEAM_COL[wt])
    wait(0.9)
    S.highlight = nil
    -- sweep the trick into the winning side's pile, slightly untidily
    local pile = S.L.piles[wt]
    for _, c in ipairs(trickCards) do
      local sp = S.sprites[c]
      toTop(sp)
      local jx, jy = love.math.random(-6, 6), love.math.random(-6, 6)
      moveSprite(sp, pile.x + jx, pile.y + jy, love.math.random() * 0.3 - 0.15, 0.45, false, "inOutCubic", S.L.pileW)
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
        toast("The deck is empty — last three cards!", UI.VW / 2, UI.VH / 2, UI.CREAM)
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
local function talkW()
  if UI.portrait then return 660 end
  return math.floor(410 + 70 * UI.phoneFactor + 0.5)
end
local function talkRowH()
  if UI.portrait then return 72 end
  return math.floor((UI.mobile and 50 or 42) + 10 * UI.phoneFactor + 0.5)
end
local function talkX() return S and S.L.talkMenuX or 850 end
-- top edge and height of the talk menu
local function talkRows()
  local n = #Talk.KINDS
  local head = UI.portrait and 56 or 44
  local h = head + n * talkRowH() + 10
  local bottomY = UI.portrait and (S.L.barY - 12) or 690
  local y0 = bottomY - h
  return y0, h, head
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

local function infoModalRect()
  local topY = S and S.L.topY or 0
  local botY = S and S.L.botY or 1280
  local w = 676
  local h = math.min(820, (botY - topY) - 160)
  local x = 22
  local y = math.floor((topY + botY - h) / 2)
  return x, y, w, h
end

local function buildButtons()
  local cx = UI.VW / 2
  local pf = UI.phoneFactor
  if UI.portrait then
    local topY = S.L.topY
    local pbw, pbh, pbs = 380, 82, 32
    local py = math.floor((S.L.topY + S.L.botY - 460) / 2)
    S.pauseButtons = {
      UI.button("Resume", cx - pbw / 2, py + 116, pbw, pbh, function() S.paused = false end, { size = pbs }),
      UI.button("Options", cx - pbw / 2, py + 216, pbw, pbh, function() Options.show() end, { size = pbs, color = { 0.12, 0.22, 0.30 } }),
      UI.button("Main menu", cx - pbw / 2, py + 316, pbw, pbh, function() SwitchScene("menu") end, { size = pbs }),
    }
    S.menuButton = UI.button("Menu", 20, topY + 16, 114, 74,
      function() S.paused = true; S.modalOpenedAt = love.timer.getTime() end, { size = 26 })
    S.trackerButton = UI.button("Pts / Trk", 566, topY + 16, 134, 74,
      function()
        S.infoOpen = not S.infoOpen
        if S.infoOpen then S.modalOpenedAt = love.timer.getTime() end
      end, { size = 24, color = { 0.12, 0.22, 0.30 } })
    local ix, iy, iw, ih = infoModalRect()
    S.infoToggleBtn = UI.button(Options.tracker and "Show Card Points" or "Show Card Tracker",
      ix + 24, iy + ih - 102, 336, 76, function()
        Options.toggleTracker()
        S.infoToggleBtn.label = Options.tracker and "Show Card Points" or "Show Card Tracker"
      end, { size = 25, color = { 0.12, 0.22, 0.30 } })
    S.infoCloseBtn = UI.button("Close", ix + iw - 264, iy + ih - 102, 240, 76,
      function() S.infoOpen = false end, { size = 28 })
    local prw, prh, prs = 296, 80, 28
    local pry = math.floor((S.L.topY + S.L.botY) / 2 + 64)
    S.promptButtons = {
      UI.button("End now", cx - prw - 14, pry, prw, prh, function() S.promptChoice = "end" end,
        { size = prs, color = { 0.45, 0.07, 0.10 } }),
      UI.button("Play it out", cx + 14, pry, prw, prh, function() S.promptChoice = "continue" end,
        { size = prs, color = { 0.16, 0.38, 0.20 } }),
    }
    S.talkButton = UI.button("Talk", S.L.talkBtnX, S.L.barY, 230, 72,
      function() S.talkOpen = not S.talkOpen end, { size = 28, color = { 0.12, 0.22, 0.30 } })
    return
  end
  S.trackerButton = nil
  S.infoOpen = false
  local pbw = math.floor(260 + 60 * pf + 0.5)
  local pbh = math.floor(60 + 10 * pf + 0.5)
  local pbs = math.floor(26 + 4 * pf + 0.5)
  S.pauseButtons = {
    UI.button("Resume", cx - pbw / 2, math.floor(360 - 16 * pf + 0.5), pbw, pbh, function() S.paused = false end, { size = pbs }),
    UI.button("Options", cx - pbw / 2, math.floor(440 - 4 * pf + 0.5), pbw, pbh, function() Options.show() end, { size = pbs, color = { 0.12, 0.22, 0.30 } }),
    UI.button("Main menu", cx - pbw / 2, math.floor(520 + 8 * pf + 0.5), pbw, pbh, function() SwitchScene("menu") end, { size = pbs }),
  }
  S.menuButton = UI.button("Menu", S.L.hudL, UI.mobile and 730 or 744,
    UI.mobile and math.floor(132 + 22 * pf + 0.5) or 100,
    UI.mobile and math.floor(52 + 6 * pf + 0.5) or 40,
    function() S.paused = true; S.modalOpenedAt = love.timer.getTime() end, { size = UI.mobile and math.floor(20 + 5 * pf + 0.5) or 18 })
  local prw = math.floor(230 + 50 * pf + 0.5)
  local prh = math.floor(60 + 10 * pf + 0.5)
  local prs = math.floor(24 + 5 * pf + 0.5)
  local pry = math.floor(440 + 18 * pf + 0.5)
  S.promptButtons = {
    UI.button("End now", cx - prw - 20, pry, prw, prh, function() S.promptChoice = "end" end,
      { size = prs, color = { 0.45, 0.07, 0.10 } }),
    UI.button("Play it out", cx + 20, pry, prw, prh, function() S.promptChoice = "continue" end,
      { size = prs, color = { 0.16, 0.38, 0.20 } }),
  }
  S.talkButton = UI.button("Talk to partner", S.L.talkBtnX, UI.mobile and 694 or 704,
    UI.mobile and math.floor(204 + 32 * pf + 0.5) or 186,
    UI.mobile and math.floor(52 + 6 * pf + 0.5) or 44, function() S.talkOpen = not S.talkOpen end,
    { size = UI.mobile and math.floor(20 + 4 * pf + 0.5) or 19, color = { 0.12, 0.22, 0.30 } })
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
    L = makeLayout(n, match ~= nil),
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
  buildButtons()
end

-- reflow table positions if the screen dimensions or orientation change mid-game
function Play.resize()
  if not S then return end
  S.L = makeLayout(S.n, S.match ~= nil)
  buildButtons()
  for p = 1, S.n do layoutHand(p, 0.01) end
  local tsp = S.sprites[S.game.trumpCard]
  if tsp and S.trumpShown and #S.game.deck > 0 then
    tsp.x, tsp.y, tsp.w = S.L.deck.x + S.L.trumpDX, S.L.deck.y, S.L.deckW
  end
  for _, sp in pairs(S.sprites) do
    if sp.pile then
      local pile = S.L.piles[sp.pile]
      sp.x, sp.y, sp.w = pile.x, pile.y, S.L.pileW
    end
  end
end

-- overlay offering to end a decided game early
local function drawPrompt()
  local p = S.prompt
  local a = math.min(1, p.t * 4)
  local pf = UI.phoneFactor
  local cx = UI.VW / 2
  local pw = UI.portrait and 672 or math.floor(640 + 140 * pf + 0.5)
  local ph = UI.portrait and 370 or math.floor(280 + 50 * pf + 0.5)
  local py = UI.portrait and math.floor((S.L.topY + S.L.botY - ph) / 2) or math.floor(250 - 14 * pf + 0.5)
  lg.setColor(0, 0, 0, 0.55 * a)
  lg.rectangle("fill", UI.left, UI.top, UI.right - UI.left, UI.bottom - UI.top)
  UI.panel(cx - pw / 2, py, pw, ph, 0.94)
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
  if UI.portrait then
    UI.text(title, cx - pw / 2 + 24, py + 24, 34, TEAM_COL[p.winner], "center", pw - 48, true)
    UI.ctext(score, cx, py + 114, 32, UI.CREAM)
    UI.text("End the game now, or play out the remaining cards for the final score?", cx - pw / 2 + 28, py + 174, 24, UI.DIM, "center", pw - 56)
  else
    UI.ctext(title, cx, py + 22, math.floor(28 + 6 * pf + 0.5), TEAM_COL[p.winner], true)
    UI.ctext(score, cx, py + 76, math.floor(24 + 5 * pf + 0.5), UI.CREAM)
    UI.ctext("End the game now, or play out the remaining cards for the final score?", cx, py + 130, math.floor(17 + 4 * pf + 0.5), UI.DIM)
  end
  for _, b in ipairs(S.promptButtons) do b:draw() end
  if not UI.mobile then
    UI.ctext("Enter: end now   ·   P: play it out", 640, 506, 13, { 1, 1, 1, 0.45 })
  end
end

-- which of the human's cards is under (mx, my) (or the current pointer), if they may play now
local function hoveredHandIndex(mx, my, ignoreAwaiting)
  if (not ignoreAwaiting and not S.awaiting) or S.paused or S.infoOpen or S.talkOpen or S.prompt then return nil end
  if not mx then mx, my = UI.mouse() end
  local hand = S.game.hands[HUMAN]
  local hw, hh = S.L.handW, S.L.handH
  local padX = UI.mobile and 14 or 0
  local padTop = UI.mobile and 36 or 30
  local padBot = UI.mobile and 30 or 0
  -- test from rightmost (drawn on top) to leftmost
  for i = #hand, 1, -1 do
    local sp = S.sprites[hand[i]]
    if sp and math.abs(mx - sp.x) <= hw / 2 + padX and my >= sp.y - hh / 2 - padTop and my <= sp.y + hh / 2 + padBot then
      return i
    end
  end
  return nil
end

-- which talk menu row is under (mx, my) (or the current pointer)
local function hoveredTalkRow(mx, my)
  if not S.talkOpen then return nil end
  if not mx then mx, my = UI.mouse() end
  local y0, _, head = talkRows()
  local tx = talkX()
  if mx < tx or mx > tx + talkW() then return nil end
  local k = math.floor((my - (y0 + head)) / talkRowH()) + 1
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
  if S.trackerButton then S.trackerButton:update(dt) end
  if S.infoOpen then
    S.infoToggleBtn:update(dt)
    S.infoCloseBtn:update(dt)
    return
  end
  if not canTalk() then S.talkOpen = false end
  if canTalk() then S.talkButton:update(dt) end
  if S.prompt then
    S.prompt.t = S.prompt.t + dt
    for _, b in ipairs(S.promptButtons) do b:update(dt) end
  end
  -- holding Space (or holding the table on mobile during animations) fast-forwards waits
  if S.awaiting or S.paused or S.infoOpen or S.prompt or S.talkOpen then S.fastTouchId = nil end
  local touchFast = UI.mobile and not S.awaiting and not S.prompt and not S.talkOpen
    and (S.fastTouchId ~= nil or (not love.touch and love.mouse.isDown(1) and not S.menuButton:contains(UI.mouse())))
  local speed = ((love.keyboard.isDown("space") and not S.talkOpen) or touchFast) and 4 or 1
  if AUTOPLAY then speed = AUTOPLAY end
  local sdt = dt * speed
  Tween.update(sdt)

  if UI.mobile and S.hoverTouchId then
    S.hoverIndex = hoveredHandIndex(S.hoverTouchX, S.hoverTouchY)
  else
    S.hoverIndex = (not UI.mobile or love.mouse.isDown(1)) and hoveredHandIndex() or nil
  end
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
  if UI.portrait and sp.pile and not Tween.busy(sp) then return end
  local f = sp.flip
  local squash = math.abs(2 * f - 1)
  local faceUp = f >= 0.5
  if UI.portrait and S.n == 4 and not faceUp and not Tween.busy(sp) then
    for p = 2, 4 do
      for _, c in ipairs(S.game.hands[p]) do
        if c == sp.c then return end
      end
    end
  end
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
    Art.drawCard(nil, dx - i * 0.6, dy - i * 1.2, S.L.deckW, 0, false, { shadow = i == 0 })
  end
  local remain = #g.deck
  if remain > 0 then
    if UI.portrait then
      local labelY = dy + S.L.deckH / 2 + 6
      UI.ctext(remain .. (remain == 1 and " card" or " cards"), dx + 14, labelY, 22, UI.CREAM, true)
    else
      local labelY = dy + S.L.deckH / 2 + (UI.mobile and 8 or 26)
      local labelSize = math.floor((UI.mobile and 20 or 18) + 6 * UI.phoneFactor + 0.5)
      UI.ctext(remain .. (remain == 1 and " card" or " cards"), dx + 20, labelY, labelSize, UI.CREAM, true)
    end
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

-- bounds of whichever bottom-left reference panel is shown (tappable on mobile to switch)
local function infoPanelRect()
  local x = S.L.hudL
  local hs = S.L.hudScale or 1
  local bottomY = UI.mobile and 726 or 736
  if Options.tracker then
    local w = math.floor(320 * hs + 0.5)
    local rowH = math.floor(19 * hs + 0.5)
    local headH = math.floor((UI.mobile and 28 or 30) * hs + 0.5)
    local suitH = math.floor((UI.mobile and 22 or 24) * hs + 0.5)
    local footH = math.floor((UI.mobile and 44 or 50) * hs + 0.5)
    local h = headH + suitH + 6 * rowH + footH
    return x, bottomY - h, w, h
  else
    local w = math.floor(230 * hs + 0.5)
    local rowH = math.floor(19 * hs + 0.5)
    local headH = math.floor(30 * hs + 0.5)
    local footH = math.floor(26 * hs + 0.5)
    local h = headH + #LEGEND * rowH + footH
    return x, UI.mobile and (bottomY - h) or 556, w, h
  end
end

-- panel listing card points, strongest first
local function drawLegend()
  local x, y, w, h = infoPanelRect()
  local hs = S.L.hudScale or 1
  local rowH = math.floor(19 * hs + 0.5)
  local headH = math.floor(30 * hs + 0.5)
  local szTitle = math.floor(15 * hs + 0.5)
  local szSub = math.floor(12 * hs + 0.5)
  local szRow = math.floor(16 * hs + 0.5)
  local szFoot = math.floor(13 * hs + 0.5)
  UI.panel(x, y, w, h, 0.7)
  UI.text("CARD POINTS", x + 12 * hs, y + 8 * hs, szTitle, UI.GOLD)
  UI.text(UI.mobile and "Tap for tracker" or "strongest first", x, y + 10 * hs, szSub, UI.DIM, "right", w - 12 * hs)
  for i, row in ipairs(LEGEND) do
    local ry = y + headH + (i - 1) * rowH
    if i % 2 == 1 then
      lg.setColor(1, 1, 1, 0.05)
      lg.rectangle("fill", x + 6, ry - 1, w - 12, rowH)
    end
    UI.text(row[1], x + 14 * hs, ry, szRow, UI.CREAM)
    UI.text(row[2], x, ry, szRow, row[2] == "0" and UI.DIM or UI.GOLD, "right", w - 14 * hs)
  end
  UI.text("120 in total  ·  61 to win", x, y + h - math.floor(22 * hs + 0.5), szFoot, UI.DIM, "center", w)
end

-- the card tracker (Options / C): the legend, with each counting card marked by suit
local TRACK_ROWS = { { 1, "Asso (1)", "11" }, { 3, "Tre (3)", "10" }, { 10, "Re (10)", "4" }, { 9, "Cavallo (9)", "3" }, { 8, "Fante (8)", "2" } }

-- tracker symbol: "out" = gold dot, "hand" = ring, anything else (played) = faint dot
local function marker(kind, cx, cy, hs)
  hs = hs or 1
  if kind == "out" then
    lg.setColor(0.95, 0.76, 0.32, 1)
    lg.circle("fill", cx, cy, 6 * hs)
  elseif kind == "hand" then
    lg.setColor(0.98, 0.94, 0.84, 1)
    lg.setLineWidth(2)
    lg.circle("line", cx, cy, 5.5 * hs)
    lg.setLineWidth(1)
  else
    lg.setColor(1, 1, 1, 0.22)
    lg.circle("fill", cx, cy, 2.2 * hs)
  end
end

-- grid of counting cards by suit, plus the totals still out
local function drawTracker()
  local g = S.game
  local info = Tracker.summary(g, HUMAN)
  local x, y, w, h = infoPanelRect()
  local hs = S.L.hudScale or 1
  local rowH = math.floor(19 * hs + 0.5)
  local headH = math.floor((UI.mobile and 28 or 30) * hs + 0.5)
  local suitH = math.floor((UI.mobile and 22 or 24) * hs + 0.5)
  local szTitle = math.floor(15 * hs + 0.5)
  local szSub = math.floor(12 * hs + 0.5)
  local szRow = math.floor(16 * hs + 0.5)
  local szSum = math.floor(14 * hs + 0.5)
  local szKey = math.floor(13 * hs + 0.5)
  UI.panel(x, y, w, h, 0.75)
  UI.text("CARD TRACKER", x + 12 * hs, y + 8 * hs, szTitle, UI.GOLD)
  UI.text(UI.mobile and "Tap to hide" or "C hides", x, y + 10 * hs, szSub, UI.DIM, "right", w - 12 * hs)
  local function colX(s) return x + (172 + (s - 1) * 38) * hs end
  local hy = y + headH
  -- the briscola column is shaded
  lg.setColor(0.86, 0.68, 0.28, 0.16)
  lg.rectangle("fill", colX(g.trumpSuit) - 17 * hs, hy - 2, 34 * hs, suitH + 6 * rowH + 4, 6, 6)
  for s = 1, 4 do Art.symbol(s, colX(s), hy + 10 * hs, 0.32 * hs) end
  for i = 1, 6 do
    local ry = hy + suitH + (i - 1) * rowH
    if i % 2 == 1 then
      lg.setColor(1, 1, 1, 0.05)
      lg.rectangle("fill", x + 6, ry - 1, w - 12, rowH)
    end
    local row = TRACK_ROWS[i]
    if row then
      UI.text(row[2], x + 14 * hs, ry, szRow, UI.CREAM)
      UI.text(row[3], x, ry, szRow, UI.GOLD, "right", 140 * hs)
      for s = 1, 4 do marker(info.status[C.id(s, row[1])], colX(s), ry + rowH / 2, hs) end
    else
      -- the 0-point cards: how many of each suit are still out (of 5)
      UI.text("7 6 5 4 2", x + 14 * hs, ry, szRow, UI.DIM)
      UI.text("0", x, ry, szRow, UI.DIM, "right", 140 * hs)
      for s = 1, 4 do
        local k = info.low[s]
        UI.text(tostring(k), colX(s) - 15 * hs, ry, szRow, k > 0 and UI.CREAM or UI.DIM, "center", 30 * hs)
      end
    end
  end
  local fy = hy + suitH + 6 * rowH + 4
  UI.text(string.format("%d pts  ·  %d briscol%s still out", info.points, info.trumps,
    info.trumps == 1 and "a" or "e"), x, fy, szSum, UI.CREAM, "center", w)
  -- key
  local ky = fy + math.floor((UI.mobile and 19 or 22) * hs + 0.5)
  marker("out", x + 40 * hs, ky + 7 * hs, hs); UI.text("still out", x + 50 * hs, ky, szKey, UI.DIM)
  marker("hand", x + 134 * hs, ky + 7 * hs, hs); UI.text("in your hand", x + 144 * hs, ky, szKey, UI.DIM)
  marker("played", x + 248 * hs, ky + 7 * hs, hs); UI.text("played", x + 256 * hs, ky, szKey, UI.DIM)
end

-- running match score, under the briscola panel
local function drawMatch()
  local m = S.match
  if not m then return end
  local x = S.L.hudL
  local hs = S.L.hudScale or 1
  local pf = UI.phoneFactor
  local w = math.floor(230 * hs + 0.5)
  local topY = UI.mobile and (14 + math.floor(92 * hs + 0.5) + 4) or 118
  local h = UI.mobile and math.floor(48 * hs + 0.5) or 74
  UI.panel(x, topY, w, h, 0.7)
  UI.text("MATCH", x + 12 * hs, topY + 4 * hs, math.floor(14 * hs + 0.5), UI.GOLD)
  UI.text(Match.label(m.bestOf) .. "  ·  game " .. Match.gameNo(m), x + 12 * hs, topY + 5 * hs, math.floor(12 * hs + 0.5), UI.DIM, "right", w - 24 * hs)
  local us = S.n == 4 and "Us" or "You"
  local them = S.n == 4 and "Them" or (Portrait.SHORT[S.seats[2].portrait.level] or nameOf(2))
  local rowY = topY + math.floor((UI.mobile and 23 or 36) * (UI.mobile and hs / 1.14 or 1) + 0.5)
  local szTeam = math.floor(16 * hs + 0.5)
  local szScore = math.floor(20 * hs + 0.5)
  UI.text(us, x + 12 * hs, rowY, szTeam, UI.CREAM, "left", 90 * hs)
  UI.text(m.wins[1] .. " – " .. m.wins[2], x + 12 * hs + UI.textWidth(us, szTeam) + 12 * hs, rowY - 3 * hs, szScore, UI.GOLD, "left", 90 * hs, true)
  UI.text(them, x + 12 * hs, rowY, szTeam, UI.CREAM, "right", w - 24 * hs)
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
        UI.text(text, pos.px - 130, pos.py + pos.pw * 7 / 12 + 54 + 12 * UI.phoneFactor, math.floor(13 + 4 * UI.phoneFactor + 0.5), UI.GOLD, "center", 260)
      end
    end
  end
end

-- full-width portrait modal for Card Tracker or Card Points
local function drawInfoModal()
  local x, y, w, h = infoModalRect()
  local g = S.game
  lg.setColor(0, 0, 0, 0.65)
  lg.rectangle("fill", UI.left, UI.top, UI.right - UI.left, UI.bottom - UI.top)
  UI.panel(x, y, w, h, 0.96)
  if Options.tracker then
    local info = Tracker.summary(g, HUMAN)
    UI.text("CARD TRACKER", x + 28, y + 22, 34, UI.GOLD, nil, nil, true)
    local function colX(s) return x + 318 + (s - 1) * 86 end
    local hy = y + 84
    local rowH = 62
    lg.setColor(0.86, 0.68, 0.28, 0.16)
    lg.rectangle("fill", colX(g.trumpSuit) - 34, hy - 6, 68, 52 + 6 * rowH + 8, 8, 8)
    for s = 1, 4 do Art.symbol(s, colX(s), hy + 20, 0.58) end
    for i = 1, 6 do
      local ry = hy + 52 + (i - 1) * rowH
      if i % 2 == 1 then
        lg.setColor(1, 1, 1, 0.05)
        lg.rectangle("fill", x + 16, ry - 4, w - 32, rowH - 2, 6, 6)
      end
      local row = TRACK_ROWS[i]
      if row then
        UI.text(row[2], x + 28, ry + 10, 28, UI.CREAM)
        UI.text(row[3], x, ry + 10, 28, UI.GOLD, "right", 268)
        for s = 1, 4 do marker(info.status[C.id(s, row[1])], colX(s), ry + rowH / 2 - 2, 1.85) end
      else
        UI.text("7 6 5 4 2", x + 28, ry + 10, 28, UI.DIM)
        UI.text("0", x, ry + 10, 28, UI.DIM, "right", 268)
        for s = 1, 4 do
          local k = info.low[s]
          UI.text(tostring(k), colX(s) - 24, ry + 10, 28, k > 0 and UI.CREAM or UI.DIM, "center", 48)
        end
      end
    end
    local fy = hy + 52 + 6 * rowH + 18
    UI.text(string.format("%d pts  ·  %d briscol%s still out", info.points, info.trumps,
      info.trumps == 1 and "a" or "e"), x, fy, 26, UI.CREAM, "center", w)
    local ky = fy + 46
    marker("out", x + 104, ky + 14, 1.6); UI.text("still out", x + 124, ky, 23, UI.DIM)
    marker("hand", x + 294, ky + 14, 1.6); UI.text("in hand", x + 314, ky, 23, UI.DIM)
    marker("played", x + 480, ky + 14, 1.6); UI.text("played", x + 500, ky, 23, UI.DIM)
  else
    UI.text("CARD POINTS", x + 28, y + 22, 34, UI.GOLD, nil, nil, true)
    UI.text("strongest first", x, y + 28, 24, UI.DIM, "right", w - 28)
    local rowH = 74
    local hy = y + 96
    for i, row in ipairs(LEGEND) do
      local ry = hy + (i - 1) * rowH
      if i % 2 == 1 then
        lg.setColor(1, 1, 1, 0.05)
        lg.rectangle("fill", x + 16, ry - 4, w - 32, rowH - 4, 8, 8)
      end
      UI.text(row[1], x + 32, ry + 14, 32, UI.CREAM)
      UI.text(row[2], x, ry + 14, 32, row[2] == "0" and UI.DIM or UI.GOLD, "right", w - 32)
    end
    UI.text("120 points in total  ·  61 to win", x, hy + 6 * rowH + 22, 26, UI.DIM, "center", w)
  end
  S.infoToggleBtn:draw()
  S.infoCloseBtn:draw()
end

-- the fixed table furniture: legend or tracker, match score, briscola, seats and piles
local function drawHud()
  local g = S.game
  if UI.portrait then
    local topY = S.L.topY
    -- top-center opponent (1v1) or partner (2v2) pill
    local px, py, pw, ph = 146, topY + 16, 408, 74
    UI.panel(px, py, pw, ph, 0.78)
    if S.n == 2 then
      local pt = S.seats[2].portrait
      pt:draw(px + 38, py + 37, 46)
      UI.text(pt:name(), px + 76, py + 11, 24, UI.CREAM, "left", 210, true)
      UI.text(AI.LABELS[S.level] .. " difficulty", px + 76, py + 41, 18, UI.DIM, "left", 210)
      UI.text(S.shownScores[2] .. " pts", px, py + 20, 28, UI.GOLD, "right", pw - 16, true)
    else
      local pt = S.seats[3].portrait
      pt:draw(px + 38, py + 37, 46)
      UI.text(pt:name(), px + 76, py + 11, 24, UI.CREAM, "left", 316, true)
      UI.text("Partner · " .. #g.hands[3] .. (#g.hands[3] == 1 and " card" or " cards"), px + 76, py + 41, 19, { 0.65, 0.96, 0.65, 1 }, "left", 316)
      local live3 = Talk.liveClaims(g, 3)
      if #live3 > 0 then
        UI.ctext("Partner holds " .. table.concat(live3, " & ") .. " di briscola", 360, topY + 96, 19, UI.GOLD, true)
      end
      -- opponent portraits in upper-left/right margins
      for _, p in ipairs({ 2, 4 }) do
        local seat, pos = S.seats[p], S.L.seats[p]
        local opt = seat.portrait
        opt:draw(pos.px, pos.py, pos.pw)
        opt:drawPlaque(pos.px, pos.py, pos.pw, #g.hands[p] .. (#g.hands[p] == 1 and " card" or " cards"))
        local live = Talk.liveClaims(g, p)
        if #live > 0 then
          UI.text("holds " .. table.concat(live, " & "), pos.px - 90, pos.py + pos.pw * 7 / 12 + 64, 17, UI.GOLD, "center", 180)
        end
      end
    end

    -- briscola badge (and team/match score in 2v2, or match score in 1v1)
    if S.n == 2 then
      local bx, by, bw, bh = 446, S.L.deck.y - 62, 258, 108
      UI.panel(bx, by, bw, bh, 0.78)
      UI.text("BRISCOLA", bx + 16, by + 10, 19, UI.GOLD)
      Art.symbol(g.trumpSuit, bx + 42, by + 64, 0.72)
      UI.text(C.SUITS[g.trumpSuit], bx + 80, by + 36, 30, UI.CREAM, nil, nil, true)
      UI.text(C.SUIT_EN[g.trumpSuit], bx + 82, by + 72, 19, UI.DIM)
      if S.match then
        local m = S.match
        local my = by + bh + 10
        UI.panel(bx, my, bw, 66, 0.75)
        UI.text("MATCH · " .. Match.label(m.bestOf), bx + 14, my + 8, 17, UI.GOLD)
        UI.text("You " .. m.wins[1] .. " – " .. m.wins[2] .. " " .. (Portrait.SHORT[S.seats[2].portrait.level] or nameOf(2)),
          bx + 14, my + 32, 22, UI.CREAM)
      end
      -- YOU score badge on right of status bar
      local sx, sy, sw, sh = 552, S.L.barY, 152, 72
      UI.panel(sx, sy, sw, sh, 0.78)
      UI.text("YOU", sx, sy + 8, 17, UI.DIM, "center", sw)
      UI.text(S.shownScores[1] .. " pts", sx, sy + 30, 30, UI.GOLD, "center", sw, true)
    else
      local bx, by, bw = 368, topY + 106, 336
      UI.panel(bx, by, bw, 80, 0.78)
      UI.text("BRISCOLA", bx + 14, by + 6, 17, UI.GOLD)
      Art.symbol(g.trumpSuit, bx + 38, by + 50, 0.54)
      UI.text(C.SUITS[g.trumpSuit], bx + 68, by + 28, 28, UI.CREAM, nil, nil, true)
      UI.text(C.SUIT_EN[g.trumpSuit], bx + 68, by + 36, 18, UI.DIM, "right", bw - 82)
      local sy = by + 88
      UI.panel(bx, sy, bw, S.match and 90 or 62, 0.78)
      UI.text("Us  " .. S.shownScores[1], bx + 16, sy + 13, 25, TEAM_COL[1], "left", 140, true)
      UI.text(S.shownScores[2] .. "  Them", bx + 150, sy + 13, 25, TEAM_COL[2], "right", bw - 166, true)
      if S.match then
        local m = S.match
        UI.text(Match.label(m.bestOf) .. " · Match " .. m.wins[1] .. "–" .. m.wins[2], bx + 14, sy + 54, 19, UI.GOLD, "center", bw - 28)
      end
    end
    return
  end
  if Options.tracker then drawTracker() else drawLegend() end
  drawMatch()
  -- trump indicator
  local hx = S.L.hudL
  local hs = S.L.hudScale or 1
  local hy = UI.mobile and 14 or 18
  local bw, bh = math.floor(230 * hs + 0.5), math.floor(92 * hs + 0.5)
  UI.panel(hx, hy, bw, bh)
  UI.text("BRISCOLA", hx + 12 * hs, hy + 8 * hs, math.floor(15 * hs + 0.5), UI.GOLD)
  Art.symbol(g.trumpSuit, hx + 34 * hs, hy + 54 * hs, 0.6 * hs)
  UI.text(C.SUITS[g.trumpSuit], hx + 66 * hs, hy + 30 * hs, math.floor(26 * hs + 0.5), UI.CREAM, nil, nil, true)
  UI.text(C.SUIT_EN[g.trumpSuit], hx + 68 * hs, hy + 62 * hs, math.floor(15 * hs + 0.5), UI.DIM)

  drawSeats()

  -- capture piles, one per side
  local pw, ph = S.L.pileW, S.L.pileH
  for t = 1, 2 do
    local px, py = S.L.piles[t].x, S.L.piles[t].y
    local has = #g.captured[t] > 0
    if not has then
      lg.setColor(1, 1, 1, 0.12)
      lg.setLineWidth(2)
      lg.rectangle("line", px - pw / 2, py - ph / 2, pw, ph, 10, 10)
      lg.setLineWidth(1)
    end
    local label
    if S.n == 2 then label = t == 1 and "Your tricks" or (nameOf(2) .. "'s tricks")
    else label = t == 1 and "Your team" or "Opponents" end
    local pf = UI.phoneFactor
    local lblSz = math.floor(16 + 6 * pf + 0.5)
    local ptsSz = math.floor(22 + 8 * pf + 0.5)
    local ty = t == 1 and (py - ph / 2 - 52 - 14 * pf) or (py + ph / 2 + 12)
    UI.ctext(label, px, ty, lblSz, UI.DIM, true)
    UI.ctext(S.shownScores[t] .. " pts", px, ty + lblSz + 2, ptsSz, UI.GOLD, true)
  end
end

-- list of things to say; ones not currently allowed are dimmed
local function drawTalkMenu()
  local y0, h, head = talkRows()
  local tx = talkX()
  local tw, tr = talkW(), talkRowH()
  local pf = UI.phoneFactor
  local szHead = UI.portrait and 24 or math.floor(16 + 4 * pf + 0.5)
  local szSubHead = UI.portrait and 20 or math.floor(13 + 3 * pf + 0.5)
  UI.panel(tx, y0, tw, h, 0.95)
  UI.text("TABLE TALK", tx + 18, y0 + 12, szHead, UI.GOLD)
  UI.text("everyone hears it", tx, y0 + 14, szSubHead, UI.DIM, "right", tw - 18)
  local hover = (not UI.mobile or love.mouse.isDown(1)) and hoveredTalkRow() or nil
  local rowPad = UI.mobile and 6 or 2
  local szNum = UI.portrait and 26 or math.floor(17 + 4 * pf + 0.5)
  local szSub = UI.portrait and 20 or math.floor(13 + 3 * pf + 0.5)
  for k, kind in ipairs(Talk.KINDS) do
    local ry = y0 + head + (k - 1) * tr
    local ok = Talk.allowed(S.game, HUMAN, kind)
    if ok and hover == k then
      lg.setColor(1, 0.85, 0.4, 0.16)
      lg.rectangle("fill", tx + 6, ry, tw - 12, tr - 2, 6, 6)
    end
    local a = ok and 1 or 0.32
    UI.text(tostring(k), tx + 16, ry + rowPad + 7, szNum, { UI.GOLD[1], UI.GOLD[2], UI.GOLD[3], a })
    local m = Talk.MENU[kind]
    UI.text(m[1], tx + 48, ry + rowPad, szNum, { UI.CREAM[1], UI.CREAM[2], UI.CREAM[3], a })
    UI.text(m[2], tx + 48, ry + rowPad + (UI.portrait and 30 or math.floor(20 + 4 * pf + 0.5)), szSub, { UI.DIM[1], UI.DIM[2], UI.DIM[3], a * 0.9 })
  end
end

local function pausePanelRect()
  if UI.portrait then
    local pw, ph = 520, 440
    local py = math.floor((S.L.topY + S.L.botY - ph) / 2)
    return 360 - pw / 2, py, pw, ph
  end
  local pf = UI.phoneFactor
  local pw = math.floor(360 + 80 * pf + 0.5)
  local ph = math.floor(350 + 50 * pf + 0.5)
  local py = math.floor(260 - 20 * pf + 0.5)
  return 640 - pw / 2, py, pw, ph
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
  local pf = UI.phoneFactor
  local cx = UI.VW / 2
  if UI.portrait then
    local text = S.status
    if S.thinking then
      local dots = math.floor(love.timer.getTime() * 3) % 4
      text = nameOf(S.thinking) .. " is thinking" .. string.rep(".", dots)
    end
    if text ~= "" then
      local sw = S.n == 2 and 524 or 446
      UI.panel(16, S.L.barY, sw, 72, 0.65)
      UI.text(text, 28, S.L.barY + math.floor((72 - UI.textHeight(25)) / 2 + 0.5), 25, UI.CREAM, "center", sw - 24)
    end
  else
    if S.status ~= "" then
      local text = S.status
      if S.thinking then
        local dots = math.floor(love.timer.getTime() * 3) % 4
        text = nameOf(S.thinking) .. " is thinking" .. string.rep(".", dots)
      end
      local sz = math.floor(20 + 6 * pf + 0.5)
      local sh = math.floor(38 + 10 * pf + 0.5)
      local w = math.max(340, UI.textWidth(text, sz) + 44)
      UI.panel(cx - w / 2, S.L.statusY, w, sh, 0.6)
      UI.ctext(text, cx, S.L.statusY + math.floor((sh - UI.textHeight(sz)) / 2 + 0.5), sz, UI.CREAM)
    end
    if S.awaiting then
      if UI.mobile then
        UI.ctext("Tap a card to play   ·   Hold table to speed up", cx, 777, math.floor(14 + 4 * pf + 0.5), { 1, 1, 1, 0.45 })
      else
        local talk = S.n == 4 and "   ·   T talks" or ""
        UI.ctext("Click a card or press 1–3" .. talk .. "   ·   hold Space to speed up   ·   M " ..
          (Sfx.muted and "unmutes" or "mutes") .. " sound   ·   N music   ·   Q quips " ..
          (Portrait.quips and "off" or "on") .. "   ·   C tracker", 640, 776, 14, { 1, 1, 1, 0.45 })
      end
    end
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
    if UI.portrait then
      UI.text(t.text, 24, t.y - t.t * 18, 32, col, "center", 672, true)
    else
      UI.ctext(t.text, t.x, t.y - t.t * 18, math.floor(30 + 8 * pf + 0.5), col, true)
    end
  end

  S.menuButton:draw()
  if S.trackerButton then S.trackerButton:draw() end
  if canTalk() then
    S.talkButton:draw()
    if S.talkOpen then drawTalkMenu() end
  end

  if S.infoOpen then drawInfoModal() end
  if S.prompt then drawPrompt() end

  if S.paused then
    lg.setColor(0, 0, 0, 0.6)
    lg.rectangle("fill", UI.left, UI.top, UI.right - UI.left, UI.bottom - UI.top)
    local px, py, pw, ph = pausePanelRect()
    UI.panel(px, py, pw, ph, 0.92)
    UI.ctext("Paused", cx, py + 24, math.floor(40 + 10 * pf + 0.5), UI.GOLD, true)
    for _, b in ipairs(S.pauseButtons) do b:draw() end
  end
end

-- dev (--shots4): open the talk menu for a screenshot
function Play.devOpenTalk() if canTalk() then S.talkOpen = true end end

---------------------------------------------------------------- input
-- clicks are offered in priority order: pause menu, Menu button, prompt, talk, cards
function Play.mousepressed(x, y, b)
  local canDismiss = (love.timer.getTime() - (S.modalOpenedAt or 0)) > 0.15
  if S.paused then
    for _, btn in ipairs(S.pauseButtons) do if btn:mousepressed(x, y, b) then return end end
    if b == 1 and canDismiss then
      local px, py, pw, ph = pausePanelRect()
      if x < px or x > px + pw or y < py or y > py + ph then S.paused = false end
    end
    return
  end
  if S.infoOpen then
    if S.infoToggleBtn:mousepressed(x, y, b) then return end
    if S.infoCloseBtn:mousepressed(x, y, b) then return end
    if b == 1 and canDismiss then
      local ix, iy, iw, ih = infoModalRect()
      if x < ix or x > ix + iw or y < iy or y > iy + ih then S.infoOpen = false end
    end
    return
  end
  if S.menuButton:mousepressed(x, y, b) then return end
  if S.trackerButton and S.trackerButton:mousepressed(x, y, b) then return end
  if S.prompt then
    for _, btn in ipairs(S.promptButtons) do if btn:mousepressed(x, y, b) then return end end
    return
  end
  if canTalk() then
    if S.talkButton:mousepressed(x, y, b) then return end
    if S.talkOpen then
      local k = hoveredTalkRow(x, y)
      if k then chooseTalk(k) else S.talkOpen = false end
      return
    end
  end
  if b == 1 and UI.mobile and not UI.portrait then
    local px, py, pw, ph = infoPanelRect()
    if x >= px and x <= px + pw and y >= py and y <= py + ph then
      Options.toggleTracker()
      return
    end
  end
  if b == 1 and S.awaiting then
    local i = hoveredHandIndex(x, y)
    if i then S.choice = i end
  elseif b == 1 and S.trumpShown and not S.thinking and not S.paused and not S.prompt and not S.talkOpen then
    local i = hoveredHandIndex(x, y, true)
    if i then
      S.bufferedCard = S.game.hands[HUMAN][i]
      S.bufferedAt = love.timer.getTime()
    end
  end
end

function Play.touchpressed(id, x, y)
  S.hoverTouchId, S.hoverTouchX, S.hoverTouchY = id, x, y
  if not S.paused and not S.infoOpen and not S.prompt and not S.talkOpen and not S.awaiting then
    local px, py, pw, ph = infoPanelRect()
    local onInfo = UI.mobile and not UI.portrait and x >= px and x <= px + pw and y >= py and y <= py + ph
    local onTrackerBtn = S.trackerButton and S.trackerButton:contains(x, y)
    local onCard = S.trumpShown and not S.thinking and hoveredHandIndex(x, y, true) ~= nil
    if not S.menuButton:contains(x, y) and not onTrackerBtn and not onInfo and not onCard then
      S.fastTouchId = id
    end
  end
  Play.mousepressed(x, y, 1)
end

function Play.touchmoved(id, x, y)
  if S.hoverTouchId == id then
    S.hoverTouchX, S.hoverTouchY = x, y
  end
end

function Play.touchreleased(id)
  if S.fastTouchId == id then S.fastTouchId = nil end
  if S.hoverTouchId == id then
    S.hoverTouchId, S.hoverTouchX, S.hoverTouchY = nil, nil, nil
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
  if key == "escape" then
    S.paused = not S.paused
    if S.paused then S.modalOpenedAt = love.timer.getTime() end
    return
  end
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
