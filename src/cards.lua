-- Card model. A card is an integer id 1..40: id = (suit-1)*10 + rank
-- rank 1 = Asso, 2..7 = numbers, 8 = Fante, 9 = Cavallo, 10 = Re
local C = {}

-- suit and rank names, indexed by suit (1-4) and rank (1-10)
C.SUITS = { "Coppe", "Denari", "Spade", "Bastoni" }
C.SUIT_EN = { "Cups", "Coins", "Swords", "Clubs" }
C.RANK_NAMES = { "Asso", "Due", "Tre", "Quattro", "Cinque", "Sei", "Sette", "Fante", "Cavallo", "Re" }

-- strength: higher wins. Asso > 3 > Re > Cavallo > Fante > 7 > 6 > 5 > 4 > 2
local STRENGTH = { [1] = 10, [3] = 9, [10] = 8, [9] = 7, [8] = 6, [7] = 5, [6] = 4, [5] = 3, [4] = 2, [2] = 1 }
-- card points by rank; ranks not listed are worth nothing
local POINTS = { [1] = 11, [3] = 10, [10] = 4, [9] = 3, [8] = 2 }

-- conversions between a card id and its suit, rank, strength and points
function C.id(suit, rank) return (suit - 1) * 10 + rank end
function C.suit(c) return math.floor((c - 1) / 10) + 1 end
function C.rank(c) return (c - 1) % 10 + 1 end
function C.strength(c) return STRENGTH[(c - 1) % 10 + 1] end
function C.points(c) return POINTS[(c - 1) % 10 + 1] or 0 end

-- full Italian name, e.g. "Asso di Coppe"
function C.name(c)
  return C.RANK_NAMES[C.rank(c)] .. " di " .. C.SUITS[C.suit(c)]
end

-- all 40 card ids in order (unshuffled)
function C.newDeck()
  local d = {}
  for i = 1, 40 do d[i] = i end
  return d
end

-- Fisher-Yates; rand(n) must return an integer in [1, n]
function C.shuffle(t, rand)
  rand = rand or love.math.random
  for i = #t, 2, -1 do
    local j = rand(i)
    t[i], t[j] = t[j], t[i]
  end
  return t
end

-- Does card b (played second) beat card a (led)?
function C.beats(b, a, trumpSuit)
  -- same suit: strength decides; different suit: only a trump can take the lead card
  local sa, sb = C.suit(a), C.suit(b)
  if sb == sa then return C.strength(b) > C.strength(a) end
  return sb == trumpSuit
end

return C
