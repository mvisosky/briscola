-- Win/loss/draw record per difficulty and mode, saved in the LOVE save directory.
-- Keys: "easy" .. "insane" for 1 vs 1, "team_easy" .. "team_insane" for 2 vs 2.
local Stats = {}
local FILE = "stats.lua"

-- start every record at zero; load() overwrites these with saved values
local LEVELS = { "easy", "medium", "hard", "insane" }
Stats.KEYS = {}
Stats.data = {}
for _, prefix in ipairs({ "", "team_" }) do
  for _, lvl in ipairs(LEVELS) do
    local k = prefix .. lvl
    Stats.KEYS[#Stats.KEYS + 1] = k
    Stats.data[k] = { w = 0, l = 0, d = 0 }
  end
end

-- the stats key for a difficulty in a 2- or 4-player game
function Stats.key(level, n)
  return (n == 4 and "team_" or "") .. level
end

-- Read the saved record. The file is Lua source, run with an empty environment so it
-- cannot call anything; bad or missing data is ignored.
function Stats.load()
  if not love.filesystem.getInfo(FILE) then return end
  local ok, chunk = pcall(love.filesystem.load, FILE)
  if not ok or not chunk then return end
  local ok2, t = pcall(setfenv(chunk, {}))
  if not ok2 or type(t) ~= "table" then return end
  for k, rec in pairs(Stats.data) do
    local s = t[k]
    if type(s) == "table" then
      rec.w, rec.l, rec.d = tonumber(s.w) or 0, tonumber(s.l) or 0, tonumber(s.d) or 0
    end
  end
end

-- write the record back out as a Lua table
function Stats.save()
  local parts = { "return {\n" }
  for _, k in ipairs(Stats.KEYS) do
    local r = Stats.data[k]
    parts[#parts + 1] = string.format("  %s = { w = %d, l = %d, d = %d },\n", k, r.w, r.l, r.d)
  end
  parts[#parts + 1] = "}\n"
  pcall(love.filesystem.write, FILE, table.concat(parts))
end

-- outcome: "w" | "l" | "d"
function Stats.record(key, outcome)
  local r = Stats.data[key]
  r[outcome] = r[outcome] + 1
  Stats.save()
end

-- one-line summary for the menu and result screen
function Stats.line(key)
  local r = Stats.data[key]
  return string.format("Won %d  ·  Lost %d  ·  Drawn %d", r.w, r.l, r.d)
end

return Stats
