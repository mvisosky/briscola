-- Table talk for 4-player Briscola ("briscola parlata"). Partners may talk openly, so
-- everyone at the table hears every word. Claims about your hand must be true: the
-- game only offers the ones that are. Requests ("load it", "play low") are always allowed.
local C = require "src.cards"

local Talk = {}

-- every kind of statement, in talk-menu order
Talk.KINDS = { "ace", "three", "trumps", "none", "carico", "load", "low" }

-- what the speaker says, shown in their speech bubble
Talk.SAY = {
  ace = "I have the Asso di briscola!",
  three = "I have the Tre di briscola!",
  trumps = "I've got briscole.",
  none = "No briscole here.",
  carico = "I'm holding a carico.",
  load = "Caricami! Load it up!",
  low = "Liscio! Play low.",
}

-- talk menu: label and a short explanation
Talk.MENU = {
  ace = { "I have the Asso di briscola", "the Ace of trumps" },
  three = { "I have the Tre di briscola", "the Three of trumps" },
  trumps = { "I've got briscole", "at least one trump" },
  none = { "No briscole here", "no trumps at all" },
  carico = { "I'm holding a carico", "a plain Asso or Tre" },
  load = { "Caricami! Load it up!", "this trick is ours: add points" },
  low = { "Liscio! Play low", "don't waste points on this trick" },
}

-- kinds that state a fact about the speaker's hand (the others are requests)
Talk.CLAIM = { ace = true, three = true, trumps = true, none = true, carico = true }

-- a "carico" is a non-trump Asso or Tre, the big point cards
local function isCarico(c, ts)
  local r = C.rank(c)
  return (r == 1 or r == 3) and C.suit(c) ~= ts
end
Talk.isCarico = isCarico

-- Is `kind` a true thing to say about this hand?
function Talk.isTrue(kind, hand, ts)
  if kind == "ace" or kind == "three" then
    local want = C.id(ts, kind == "ace" and 1 or 3)
    for _, c in ipairs(hand) do if c == want then return true end end
    return false
  elseif kind == "trumps" or kind == "none" then
    local any = false
    for _, c in ipairs(hand) do if C.suit(c) == ts then any = true end end
    return (kind == "trumps") == any
  elseif kind == "carico" then
    for _, c in ipairs(hand) do if isCarico(c, ts) then return true end end
    return false
  end
  return true -- requests
end

-- Has seat p already announced holding this trump card, and not yet played it?
-- Returns the list of live announcements, e.g. { "Asso", "Tre" }.
function Talk.liveClaims(g, p)
  local out = {}
  if not g.talk then return out end
  local played = {}
  for _, c in ipairs(g.played) do played[c] = true end
  local seen = {}
  for _, t in ipairs(g.talk) do
    if t.p == p and (t.kind == "ace" or t.kind == "three") and not seen[t.kind] then
      local card = C.id(g.trumpSuit, t.kind == "ace" and 1 or 3)
      if not played[card] then
        seen[t.kind] = true
        out[#out + 1] = t.kind == "ace" and "Asso" or "Tre"
      end
    end
  end
  return out
end

-- Can seat p say `kind` right now? (true claim, not already standing, once per trick)
function Talk.allowed(g, p, kind)
  if g:spokeThisTrick(p) then return false end
  if not Talk.isTrue(kind, g.hands[p], g.trumpSuit) then return false end
  if kind == "ace" or kind == "three" then
    for _, name in ipairs(Talk.liveClaims(g, p)) do
      if (name == "Asso") == (kind == "ace") then return false end -- already announced
    end
  end
  return true
end

return Talk
