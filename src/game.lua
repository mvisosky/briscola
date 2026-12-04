-- Pure Briscola rules engine for 2 players, or 4 players in two partnerships.
-- No timing, no drawing.
--
-- Seats are numbered in playing order (counter-clockwise round the table).
-- With 4 players, seats 1 & 3 are one team and seats 2 & 4 the other.
-- Scores and captured cards are kept per team; with 2 players each seat is its own team.
local C = require "src.cards"

local Game = {}
Game.__index = Game

-- team (1 or 2) for a seat: odd seats are team 1, even seats team 2
local function teamOf(p) return (p - 1) % 2 + 1 end
Game.teamOf = teamOf

-- dealer: a seat number. The player after the dealer leads first. n: 2 (default) or 4.
function Game.new(seed, dealer, n)
  n = n or 2
  local g = setmetatable({}, Game)
  local rng = love.math.newRandomGenerator(seed or os.time())
  g.n = n
  g.deck = C.shuffle(C.newDeck(), function(k) return rng:random(k) end)
  g.hands = {}
  for p = 1, n do g.hands[p] = {} end
  g.table = {}       -- { {p=, c=}, ... } current trick
  g.captured = { {}, {} }
  g.scores = { 0, 0 }
  g.played = {}      -- every card played so far (public knowledge)
  g.dealer = dealer or n
  local first = g.dealer % n + 1
  -- deal 3 each, one at a time, starting after the dealer; draw from the end of the array
  for _ = 1, 3 do
    for k = 0, n - 1 do
      table.insert(g.hands[(first - 1 + k) % n + 1], table.remove(g.deck))
    end
  end
  -- turn up the trump and put it at the bottom of the pile (drawn last)
  g.trumpCard = table.remove(g.deck)
  table.insert(g.deck, 1, g.trumpCard)
  g.trumpSuit = C.suit(g.trumpCard)
  g.leader = first
  g.turn = first
  g.trickNo = 1
  -- public event log: plays (with the situation) and draws (card only when publicly visible)
  g.history = {}
  -- table talk: { {p=, kind=, h=#history when said, trick=}, ... } (public)
  g.talk = {}
  return g
end

function Game:team(p) return teamOf(p) end

-- keepHistory: copy the public event log and table talk (needed by the stronger AIs;
-- skipped in search for speed)
function Game:clone(keepHistory)
  local g = setmetatable({}, Game)
  local function cp(t) local r = {} for i = 1, #t do r[i] = t[i] end return r end
  g.n = self.n
  g.deck = cp(self.deck)
  g.hands = {}
  for p = 1, self.n do g.hands[p] = cp(self.hands[p]) end
  g.table = {}
  for i, e in ipairs(self.table) do g.table[i] = { p = e.p, c = e.c } end
  g.captured = { cp(self.captured[1]), cp(self.captured[2]) }
  g.scores = { self.scores[1], self.scores[2] }
  g.played = cp(self.played)
  g.dealer, g.trumpCard, g.trumpSuit = self.dealer, self.trumpCard, self.trumpSuit
  g.leader, g.turn, g.trickNo = self.leader, self.turn, self.trickNo
  if keepHistory then
    if self.history then g.history = cp(self.history) end
    if self.talk then g.talk = cp(self.talk) end
  end
  return g
end

-- the seat that plays after p
function Game:nextSeat(p) return p % self.n + 1 end

-- Any card may be played (no obligation to follow suit), so every hand index is legal.
function Game:legalMoves(p)
  local m = {}
  for i = 1, #self.hands[p] do m[i] = i end
  return m
end

-- Play card at hand index i for player p. Returns the card id.
function Game:play(p, i)
  assert(self.turn == p, "not this player's turn")
  local c = table.remove(self.hands[p], i)
  assert(c, "bad card index")
  if self.history then
    self.history[#self.history + 1] = { t = "p", p = p, c = c, deckN = #self.deck,
      lead = self.table[1] and self.table[1].c or nil }
  end
  self.table[#self.table + 1] = { p = p, c = c }
  self.played[#self.played + 1] = c
  if #self.table < self.n then
    self.turn = p % self.n + 1
  else
    self.turn = nil -- trick complete; call resolve()
  end
  return c
end

-- Seat currently winning the trick on the table (the trick may be incomplete).
function Game:trickWinner()
  local best = self.table[1]
  for i = 2, #self.table do
    local e = self.table[i]
    if C.beats(e.c, best.c, self.trumpSuit) then best = e end
  end
  return best.p, best.c
end

-- total card points currently on the table
function Game:trickPoints()
  local s = 0
  for _, e in ipairs(self.table) do s = s + C.points(e.c) end
  return s
end

-- Resolve a complete trick. Returns winning seat, points.
function Game:resolve()
  assert(#self.table == self.n, "trick not complete")
  local w = self:trickWinner()
  local pts = self:trickPoints()
  local t = teamOf(w)
  for _, e in ipairs(self.table) do
    table.insert(self.captured[t], e.c)
  end
  self.scores[t] = self.scores[t] + pts
  self.table = {}
  self.leader = w
  self.turn = w
  self.trickNo = (self.trickNo or 1) + 1
  return w, pts
end

-- After a trick: the winner draws first, then the others in playing order.
-- Returns { {p=, c=}, ... }
function Game:drawPhase()
  local draws = {}
  if #self.deck == 0 then return draws end
  local w = self.leader
  for k = 0, self.n - 1 do
    local p = (w - 1 + k) % self.n + 1
    local c = table.remove(self.deck)
    table.insert(self.hands[p], c)
    if self.history then
      -- only the face-up briscola is a publicly known draw
      self.history[#self.history + 1] = { t = "d", p = p, c = (c == self.trumpCard) and c or nil }
    end
    draws[#draws + 1] = { p = p, c = c }
  end
  return draws
end

-- Table talk: record that seat p said `kind` (see src/talk.lua).
function Game:say(p, kind)
  if not self.talk then self.talk = {} end
  self.talk[#self.talk + 1] = { p = p, kind = kind, h = self.history and #self.history or 0, trick = self.trickNo }
end

-- Has seat p already spoken during the current trick?
function Game:spokeThisTrick(p)
  if not self.talk then return false end
  for k = #self.talk, 1, -1 do
    local t = self.talk[k]
    if t.trick ~= self.trickNo then return false end
    if t.p == p then return true end
  end
  return false
end

-- over once nothing is on the table and every hand is empty
function Game:isOver()
  if #self.table > 0 then return false end
  for p = 1, self.n do
    if #self.hands[p] > 0 then return false end
  end
  return true
end

-- 1 or 2 for the winning team (= seat with 2 players), 0 for a draw
function Game:result()
  if self.scores[1] > 60 then return 1 end
  if self.scores[2] > 60 then return 2 end
  return 0
end

return Game
