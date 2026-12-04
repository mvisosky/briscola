-- Match play: best of 3 or best of 5 games against the same opponents.
-- A drawn game (60 each) counts for neither side, so the match goes on.
local Match = {}

Match.LENGTHS = { 1, 3, 5 } -- 1 = a single game (no match)

-- a new match, or nil for a single game
function Match.new(bestOf)
  if not bestOf or bestOf <= 1 then return nil end
  return { bestOf = bestOf, need = math.floor(bestOf / 2) + 1, wins = { 0, 0 }, draws = 0 }
end

-- r: the game result, 1 or 2 for the winning side, 0 for a draw
function Match.record(m, r)
  if r == 1 or r == 2 then m.wins[r] = m.wins[r] + 1 else m.draws = m.draws + 1 end
end

-- 1 or 2 once a side has won enough games, otherwise nil
function Match.winner(m)
  for side = 1, 2 do
    if m.wins[side] >= m.need then return side end
  end
  return nil
end

-- number of the game being played (once a game is recorded, the number of the next one)
function Match.gameNo(m) return m.wins[1] + m.wins[2] + m.draws + 1 end

-- display name for a match length
function Match.label(bestOf)
  return (not bestOf or bestOf <= 1) and "Single game" or ("Best of " .. bestOf)
end

return Match
