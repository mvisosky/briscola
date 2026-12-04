-- Computer players for 4-player Briscola with partners (seats 1 & 3 vs 2 & 4).
--
-- Every AI listens to the table talk (it is public), and talks to its own partner.
--   easy:   mostly random, chats at random
--   medium: team-aware rules (load points on partner's winning tricks, keep trumps,
--           follow partner's requests)
--   hard:   samples hidden hands consistent with everything seen and said, plays each
--           sample out with the medium rules, and solves the last three tricks exactly
--   insane: the same, but thinks for about a second per move (thousands of samples)
local C = require "src.cards"
local Talk = require "src.talk"

local AI4 = {}
local rand = love.math.random

-- card data as flat arrays for speed, and the team of each seat
local PTS, STR, SUIT = {}, {}, {}
for c = 1, 40 do PTS[c], STR[c], SUIT[c] = C.points(c), C.strength(c), C.suit(c) end
local TEAM = { 1, 2, 1, 2 }

-- the seat opposite: 1 <-> 3, 2 <-> 4
local function partnerOf(p) return (p + 1) % 4 + 1 end
AI4.partnerOf = partnerOf

-- cost of throwing a card away, and of leading it (lower = more willing)
local function discardCost(c, ts)
  local v = PTS[c] * 3 + STR[c] * 0.25
  if SUIT[c] == ts then v = v + 12 + STR[c] end
  return v
end

local function leadCost(c, ts)
  local v = PTS[c] * 2.5 + STR[c] * 0.3
  if SUIT[c] == ts then
    v = v + 14 + STR[c] * 1.5
  elseif C.rank(c) == 1 or C.rank(c) == 3 then
    v = v + 6 -- leading a carico invites a trump
  end
  return v
end

-- index of the card in `hand` with the lowest score f(card)
local function argmin(hand, f)
  local best, bi = math.huge, 1
  for i, c in ipairs(hand) do
    local v = f(c)
    if v < best then best, bi = v, i end
  end
  return bi
end

local function discardIdx(hand, ts) return argmin(hand, function(c) return discardCost(c, ts) end) end

-- Points onto a trick partner is winning: the richest plain card; never a trump
local function loadIdx(hand, ts)
  local bi, bv = nil, -1
  for i, c in ipairs(hand) do
    if SUIT[c] ~= ts then
      local v = PTS[c] * 10 - STR[c]
      if PTS[c] > 0 and v > bv then bi, bv = i, v end
    end
  end
  return bi or discardIdx(hand, ts)
end

-- Cards p can't see and that could still be played against them: not in p's hand,
-- not played, not the face-up briscola under the pile, and not known to be held by
-- p's partner (announced, or the face-up briscola they drew).
local function threats(g, p)
  local gone = {}
  for _, c in ipairs(g.hands[p]) do gone[c] = true end
  for _, c in ipairs(g.played) do gone[c] = true end
  if #g.deck > 0 then gone[g.trumpCard] = true end
  local mate = partnerOf(p)
  if g.talk then
    for _, t in ipairs(g.talk) do
      if t.p == mate and (t.kind == "ace" or t.kind == "three") then
        gone[C.id(g.trumpSuit, t.kind == "ace" and 1 or 3)] = true
      end
    end
  end
  if #g.deck == 0 and g.history then
    for _, e in ipairs(g.history) do
      if e.t == "d" and e.c == g.trumpCard and e.p == mate then gone[e.c] = true end
    end
  end
  return gone
end

-- Can no card still out there beat c (as the current best card of a trick)?
local function holds(c, g, p, gone)
  gone = gone or threats(g, p)
  local ts = g.trumpSuit
  for x = 1, 40 do
    if not gone[x] and x ~= c and C.beats(x, c, ts) then return false end
  end
  return true
end
AI4.holds = holds

-- Partner's request ("load" / "low") during the current trick, if any
local function partnerRequest(g, p)
  if not g.talk then return nil end
  local mate = partnerOf(p)
  for k = #g.talk, 1, -1 do
    local t = g.talk[k]
    if t.trick ~= g.trickNo then return nil end
    if t.p == mate and (t.kind == "load" or t.kind == "low") then return t.kind end
  end
  return nil
end
AI4.partnerRequest = partnerRequest

---------------------------------------------------------------- medium
-- Team-aware rules: help the partner when their side is winning the trick, otherwise
-- decide whether it is worth taking.
function AI4.medium(g, p)
  local hand = g.hands[p]
  if #hand == 1 then return 1 end
  local ts = g.trumpSuit
  local n = #g.table
  if n == 0 then
    return argmin(hand, function(c) return leadCost(c, ts) end)
  end
  local bestP, bestC = g:trickWinner()
  local trickPts = g:trickPoints()
  -- last to play: whatever wins now wins the trick
  local last = (n == 3)
  local req = partnerRequest(g, p)
  local lateGame = #g.deck <= 4
  local discard = discardIdx(hand, ts)

  if TEAM[bestP] == TEAM[p] then
    -- partner has it: add points if it will stand, otherwise throw something cheap
    if req == "low" then return discard end
    if last or req == "load" or holds(bestC, g, p) then return loadIdx(hand, ts) end
    return discard
  end

  -- the other team is winning
  local gone = (not last) and threats(g, p) or nil
  local bestSame, bestSamePts = nil, -1
  for i, c in ipairs(hand) do
    if SUIT[c] ~= ts and C.beats(c, bestC, ts) then
      -- not last: only risk a big card when nothing can come over it
      local ok = last or PTS[c] <= 4 or holds(c, g, p, gone)
      if ok and PTS[c] > bestSamePts then bestSame, bestSamePts = i, PTS[c] end
    end
  end
  if bestSame and (last or trickPts + bestSamePts >= 2) then return bestSame end

  -- otherwise look for the cheapest trump that would take the trick
  local cheapTrump, cheapTrumpCost = nil, math.huge
  for i, c in ipairs(hand) do
    if SUIT[c] == ts and C.beats(c, bestC, ts) then
      local cost = STR[c] + PTS[c] * 0.5
      if (C.rank(c) == 1 or C.rank(c) == 3) and trickPts < 10 and not lateGame then cost = cost + 30 end
      if cost < cheapTrumpCost then cheapTrump, cheapTrumpCost = i, cost end
    end
  end
  local discardPts = PTS[hand[discard]]
  if cheapTrump then
    local tc = hand[cheapTrump]
    local bigTrump = C.rank(tc) == 1 or C.rank(tc) == 3
    if trickPts >= 10 then return cheapTrump end
    if trickPts >= 3 and (not bigTrump or lateGame) then return cheapTrump end
    if last and discardPts >= 4 and not bigTrump then return cheapTrump end
    if SUIT[hand[discard]] == ts and not bigTrump then return cheapTrump end
  end
  if bestSame then return bestSame end
  return discard
end

---------------------------------------------------------------- easy
-- plays the Medium move about a third of the time, a random card otherwise
function AI4.easy(g, p)
  if rand() < 0.35 then return AI4.medium(g, p) end
  return rand(#g.hands[p])
end

---------------------------------------------------------------- exact endgame solver
-- Once the deck is empty and every hand is known, search the remaining tricks exactly
-- (at most 12 cards). In-place make/unmake; TC/TP hold the cards played, by ply.
local SH = { {}, {}, {}, {} }
local TC, TP = {}, {}
local STS, STEAM

-- Alpha-beta over the remaining tricks. `ply` counts cards played so far in TC/TP and
-- `tn` is how many are on the table; `out`, at the root, receives every move's value.
local function search(turn, ply, tn, alpha, beta, out)
  local hand = SH[turn]
  local n = #hand
  if n == 0 then return 0 end
  local maximizing = (TEAM[turn] == STEAM)
  local best = maximizing and -1000 or 1000
  for i = 1, n do
    local c = hand[i]
    local last = hand[n]
    hand[i] = last; hand[n] = nil
    TC[ply + 1], TP[ply + 1] = c, turn
    local v
    -- trick still open: pass to the next seat
    if tn < 3 then
      v = search(turn % 4 + 1, ply + 1, tn + 1, alpha, beta)
    else
      -- fourth card: find the winner, score the trick and let the winner lead
      local s = ply - 2
      local bc, bw = TC[s], TP[s]
      local pts = PTS[bc]
      for k = s + 1, ply + 1 do
        local x = TC[k]
        pts = pts + PTS[x]
        if SUIT[x] == SUIT[bc] then
          if STR[x] > STR[bc] then bc, bw = x, TP[k] end
        elseif SUIT[x] == STS then
          bc, bw = x, TP[k]
        end
      end
      local gain = (TEAM[bw] == STEAM) and pts or -pts
      v = gain + search(bw, ply + 1, 0, alpha - gain, beta - gain)
    end
    hand[n] = last; hand[i] = c
    if out then
      out[i] = v
    elseif maximizing then
      if v > best then best = v end
      if best > alpha then alpha = best end
      if alpha >= beta then break end
    else
      if v < best then best = v end
      if best < beta then beta = best end
      if alpha >= beta then break end
    end
  end
  return best
end

-- Copy a world into the solver state for `team`; returns the number of cards on the table.
local function loadSolver(w, team)
  assert(#w.deck == 0, "solver needs an empty deck")
  for p = 1, 4 do
    local h, src = SH[p], w.hands[p]
    for i = #h, 1, -1 do h[i] = nil end
    for i = 1, #src do h[i] = src[i] end
  end
  STS, STEAM = w.trumpSuit, team
  for k, e in ipairs(w.table) do TC[k], TP[k] = e.c, e.p end
  return #w.table
end

-- exact final value (team - other team) of a fully known world with an empty deck
function AI4.solve(w, team)
  local tn = loadSolver(w, team)
  return w.scores[team] - w.scores[3 - team] + search(w.turn, tn, tn, -1000, 1000)
end

-- exact final value of each move for the player to move
function AI4.solveRoot(w)
  local team = TEAM[w.turn]
  local tn = loadSolver(w, team)
  local out = {}
  search(w.turn, tn, tn, -1000, 1000, out)
  local base = w.scores[team] - w.scores[3 - team]
  for i = 1, #out do out[i] = out[i] + base end
  return out
end

---------------------------------------------------------------- sampling hidden hands
-- What p can deduce about the others' hands from the public record:
--   fixed:  cards whose holder is known (announced Asso/Tre of trumps, the drawn briscola)
--   counts: other claims, checked against the hand they were made from
local function constraints(g, me)
  local ts = g.trumpSuit
  local played = {}
  for _, c in ipairs(g.played) do played[c] = true end
  local cons = { fixed = {}, counts = {} }
  local hist = g.history or {}
  if #g.deck == 0 and not played[g.trumpCard] then
    for _, e in ipairs(hist) do
      if e.t == "d" and e.c == g.trumpCard and e.p ~= me then cons.fixed[e.c] = e.p end
    end
  end
  for _, t in ipairs(g.talk or {}) do
    if t.p ~= me then
      if t.kind == "ace" or t.kind == "three" then
        local card = C.id(ts, t.kind == "ace" and 1 or 3)
        if not played[card] then cons.fixed[card] = t.p end
      elseif Talk.CLAIM[t.kind] then
        -- the hand it was said about = what they hold now, plus what they played
        -- since, minus the D cards they have drawn since
        local P, D = {}, 0
        for k = t.h + 1, #hist do
          local e = hist[k]
          if e.p == t.p then
            if e.t == "p" then P[#P + 1] = e.c else D = D + 1 end
          end
        end
        cons.counts[#cons.counts + 1] = { p = t.p, kind = t.kind, P = P, D = D }
      end
    end
  end
  return cons
end
AI4.constraints = constraints

-- number of cards in `list` matching predicate f
local function countIf(list, f, ts)
  local n = 0
  for _, c in ipairs(list) do if f(c, ts) then n = n + 1 end end
  return n
end
local function isTrump(c, ts) return SUIT[c] == ts end

-- Does a sampled world agree with every claim made at the table?
local function consistent(w, cons)
  local ts = w.trumpSuit
  for _, k in ipairs(cons.counts) do
    local h = w.hands[k.p]
    if k.kind == "trumps" then
      if countIf(h, isTrump, ts) + countIf(k.P, isTrump, ts) < 1 then return false end
    elseif k.kind == "none" then
      if countIf(h, isTrump, ts) > k.D then return false end
    elseif k.kind == "carico" then
      if countIf(h, Talk.isCarico, ts) + countIf(k.P, Talk.isCarico, ts) < 1 then return false end
    end
  end
  return true
end

-- A full-information world consistent with what seat `me` knows and has heard.
function AI4.determinize(g, me, cons)
  cons = cons or constraints(g, me)
  -- cards that are already accounted for and must not be dealt at random
  local known = {}
  for _, c in ipairs(g.hands[me]) do known[c] = true end
  for _, c in ipairs(g.played) do known[c] = true end
  local deckN = #g.deck
  if deckN > 0 then known[g.trumpCard] = true end
  local fixedBy = { {}, {}, {}, {} }
  for c, s in pairs(cons.fixed) do
    if not known[c] then
      known[c] = true
      fixedBy[s][#fixedBy[s] + 1] = c
    end
  end
  local pool = {}
  for c = 1, 40 do if not known[c] then pool[#pool + 1] = c end end
  local w
  -- rejection sampling: redeal until the claims fit (at most 40 tries)
  for _ = 1, 40 do
    C.shuffle(pool, rand)
    w = g:clone()
    local k = 1
    for s = 1, 4 do
      if s ~= me then
        local h, fx = w.hands[s], fixedBy[s]
        for i = 1, #h do
          if i <= #fx then h[i] = fx[i] else h[i] = pool[k]; k = k + 1 end
        end
      end
    end
    if deckN > 0 then
      w.deck[1] = g.trumpCard
      for i = 2, deckN do w.deck[i] = pool[k]; k = k + 1 end
    end
    assert(k == #pool + 1, "determinization mismatch")
    if consistent(w, cons) then return w end
  end
  return w -- rare: no consistent sample found quickly; use the last one
end

---------------------------------------------------------------- hard / insane
-- Finish a sampled world with Medium players, solving exactly once the deck runs out.
local function playout(w, team)
  while true do
    if w:isOver() then return w.scores[team] - w.scores[3 - team] end
    if #w.deck == 0 then return AI4.solve(w, team) end
    local p = w.turn
    w:play(p, AI4.medium(w, p))
    if #w.table == 4 then w:resolve(); w:drawPhase() end
  end
end

-- Hard uses a fixed number of samples, Insane a thinking-time budget in seconds
AI4.HARD = { samples = 150 }
AI4.INSANE = { budget = 0.9 }

-- Monte Carlo player: totals each move's value for its team over many sampled worlds.
-- `yieldFn`, if given, is called regularly so a coroutine can spread the work over frames.
function AI4.sample(g, p, yieldFn, opts)
  local hand = g.hands[p]
  if #hand == 1 then return 1 end
  local team = TEAM[p]
  local cons = constraints(g, p)
  local totals = {}
  for i = 1, #hand do totals[i] = 0 end
  local getTime = love.timer.getTime
  local start = getTime()
  local spent, slice = 0, start
  local samples = 0
  local maxSamples = opts.samples or opts.maxSamples or math.huge
  local function elapsed()
    if yieldFn then return getTime() - start end
    return spent + (getTime() - slice)
  end
  repeat
    local world = AI4.determinize(g, p, cons)
    if #g.deck == 0 then
      local vals = AI4.solveRoot(world)
      for i = 1, #hand do totals[i] = totals[i] + vals[i] end
    else
      for i = 1, #hand do
        local w = world:clone()
        w:play(p, i)
        if #w.table == 4 then w:resolve(); w:drawPhase() end
        totals[i] = totals[i] + playout(w, team)
      end
    end
    samples = samples + 1
    local now = getTime()
    if yieldFn and now - slice > 0.010 then -- keep frames smooth
      spent = spent + (now - slice)
      yieldFn()
      slice = getTime()
    end
  until samples >= maxSamples or (opts.budget and elapsed() >= opts.budget)
  AI4.lastSamples = samples
  local best, bi = -math.huge, 1
  for i = 1, #hand do
    if totals[i] > best then best, bi = totals[i], i end
  end
  return bi
end

---------------------------------------------------------------- choosing & talking
-- Entry point for 2 vs 2: returns the hand index to play at the given difficulty.
function AI4.choose(g, p, level, yieldFn)
  local hand = g.hands[p]
  if #hand == 1 then return 1 end
  -- a good partner does what they're asked
  if level ~= "easy" and #g.table > 0 then
    local req = partnerRequest(g, p)
    if req == "low" then return discardIdx(hand, g.trumpSuit) end
    if req == "load" and TEAM[g:trickWinner()] == TEAM[p] then return loadIdx(hand, g.trumpSuit) end
  end
  if level == "easy" then return AI4.easy(g, p) end
  if level == "medium" then return AI4.medium(g, p) end
  if level == "insane" then return AI4.sample(g, p, yieldFn, AI4.INSANE) end
  return AI4.sample(g, p, yieldFn, AI4.HARD)
end

-- has seat p said `kind` within the last `tricks` tricks?
local function saidRecently(g, p, kind, tricks)
  for k = #g.talk, 1, -1 do
    local t = g.talk[k]
    if g.trickNo - t.trick >= tricks then return false end
    if t.p == p and t.kind == kind then return true end
  end
  return false
end

-- What (if anything) seat p says before playing hand[idx]. Returns a talk kind or nil.
function AI4.speak(g, p, idx, level)
  if g:spokeThisTrick(p) then return nil end
  local hand = g.hands[p]
  local c = hand[idx]
  local ts = g.trumpSuit
  local n = #g.table
  -- the speaker plays hand[idx] straight after talking, so a claim must be true of the
  -- whole hand (nothing played contradicts it) and of the cards kept (it is still true
  -- when partner acts on it)
  local kept = {}
  for k, x in ipairs(hand) do if k ~= idx then kept[#kept + 1] = x end end
  local function claimable(kind)
    if not Talk.allowed(g, p, kind) then return false end
    if Talk.CLAIM[kind] and not Talk.isTrue(kind, kept, ts) then return false end
    return true
  end

  -- Easy only blurts out the occasional true claim
  if level == "easy" then
    if rand() < 0.2 then
      local opts = {}
      for _, k in ipairs(Talk.KINDS) do
        if Talk.CLAIM[k] and claimable(k) then opts[#opts + 1] = k end
      end
      if #opts > 0 then return opts[rand(#opts)] end
    end
    return nil
  end

  -- partner still to play in this trick: tell them whether to load it
  if n <= 1 and #hand > 0 then
    local winsNow = (n == 0) or C.beats(c, select(2, g:trickWinner()), ts)
    if winsNow and holds(c, g, p) then return "load" end
    if n == 0 and PTS[c] == 0 and rand() < 0.35 then return "low" end
  end
  -- announce the top trumps once, while it still helps
  for _, k in ipairs({ "ace", "three" }) do
    if #g.deck > 0 and claimable(k) then return k end
  end
  -- now and then, tell partner about trumps and carichi
  if #g.deck > 0 and rand() < 0.2 then
    local opts = {}
    for _, k in ipairs({ "trumps", "none", "carico" }) do
      if claimable(k) and not saidRecently(g, p, k, 4) then opts[#opts + 1] = k end
    end
    if #opts > 0 then return opts[rand(#opts)] end
  end
  return nil
end

return AI4
