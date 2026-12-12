-- Computer opponents for 1 vs 1: easy, medium, hard and insane
-- Every AI takes (game, seat) and returns the index in that seat's hand of the card to play.
local C = require "src.cards"

local AI = {}
local rand = love.math.random

-- is card c of the briscola suit in game g?
local function isTrump(c, g) return C.suit(c) == g.trumpSuit end

-- Cost of throwing away a card that won't win (lower = better to discard)
local function discardCost(c, g)
  local v = C.points(c) * 3 + C.strength(c) * 0.25
  if isTrump(c, g) then v = v + 12 + C.strength(c) end
  return v
end

-- Cost of leading a card (lower = better to lead)
local function leadCost(c, g)
  local v = C.points(c) * 2.5 + C.strength(c) * 0.3
  if isTrump(c, g) then
    v = v + 14 + C.strength(c) * 1.5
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

---------------------------------------------------------------- medium
-- Rule-based player: leads its least valuable card; when following, decides whether the
-- trick is worth winning and with what, otherwise discards.
function AI.medium(g, p)
  local hand = g.hands[p]
  if #hand == 1 then return 1 end
  if #g.table == 0 then
    return argmin(hand, function(c) return leadCost(c, g) end)
  end

  local led = g.table[1].c
  local trickPts = C.points(led)
  -- near the end there is less reason to hold big trumps back
  local lateGame = #g.deck <= 4

  -- 1) win with a same-suit card: take the most points doing it
  local bestSame, bestSamePts = nil, -1
  for i, c in ipairs(hand) do
    if C.suit(c) == C.suit(led) and C.beats(c, led, g.trumpSuit) and not isTrump(c, g) then
      if C.points(c) > bestSamePts then bestSame, bestSamePts = i, C.points(c) end
    end
  end
  if bestSame then return bestSame end

  -- cheapest trump that wins
  local cheapTrump, cheapTrumpCost = nil, math.huge
  for i, c in ipairs(hand) do
    if isTrump(c, g) and C.beats(c, led, g.trumpSuit) then
      local cost = C.strength(c) + C.points(c) * 0.5
      -- keep Asso/3 of trump for big tricks unless late
      if (C.rank(c) == 1 or C.rank(c) == 3) and trickPts < 10 and not lateGame then cost = cost + 30 end
      if cost < cheapTrumpCost then cheapTrump, cheapTrumpCost = i, cost end
    end
  end

  -- the card it would give up if it lets the trick go
  local discard = argmin(hand, function(c) return discardCost(c, g) end)
  local discardPts = C.points(hand[discard])

  -- spend the trump only if the trick is rich enough, or discarding would cost more
  if cheapTrump then
    local tc = hand[cheapTrump]
    local bigTrump = C.rank(tc) == 1 or C.rank(tc) == 3
    if trickPts >= 10 then return cheapTrump end
    if trickPts >= 3 and (not bigTrump or lateGame) then return cheapTrump end
    if discardPts >= 4 and not bigTrump then return cheapTrump end
    if isTrump(hand[discard], g) and not bigTrump then return cheapTrump end
  end
  return discard
end

---------------------------------------------------------------- easy
-- Mostly random; sometimes grabs a rich trick with a non-trump card.
function AI.easy(g, p)
  local hand = g.hands[p]
  if #g.table == 1 and rand() < 0.3 then
    local led = g.table[1].c
    if C.points(led) >= 10 then
      for i, c in ipairs(hand) do
        if not isTrump(c, g) and C.beats(c, led, g.trumpSuit) then return i end
      end
    end
  end
  return rand(#hand)
end

---------------------------------------------------------------- hard
-- Exact search when everything is known (deck empty). Returns value (me - opp), best index.
-- Alpha-beta search over clones of the game; `me` maximises the score difference.
local function minimax(g, me, alpha, beta)
  if g:isOver() then return g.scores[me] - g.scores[3 - me] end
  local p = g.turn
  local hand = g.hands[p]
  local maximizing = (p == me)
  local best = maximizing and -math.huge or math.huge
  local bestI = 1
  -- try each card on a copy of the game
  for i = 1, #hand do
    local g2 = g:clone()
    g2:play(p, i)
    if #g2.table == 2 then g2:resolve(); g2:drawPhase() end
    local v = minimax(g2, me, alpha, beta)
    if maximizing then
      if v > best then best, bestI = v, i end
      if best > alpha then alpha = best end
    else
      if v < best then best, bestI = v, i end
      if best < beta then beta = best end
    end
    if alpha >= beta then break end
  end
  return best, bestI
end
AI.minimax = minimax

-- Play the game out with the medium policy, finishing with exact search.
local function rollout(g, me)
  while not g:isOver() do
    if #g.deck == 0 and #g.table == 0 then
      return (minimax(g, me, -math.huge, math.huge))
    end
    local p = g.turn
    g:play(p, AI.medium(g, p))
    if #g.table == 2 then g:resolve(); g:drawPhase() end
  end
  return g.scores[me] - g.scores[3 - me]
end

-- Build a full-information world consistent with what player `me` knows.
function AI.determinize(g, me)
  -- cards `me` has seen are fixed; all others are shuffled into the opponent's hand and deck
  local opp = 3 - me
  local known = {}
  for _, c in ipairs(g.hands[me]) do known[c] = true end
  for _, c in ipairs(g.played) do known[c] = true end
  local deckN = #g.deck
  if deckN > 0 then known[g.trumpCard] = true end
  local pool = {}
  for c = 1, 40 do if not known[c] then pool[#pool + 1] = c end end
  C.shuffle(pool, rand)

  local w = g:clone()
  local k = 1
  for i = 1, #w.hands[opp] do w.hands[opp][i] = pool[k]; k = k + 1 end
  -- the face-up briscola stays at the bottom of the pile
  if deckN > 0 then
    w.deck[1] = g.trumpCard
    for i = 2, deckN do w.deck[i] = pool[k]; k = k + 1 end
  end
  assert(k == #pool + 1, "determinization mismatch")
  return w
end

AI.HARD_SAMPLES = 120

-- yieldFn (optional) is called periodically so a coroutine can spread work over frames
-- Monte Carlo player: tries every card in many sampled worlds and picks the one with the
-- best total score difference. With an empty deck it searches the real position exactly.
function AI.hard(g, p, yieldFn)
  local hand = g.hands[p]
  if #hand == 1 then return 1 end
  if #g.deck == 0 then
    local _, bi = minimax(g:clone(), p, -math.huge, math.huge)
    return bi
  end
  local totals = {}
  for i = 1, #hand do totals[i] = 0 end
  local getTime = love.timer.getTime
  local slice = getTime()
  -- every move is tested against the same world, so the comparison is fair
  for s = 1, AI.HARD_SAMPLES do
    local world = AI.determinize(g, p)
    for i = 1, #hand do
      local w = world:clone()
      w:play(p, i)
      if #w.table == 2 then w:resolve(); w:drawPhase() end
      totals[i] = totals[i] + rollout(w, p)
    end
    if yieldFn and getTime() - slice > 0.008 then
      yieldFn()
      slice = getTime()
    end
  end
  local best, bi = -math.huge, 1
  for i = 1, #hand do
    if totals[i] > best then best, bi = totals[i], i end
  end
  return bi
end

---------------------------------------------------------------- insane
-- Precomputed card tables for the fast solver
-- card points, strength and suit as flat arrays: faster than calling into C in hot loops
local PTS, STR, SUIT = {}, {}, {}
for c = 1, 40 do PTS[c], STR[c], SUIT[c] = C.points(c), C.strength(c), C.suit(c) end

local function copy(t) local r = {} for i = 1, #t do r[i] = t[i] end return r end

-- (1) Fast exact solver for a fully known world, using in-place make/unmake
-- instead of cloning. Returns the points (me - opponent) still to be won from here.
-- Solver state shared by the recursion: hands, deck, trump suit and the seat being scored.
-- search() arguments: seat to move, led card (nil when leading) and its player, the
-- alpha-beta window, and (at the root only) a table to receive every move's value.
local SH, SD, STS, SME = {}, nil, nil, nil
local function search(turn, lead, leadP, alpha, beta, out)
  local hand = SH[turn]
  local n = #hand
  if n == 0 then return 0 end
  local maximizing = (turn == SME)
  local best = maximizing and -1000 or 1000
  for i = 1, n do
    local c = hand[i]
    -- "make": remove card i by moving the last card into its slot
    local last = hand[n]
    hand[i] = last; hand[n] = nil
    local v
    -- leading: the other player answers
    if lead == nil then
      v = search(3 - turn, c, turn, alpha, beta)
    else
      local w
      if SUIT[c] == SUIT[lead] then w = (STR[c] > STR[lead]) and turn or leadP
      elseif SUIT[c] == STS then w = turn
      else w = leadP end
      -- following: score the trick, draw (winner first), search on, then undo the draw
      local pts = PTS[c] + PTS[lead]
      local gain = (w == SME) and pts or -pts
      local dn = #SD
      if dn > 0 then
        local hw, hl = SH[w], SH[3 - w]
        hw[#hw + 1] = SD[dn]; hl[#hl + 1] = SD[dn - 1]
        SD[dn] = nil; SD[dn - 1] = nil
        v = gain + search(w, nil, nil, alpha - gain, beta - gain)
        SD[dn - 1] = hl[#hl]; hl[#hl] = nil
        SD[dn] = hw[#hw]; hw[#hw] = nil
      else
        v = gain + search(w, nil, nil, alpha - gain, beta - gain)
      end
    end
    -- "unmake": put the card back where it was
    hand[n] = last; hand[i] = c
    if out then
      out[i] = v -- root: exact value of every move, no pruning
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

-- Copy a world into the solver state; returns the card already led (and who led it), if any.
local function loadSolver(w, me)
  SH[1], SH[2] = copy(w.hands[1]), copy(w.hands[2])
  SD, STS, SME = copy(w.deck), w.trumpSuit, me
  if #w.table == 1 then return w.table[1].c, w.table[1].p end
  return nil, nil
end

-- exact value (me - opp, final) of a fully known world
function AI.solve(w, me)
  local lead, leadP = loadSolver(w, me)
  return w.scores[me] - w.scores[3 - me] + search(w.turn, lead, leadP, -1000, 1000)
end

-- exact final value of each move at the root of a fully known world (w.turn == me)
function AI.solveRoot(w, me)
  local lead, leadP = loadSolver(w, me)
  local out = {}
  search(w.turn, lead, leadP, -1000, 1000, out)
  local base = w.scores[me] - w.scores[3 - me]
  for i = 1, #out do out[i] = out[i] + base end
  return out
end

-- (2) Card-tracking playout policy: Medium's judgement plus knowledge of
-- which stronger cards and trumps are still unaccounted for.
-- Only leading differs from Medium: it also cashes point cards that can no longer be beaten.
function AI.smart(g, p)
  local hand = g.hands[p]
  if #hand == 1 then return 1 end
  if #g.table == 1 then return AI.medium(g, p) end
  -- `gone`: cards the opponent cannot be holding, from this player's point of view
  local ts = g.trumpSuit
  local gone = {}
  for _, c in ipairs(g.played) do gone[c] = true end
  for _, c in ipairs(hand) do gone[c] = true end
  if #g.deck > 0 then gone[g.trumpCard] = true end
  local trumpsOut = 0
  for r = 1, 10 do if not gone[(ts - 1) * 10 + r] then trumpsOut = trumpsOut + 1 end end
  local function unbeatable(c) -- nothing unseen can take it
    if SUIT[c] ~= ts and trumpsOut > 0 then return false end
    local s = SUIT[c]
    for r = 1, 10 do
      local x = (s - 1) * 10 + r
      if not gone[x] and STR[x] > STR[c] then return false end
    end
    return true
  end
  return argmin(hand, function(c)
    local v = leadCost(c, g)
    if PTS[c] > 0 and SUIT[c] ~= ts and unbeatable(c) then v = -PTS[c] end -- bank safe points
    return v
  end)
end

-- (3) Opponent reading: how likely is this hidden hand, given how the opponent
-- has actually played? Rebuild their hand backwards through the public history and
-- score each of their past choices against a "sensible player" model.
-- dummy decks of every size: the opponent model only needs the number of cards left
local EMPTY_DECKS = {}
for n = 0, 40 do local d = {} for i = 1, n do d[i] = 0 end EMPTY_DECKS[n] = d end

-- Returns a weight for the guessed hand: the product, over the opponent's past plays, of
-- (1 - eps) when the play matches what Medium would have done and a share of eps otherwise.
local function likelihood(history, opp, oppHand, trumpSuit, eps)
  if not history or #history == 0 then return 1 end
  local hand = copy(oppHand)
  local w = 1
  local fake = { hands = {}, table = {}, trumpSuit = trumpSuit, deck = nil }
  for k = #history, 1, -1 do
    local e = history[k]
    if e.p == opp then
      if e.t == "d" then
        -- undo a draw: the known briscola, or (unknown) any card they now hold
        local idx
        if e.c then for i, c in ipairs(hand) do if c == e.c then idx = i end end end
        if #hand > 0 then table.remove(hand, idx or rand(#hand)) end
      else
        hand[#hand + 1] = e.c
        local n = #hand
        if n > 1 then
          fake.hands[opp] = hand
          fake.table = e.lead and { { p = 3 - opp, c = e.lead } } or {}
          fake.deck = EMPTY_DECKS[e.deckN]
          local expected = hand[AI.medium(fake, opp)]
          w = w * ((expected == e.c) and (1 - eps) or (eps / (n - 1)))
        end
      end
    end
  end
  return w
end

AI.INSANE = {
  budget = 1.0,     -- (4) seconds of thinking per move
  exactDeck = 6,    -- solve exactly once this few cards remain in the deck
  policy = "smart", -- playout policy
  infer = true,     -- weight hidden hands by the opponent's past play
  eps = 0.6,        -- how often the opponent model allows a "non-sensible" play
}

-- Play a sampled world forward with `policy` until the deck is small enough to solve exactly.
local function playoutValue(w, me, opts, policy)
  while true do
    if w:isOver() then return w.scores[me] - w.scores[3 - me] end
    if #w.deck <= opts.exactDeck then return AI.solve(w, me) end
    local p = w.turn
    w:play(p, policy(w, p))
    if #w.table == 2 then w:resolve(); w:drawPhase() end
  end
end

-- Time-limited version of the Monte Carlo player, with weighted worlds, a better playout
-- policy and an early switch to the exact solver. `opts` defaults to AI.INSANE.
function AI.insane(g, p, yieldFn, opts)
  opts = opts or AI.INSANE
  local hand = g.hands[p]
  if #hand == 1 then return 1 end
  if #g.deck == 0 then
    local vals = AI.solveRoot(g, p) -- perfect information: just solve it
    local bi = 1
    for i = 2, #vals do if vals[i] > vals[bi] then bi = i end end
    return bi
  end
  local policy = opts.policy == "smart" and AI.smart or AI.medium
  -- weighted sum of each move's value over all sampled worlds
  local totals = {}
  for i = 1, #hand do totals[i] = 0 end
  local getTime = love.timer.getTime
  local start = getTime()
  -- `slice` is when the current burst of work began; `spent` is the time used before it
  local spent, slice = 0, start
  local samples = 0
  local function elapsed()
    -- interactive: wall-clock time the player waits; headless: pure compute time
    if yieldFn then return getTime() - start end
    return spent + (getTime() - slice)
  end
  repeat
    local world = AI.determinize(g, p)
    local weight = 1
    if opts.infer then
      weight = likelihood(g.history, 3 - p, world.hands[3 - p], g.trumpSuit, opts.eps)
    end
    if weight > 0 then
      local vals
      if #g.deck <= opts.exactDeck then
        vals = AI.solveRoot(world, p)
      else
        vals = {}
        for i = 1, #hand do
          local w = world:clone()
          w:play(p, i)
          if #w.table == 2 then w:resolve(); w:drawPhase() end
          vals[i] = playoutValue(w, p, opts, policy)
        end
      end
      for i = 1, #hand do totals[i] = totals[i] + weight * vals[i] end
    end
    samples = samples + 1
    local now = getTime()
    if yieldFn and now - slice > 0.008 then -- keep frames smooth: ~8 ms of work per frame
      spent = spent + (now - slice)
      yieldFn()
      slice = getTime()
    end
  until elapsed() >= opts.budget or samples >= (opts.maxSamples or math.huge)
  AI.lastSamples = samples
  local best, bi = -math.huge, 1
  for i = 1, #hand do
    if totals[i] > best then best, bi = totals[i], i end
  end
  return bi
end

AI.LEVELS = { "easy", "medium", "hard", "insane" }
AI.LABELS = { easy = "Easy", medium = "Medium", hard = "Hard", insane = "Insane" }

-- Entry point for 1 vs 1: dispatch on the difficulty level.
function AI.choose(g, p, level, yieldFn)
  if level == "easy" then return AI.easy(g, p) end
  if level == "medium" then return AI.medium(g, p) end
  if level == "insane" then return AI.insane(g, p, yieldFn) end
  return AI.hard(g, p, yieldFn)
end

return AI
