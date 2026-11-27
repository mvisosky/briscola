local C = require "src.cards"
local Game = require "src.game"
local AI = require "src.ai"

local passed, failed = 0, 0
local function check(cond, msg)
  if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. msg) end
end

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

local moveTime, moveCount, sampleCount = {}, {}, {}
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
  if opt.budget then AI.INSANE.budget = tonumber(opt.budget) end
  if opt.exact then AI.INSANE.exactDeck = tonumber(opt.exact) end
  if opt.policy then AI.INSANE.policy = opt.policy end
  if opt.infer then AI.INSANE.infer = opt.infer == "1" end
  if opt.eps then AI.INSANE.eps = tonumber(opt.eps) end
  if opt.samples then AI.INSANE.maxSamples = tonumber(opt.samples) end

  if opt.match then
    -- single matchup, e.g. --match=insane,hard --deals=10 --offset=0
    local a, b = opt.match:match("^(%w+),(%w+)$")
    tournament(a, b, tonumber(opt.deals or 10), tonumber(opt.offset or 0))
  else
    unitTests()
    solverTest()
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
