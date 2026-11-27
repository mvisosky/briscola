-- Pure Briscola rules engine. No timing, no drawing.
local C = require "src.cards"

local Game = {}
Game.__index = Game

-- dealer: 1 or 2. The non-dealer leads first.
function Game.new(seed, dealer)
  local g = setmetatable({}, Game)
  local rng = love.math.newRandomGenerator(seed or os.time())
  g.deck = C.shuffle(C.newDeck(), function(n) return rng:random(n) end)
  g.hands = { {}, {} }
  g.table = {}       -- { {p=, c=}, ... } current trick
  g.captured = { {}, {} }
  g.scores = { 0, 0 }
  g.played = {}      -- every card played so far (public knowledge)
  g.dealer = dealer or 2
  local first = 3 - g.dealer
  -- deal 3 each, alternating, non-dealer first; draw from the end of the array
  for _ = 1, 3 do
    table.insert(g.hands[first], table.remove(g.deck))
    table.insert(g.hands[g.dealer], table.remove(g.deck))
  end
  -- turn up the trump and put it at the bottom of the pile (drawn last)
  g.trumpCard = table.remove(g.deck)
  table.insert(g.deck, 1, g.trumpCard)
  g.trumpSuit = C.suit(g.trumpCard)
  g.leader = first
  g.turn = first
  -- public event log: plays (with the situation) and draws (card only when publicly visible)
  g.history = {}
  return g
end

-- keepHistory: copy the public event log (needed by the Insane AI; skipped in search for speed)
function Game:clone(keepHistory)
  local g = setmetatable({}, Game)
  local function cp(t) local r = {} for i = 1, #t do r[i] = t[i] end return r end
  g.deck = cp(self.deck)
  g.hands = { cp(self.hands[1]), cp(self.hands[2]) }
  g.table = {}
  for i, e in ipairs(self.table) do g.table[i] = { p = e.p, c = e.c } end
  g.captured = { cp(self.captured[1]), cp(self.captured[2]) }
  g.scores = { self.scores[1], self.scores[2] }
  g.played = cp(self.played)
  g.dealer, g.trumpCard, g.trumpSuit = self.dealer, self.trumpCard, self.trumpSuit
  g.leader, g.turn = self.leader, self.turn
  if keepHistory and self.history then g.history = cp(self.history) end
  return g
end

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
  if #self.table == 1 then
    self.turn = 3 - p
  else
    self.turn = nil -- trick complete; call resolve()
  end
  return c
end

function Game:trickWinner()
  local a, b = self.table[1], self.table[2]
  if C.beats(b.c, a.c, self.trumpSuit) then return b.p end
  return a.p
end

function Game:trickPoints()
  local s = 0
  for _, e in ipairs(self.table) do s = s + C.points(e.c) end
  return s
end

-- Resolve a complete trick. Returns winner, points.
function Game:resolve()
  assert(#self.table == 2, "trick not complete")
  local w = self:trickWinner()
  local pts = self:trickPoints()
  for _, e in ipairs(self.table) do
    table.insert(self.captured[w], e.c)
  end
  self.scores[w] = self.scores[w] + pts
  self.table = {}
  self.leader = w
  self.turn = w
  return w, pts
end

-- After a trick: winner draws first, then the other. Returns { {p=, c=}, ... }
function Game:drawPhase()
  local draws = {}
  if #self.deck == 0 then return draws end
  local w = self.leader
  for _, p in ipairs({ w, 3 - w }) do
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

function Game:isOver()
  return #self.hands[1] == 0 and #self.hands[2] == 0 and #self.table == 0
end

-- 1 or 2 for the winner, 0 for a draw
function Game:result()
  if self.scores[1] > 60 then return 1 end
  if self.scores[2] > 60 then return 2 end
  return 0
end

return Game
