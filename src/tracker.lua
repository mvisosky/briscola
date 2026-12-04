-- Card tracker: what a player can know about the cards still to come.
-- A card is "played" once it has been seen on the table, "hand" if it is in the player's own hand,
-- and "out" otherwise (still in the deck or in another player's hand, including the face-up briscola).
local C = require "src.cards"

local Tracker = {}

Tracker.RANKS = { 1, 3, 10, 9, 8 } -- the counting cards, strongest first

-- status[c] for every card id, from seat p's point of view
function Tracker.status(g, p)
  local st = {}
  for c = 1, 40 do st[c] = "out" end
  for _, c in ipairs(g.played) do st[c] = "played" end
  for _, c in ipairs(g.hands[p]) do st[c] = "hand" end
  return st
end

-- { status, points = points still out, trumps = briscole still out, low = { [suit] = 0-point cards out } }
function Tracker.summary(g, p)
  local st = Tracker.status(g, p)
  -- tally everything the player has not yet seen
  local pts, trumps, low = 0, 0, { 0, 0, 0, 0 }
  for c = 1, 40 do
    if st[c] == "out" then
      local v = C.points(c)
      pts = pts + v
      if C.suit(c) == g.trumpSuit then trumps = trumps + 1 end
      if v == 0 then low[C.suit(c)] = low[C.suit(c)] + 1 end
    end
  end
  return { status = st, points = pts, trumps = trumps, low = low }
end

return Tracker
