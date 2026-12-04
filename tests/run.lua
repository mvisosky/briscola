-- Headless test suite and AI tournament runner (lovec . --test).
-- Returns a function that takes the command-line arguments and returns the exit code.
local C = require "src.cards"
local Game = require "src.game"
local AI = require "src.ai"
local AI4 = require "src.ai4"
local Talk = require "src.talk"
local Tracker = require "src.tracker"
local Match = require "src.match"

local passed, failed = 0, 0
-- count a pass or failure, printing the message on failure
local function check(cond, msg)
  if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. msg) end
end

-- 1 vs 1 rules, card tracker, match play and determinization
local function unitTests()
  -- deck
  local d = C.newDeck()
  local seen, total = {}, 0
  for _, c in ipairs(d) do seen[c] = true; total = total + C.points(c) end
  local n = 0 for _ in pairs(seen) do n = n + 1 end
  check(#d == 40 and n == 40, "deck has 40 unique cards")
  check(total == 120, "deck totals 120 points (got " .. total .. ")")

  -- beats
  local trump = 4 -- Bastoni
  check(C.beats(C.id(1, 1), C.id(1, 3), trump), "Asso beats 3 same suit")
  check(C.beats(C.id(1, 3), C.id(1, 10), trump), "3 beats Re")
  check(C.beats(C.id(1, 10), C.id(1, 9), trump), "Re beats Cavallo")
  check(C.beats(C.id(1, 9), C.id(1, 8), trump), "Cavallo beats Fante")
  check(C.beats(C.id(1, 8), C.id(1, 7), trump), "Fante beats 7")
  check(C.beats(C.id(1, 4), C.id(1, 2), trump), "4 beats 2")
  check(not C.beats(C.id(1, 2), C.id(1, 4), trump), "2 loses to 4")
  check(not C.beats(C.id(2, 1), C.id(1, 2), trump), "off-suit Asso loses to led 2")
  check(C.beats(C.id(4, 2), C.id(1, 1), trump), "2 of trump beats led Asso")
  check(not C.beats(C.id(1, 1), C.id(4, 2), trump), "Asso doesn't beat led trump 2")

  -- full random games: invariants
  for seed = 1, 200 do
    local g = Game.new(seed, (seed % 2) + 1)
    check(#g.hands[1] == 3 and #g.hands[2] == 3 and #g.deck == 34, "initial deal")
    check(g.deck[1] == g.trumpCard, "trump at bottom of pile")
    local tricks, lastDrawOk = 0, true
    while not g:isOver() do
      local p = g.turn
      g:play(p, love.math.random(#g.hands[p]))
      if #g.table == 2 then
        local w = g:resolve()
        local draws = g:drawPhase()
        tricks = tricks + 1
        if #draws == 2 then
          if draws[1].p ~= w then lastDrawOk = false end
          if #g.deck == 0 and draws[2].c ~= g.trumpCard then lastDrawOk = false end
        end
      end
    end
    check(tricks == 20, "20 tricks per game")
    check(lastDrawOk, "winner draws first; trick loser draws the trump last")
    check(g.scores[1] + g.scores[2] == 120, "scores sum to 120")
    check(#g.captured[1] + #g.captured[2] == 40, "all cards captured")
  end

  -- card tracker: statuses, points still out and briscole unseen stay consistent through a game
  for seed = 1, 30 do
    local n = (seed % 2 == 0) and 4 or 2
    local g = Game.new(seed, 1, n)
    local ok = true
    local function verify()
      local s = Tracker.summary(g, 1)
      local pts, outN, trumps = 0, 0, 0
      for c = 1, 40 do
        local st = s.status[c]
        if st == "out" then
          pts = pts + C.points(c); outN = outN + 1
          if C.suit(c) == g.trumpSuit then trumps = trumps + 1 end
        end
      end
      -- what is out = everything not seen: the deck plus the other players' hands
      local hidden = #g.deck
      for p = 2, n do hidden = hidden + #g.hands[p] end
      if outN ~= hidden or pts ~= s.points or trumps ~= s.trumps then ok = false end
      for _, c in ipairs(g.hands[1]) do if s.status[c] ~= "hand" then ok = false end end
      for _, c in ipairs(g.played) do if s.status[c] ~= "played" then ok = false end end
      local low = 0
      for suit = 1, 4 do low = low + s.low[suit] end
      local lowOut = 0
      for c = 1, 40 do if s.status[c] == "out" and C.points(c) == 0 then lowOut = lowOut + 1 end end
      if low ~= lowOut then ok = false end
    end
    verify()
    while not g:isOver() do
      local p = g.turn
      g:play(p, love.math.random(#g.hands[p]))
      verify()
      if #g.table == n then g:resolve(); g:drawPhase(); verify() end
    end
    local s = Tracker.summary(g, 1)
    check(ok and s.points == 0 and s.trumps == 0, "tracker stays consistent through a game (seed " .. seed .. ")")
  end
  local g0 = Game.new(7, 1)
  local s0 = Tracker.summary(g0, 1)
  local handPts = 0
  for _, c in ipairs(g0.hands[1]) do handPts = handPts + C.points(c) end
  check(s0.points == 120 - handPts, "at the deal, everything but your hand is still out")

  -- match play
  check(Match.new(1) == nil and Match.new(nil) == nil, "a single game is not a match")
  local m = Match.new(3)
  check(m.need == 2 and Match.gameNo(m) == 1 and Match.winner(m) == nil, "best of 3 needs 2 wins")
  Match.record(m, 1); Match.record(m, 0)
  check(Match.winner(m) == nil and Match.gameNo(m) == 3, "a draw counts for neither side")
  Match.record(m, 2)
  check(Match.winner(m) == nil, "1-1 is not decided")
  Match.record(m, 2)
  check(Match.winner(m) == 2 and m.wins[1] == 1 and m.wins[2] == 2, "2-1 decides the match")
  local m5 = Match.new(5)
  for _ = 1, 2 do Match.record(m5, 1) end
  check(Match.winner(m5) == nil, "best of 5: 2 wins is not enough")
  Match.record(m5, 1)
  check(Match.winner(m5) == 1, "best of 5: 3 wins decides it")
  check(Match.label(1) == "Single game" and Match.label(3) == "Best of 3", "match labels")

  -- determinization consistency
  local g = Game.new(42, 2)
  g:play(g.turn, 1)
  local w = AI.determinize(g, g.turn)
  local all = {}
  for _, c in ipairs(w.deck) do all[#all + 1] = c end
  for p = 1, 2 do for _, c in ipairs(w.hands[p]) do all[#all + 1] = c end end
  for _, c in ipairs(w.played) do all[#all + 1] = c end
  local s2 = {}
  for _, c in ipairs(all) do s2[c] = true end
  local n2 = 0 for _ in pairs(s2) do n2 = n2 + 1 end
  check(#all == 40 and n2 == 40, "determinized world has all 40 cards exactly once")
end

---------------------------------------------------------------- 4 players
-- clone-based reference minimax for 4 players (team values), to check the fast solver
local function minimax4(g, team)
  if g:isOver() then return g.scores[team] - g.scores[3 - team] end
  local p = g.turn
  local maximizing = g:team(p) == team
  local best = maximizing and -math.huge or math.huge
  for i = 1, #g.hands[p] do
    local g2 = g:clone()
    g2:play(p, i)
    if #g2.table == 4 then g2:resolve(); g2:drawPhase() end
    local v = minimax4(g2, team)
    if maximizing then best = math.max(best, v) else best = math.min(best, v) end
  end
  return best
end

-- 2 vs 2 rules, the endgame solver, table talk and the 4-player AI
local function fourPlayerTests()
  for seed = 1, 200 do
    local g = Game.new(seed, (seed % 4) + 1, 4)
    local ok = #g.deck == 28
    for p = 1, 4 do ok = ok and #g.hands[p] == 3 end
    check(ok, "4p initial deal: 3 each, 28 in the pile")
    check(g.turn == g.dealer % 4 + 1, "4p: player after the dealer leads")
    local tricks, drawOk, orderOk = 0, true, true
    while not g:isOver() do
      local p = g.turn
      local before = #g.table
      g:play(p, love.math.random(#g.hands[p]))
      if before > 0 and g.table[before].p % 4 + 1 ~= p then orderOk = false end
      if #g.table == 4 then
        local w = g:resolve()
        local draws = g:drawPhase()
        tricks = tricks + 1
        if #draws == 4 then
          if draws[1].p ~= w then drawOk = false end
          if #g.deck == 0 and draws[4].c ~= g.trumpCard then drawOk = false end
        end
      end
    end
    check(orderOk, "4p: play passes to the next seat")
    check(tricks == 10, "4p: 10 tricks per game")
    check(drawOk, "4p: winner draws first; the last drawer takes the face-up briscola")
    check(g.scores[1] + g.scores[2] == 120, "4p: team scores sum to 120")
    check(#g.captured[1] + #g.captured[2] == 40, "4p: all cards captured")
  end

  -- trick winner across four cards
  local g = Game.new(7, 4, 4)
  g.trumpSuit = 4
  g.table = { { p = 1, c = C.id(1, 2) }, { p = 2, c = C.id(1, 1) }, { p = 3, c = C.id(4, 2) }, { p = 4, c = C.id(1, 3) } }
  check(g:trickWinner() == 3, "4p: lone low trump wins the trick")
  g.table[3].c = C.id(2, 1)
  check(g:trickWinner() == 2, "4p: highest of the led suit wins without trumps")

  -- fast endgame solver agrees with plain minimax
  for seed = 1, 60 do
    local g2 = Game.new(2000 + seed, 1, 4)
    while #g2.deck > 0 do
      local p = g2.turn
      g2:play(p, love.math.random(#g2.hands[p]))
      if #g2.table == 4 then g2:resolve(); g2:drawPhase() end
    end
    for _ = 1, seed % 4 do g2:play(g2.turn, 1) end -- sometimes start mid-trick
    local team = g2:team(g2.turn)
    local v1 = minimax4(g2:clone(), team)
    local v2 = AI4.solve(g2:clone(), team)
    local roots = AI4.solveRoot(g2:clone())
    local vmax = -math.huge
    for _, v in ipairs(roots) do vmax = math.max(vmax, v) end
    check(v1 == v2 and v1 == vmax, "4p solver matches minimax (seed " .. seed .. ": " .. v1 .. " vs " .. v2 .. " / " .. vmax .. ")")
  end

  -- talk: claims are truthful, and sampled worlds respect what was said
  local g3 = Game.new(99, 4, 4)
  local ts = g3.trumpSuit
  local ace = C.id(ts, 1)
  local function holderOf(c)
    for p = 1, 4 do for i, x in ipairs(g3.hands[p]) do if x == c then return p, i end end end
    for i, x in ipairs(g3.deck) do if x == c then return 0, i end end
  end
  if ace ~= g3.trumpCard then
    -- give seat 2 the trump ace, swapping with whoever holds it
    local hp, hi = holderOf(ace)
    local mine = g3.hands[2][1]
    if hp == 0 then g3.deck[hi] = mine else g3.hands[hp][hi] = mine end
    g3.hands[2][1] = ace
    check(Talk.isTrue("ace", g3.hands[2], ts), "talk: seat holding the trump ace may claim it")
    check(not Talk.isTrue("ace", g3.hands[3], ts), "talk: others may not")
    g3:say(2, "ace")
    local okAll = true
    for _ = 1, 50 do
      local w = AI4.determinize(g3, 1)
      local found = false
      for _, x in ipairs(w.hands[2]) do if x == ace then found = true end end
      if not found then okAll = false end
    end
    check(okAll, "talk: sampled worlds put the announced ace in the speaker's hand")
    check(not Talk.allowed(g3, 2, "ace"), "talk: one statement per trick, no repeat announcements")
  end
  -- "no trumps" claims are respected while the hand is unchanged
  local g4 = Game.new(123, 4, 4)
  local ts4 = g4.trumpSuit
  for p = 2, 4 do
    if Talk.isTrue("none", g4.hands[p], ts4) then
      g4:say(p, "none")
      local okNone = true
      for _ = 1, 30 do
        local w = AI4.determinize(g4, 1)
        for _, x in ipairs(w.hands[p]) do if C.suit(x) == ts4 then okNone = false end end
      end
      check(okNone, "talk: 'no briscole' claim respected in sampled worlds")
      break
    end
  end

  -- what a computer player says about its hand is still true of the cards it keeps
  -- (it speaks just before playing, so the card it plays must not be what makes it true)
  local claims, stale = 0, 0
  for seed = 1, 150 do
    local gc = Game.new(7000 + seed, (seed % 4) + 1, 4)
    local lvl = ({ "easy", "medium", "hard" })[seed % 3 + 1]
    while not gc:isOver() do
      local p = gc.turn
      local i = AI4.choose(gc:clone(true), p, lvl == "hard" and "medium" or lvl)
      local kind = AI4.speak(gc, p, i, lvl)
      if kind then gc:say(p, kind) end
      gc:play(p, i)
      if kind and Talk.CLAIM[kind] then
        claims = claims + 1
        if not Talk.isTrue(kind, gc.hands[p], gc.trumpSuit) then stale = stale + 1 end
      end
      if #gc.table == 4 then gc:resolve(); gc:drawPhase() end
    end
  end
  check(claims > 50 and stale == 0, "talk: claims stay true after the speaker plays (" .. stale .. " of " .. claims .. " were not)")

  -- every level returns a legal move mid-game
  for _, lvl in ipairs({ "easy", "medium", "hard" }) do
    local g5 = Game.new(555, 4, 4)
    for _ = 1, 6 do g5:play(g5.turn, 1); if #g5.table == 4 then g5:resolve(); g5:drawPhase() end end
    local p = g5.turn
    local i = AI4.choose(g5:clone(true), p, lvl)
    check(type(i) == "number" and i >= 1 and i <= #g5.hands[p], "4p " .. lvl .. " returns a legal move")
  end
end

-- timing statistics per AI level, printed at the end of the run
local moveTime, moveCount, sampleCount = {}, {}, {}
-- play one headless 1 vs 1 game between two levels; returns the result and scores
local function playMatch(l1, l2, seed)
  local g = Game.new(seed, (seed % 2) + 1)
  local levels = { l1, l2 }
  while not g:isOver() do
    local p = g.turn
    local lvl = levels[p]
    local t0 = love.timer.getTime()
    AI.lastSamples = nil
    local i = AI.choose(g:clone(true), p, lvl)
    moveTime[lvl] = (moveTime[lvl] or 0) + (love.timer.getTime() - t0)
    moveCount[lvl] = (moveCount[lvl] or 0) + 1
    if AI.lastSamples then sampleCount[lvl] = (sampleCount[lvl] or 0) + AI.lastSamples end
    g:play(p, i)
    if #g.table == 2 then g:resolve(); g:drawPhase() end
  end
  return g:result(), g.scores
end

-- Duplicate format: every deal is played twice with seats swapped, so luck of the deal cancels.
local function tournament(a, b, deals, offset)
  local wa, wb, dr, diff = 0, 0, 0, 0
  for s = offset + 1, offset + deals do
    for swap = 0, 1 do
      local r, sc
      if swap == 0 then
        r, sc = playMatch(a, b, s)
        diff = diff + sc[1] - sc[2]
      else
        r, sc = playMatch(b, a, s)
        if r ~= 0 then r = 3 - r end
        diff = diff + sc[2] - sc[1]
      end
      if r == 1 then wa = wa + 1 elseif r == 2 then wb = wb + 1 else dr = dr + 1 end
    end
  end
  local n = deals * 2
  print(string.format("%-7s vs %-7s  %3d-%3d-%2d  win%% %5.1f  avg diff %+.1f",
    a, b, wa, wb, dr, 100 * wa / n, diff / n))
  -- machine-readable line for aggregating parallel runs
  print(string.format("RESULT %s %s %d %d %d %d", a, b, wa, wb, dr, diff))
end

-- 4 players: team A (seats 1 & 3) vs team B (seats 2 & 4); each deal played twice, teams swapped
local function playMatch4(la, lb, seed)
  local g = Game.new(seed, (seed % 4) + 1, 4)
  local levels = { la, lb, la, lb }
  while not g:isOver() do
    local p = g.turn
    local lvl = levels[p]
    local t0 = love.timer.getTime()
    local i = AI4.choose(g:clone(true), p, lvl)
    local key = lvl .. "(4p)"
    moveTime[key] = (moveTime[key] or 0) + (love.timer.getTime() - t0)
    moveCount[key] = (moveCount[key] or 0) + 1
    local kind = AI4.speak(g, p, i, lvl)
    if kind then g:say(p, kind) end
    g:play(p, i)
    if #g.table == 4 then g:resolve(); g:drawPhase() end
  end
  return g:result(), g.scores
end

-- the 4-player version of tournament()
local function tournament4(a, b, deals, offset)
  local wa, wb, dr, diff = 0, 0, 0, 0
  for s = offset + 1, offset + deals do
    for swap = 0, 1 do
      local r, sc
      if swap == 0 then
        r, sc = playMatch4(a, b, s)
        diff = diff + sc[1] - sc[2]
      else
        r, sc = playMatch4(b, a, s)
        if r ~= 0 then r = 3 - r end
        diff = diff + sc[2] - sc[1]
      end
      if r == 1 then wa = wa + 1 elseif r == 2 then wb = wb + 1 else dr = dr + 1 end
    end
  end
  local n = deals * 2
  print(string.format("4p %-7s vs %-7s  %3d-%3d-%2d  win%% %5.1f  avg diff %+.1f",
    a, b, wa, wb, dr, 100 * wa / n, diff / n))
end

-- 1 vs 1 endgame solver check
local function solverTest()
  -- fast in-place solver must agree with the clone-based minimax on random endgames
  for seed = 1, 150 do
    local g = Game.new(1000 + seed, 1)
    while #g.deck > 0 do
      local p = g.turn
      g:play(p, love.math.random(#g.hands[p]))
      if #g.table == 2 then g:resolve(); g:drawPhase() end
    end
    if seed % 2 == 0 then g:play(g.turn, 1) end -- sometimes start mid-trick
    local me = g.turn
    local v1 = AI.minimax(g:clone(), me, -math.huge, math.huge)
    local v2 = AI.solve(g:clone(), me)
    check(v1 == v2, "fast solver matches minimax (seed " .. seed .. ": " .. tostring(v1) .. " vs " .. tostring(v2) .. ")")
  end
end

return function(args)
  love.math.setRandomSeed(12345)
  local opt = {}
  for _, a in ipairs(args) do
    local k, v = a:match("^%-%-(%w+)=(.+)$")
    if k then opt[k] = v end
  end
  if opt.seed then love.math.setRandomSeed(tonumber(opt.seed)) end
  -- Insane tuning overrides
  if opt.budget then AI.INSANE.budget = tonumber(opt.budget); AI4.INSANE.budget = tonumber(opt.budget) end
  if opt.exact then AI.INSANE.exactDeck = tonumber(opt.exact) end
  if opt.policy then AI.INSANE.policy = opt.policy end
  if opt.infer then AI.INSANE.infer = opt.infer == "1" end
  if opt.eps then AI.INSANE.eps = tonumber(opt.eps) end
  if opt.samples then AI.INSANE.maxSamples = tonumber(opt.samples) end

  if opt.match then
    -- single matchup, e.g. --match=insane,hard --deals=10 --offset=0
    local a, b = opt.match:match("^(%w+),(%w+)$")
    tournament(a, b, tonumber(opt.deals or 10), tonumber(opt.offset or 0))
  elseif opt.match4 then
    -- 4-player team matchup, e.g. --match4=hard,medium --deals=10
    local a, b = opt.match4:match("^(%w+),(%w+)$")
    tournament4(a, b, tonumber(opt.deals or 10), tonumber(opt.offset or 0))
  else
    unitTests()
    solverTest()
    fourPlayerTests()
    print(string.format("Unit tests: %d passed, %d failed", passed, failed))
    local deals = tonumber(opt.games or 100) / 2
    if deals > 0 then
      tournament("medium", "easy", deals, 0)
      tournament("hard", "easy", deals, 0)
      tournament("hard", "medium", deals, 0)
    end
  end
  for lvl, t in pairs(moveTime) do
    local extra = sampleCount[lvl] and string.format(", %.0f worlds/move", sampleCount[lvl] / moveCount[lvl]) or ""
    print(string.format("TIME %s %.1f ms/move%s", lvl, 1000 * t / moveCount[lvl], extra))
  end
  return failed == 0 and 0 or 1
end
