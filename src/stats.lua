-- Win/loss/draw record per difficulty, saved in the LOVE save directory.
local Stats = {}
local FILE = "stats.lua"

Stats.data = {
  easy = { w = 0, l = 0, d = 0 },
  medium = { w = 0, l = 0, d = 0 },
  hard = { w = 0, l = 0, d = 0 },
  insane = { w = 0, l = 0, d = 0 },
}

function Stats.load()
  if not love.filesystem.getInfo(FILE) then return end
  local ok, chunk = pcall(love.filesystem.load, FILE)
  if not ok or not chunk then return end
  local ok2, t = pcall(setfenv(chunk, {}))
  if not ok2 or type(t) ~= "table" then return end
  for lvl, rec in pairs(Stats.data) do
    local s = t[lvl]
    if type(s) == "table" then
      rec.w, rec.l, rec.d = tonumber(s.w) or 0, tonumber(s.l) or 0, tonumber(s.d) or 0
    end
  end
end

function Stats.save()
  local parts = { "return {\n" }
  for _, lvl in ipairs({ "easy", "medium", "hard", "insane" }) do
    local r = Stats.data[lvl]
    parts[#parts + 1] = string.format("  %s = { w = %d, l = %d, d = %d },\n", lvl, r.w, r.l, r.d)
  end
  parts[#parts + 1] = "}\n"
  pcall(love.filesystem.write, FILE, table.concat(parts))
end

-- outcome: "w" | "l" | "d"
function Stats.record(level, outcome)
  local r = Stats.data[level]
  r[outcome] = r[outcome] + 1
  Stats.save()
end

function Stats.line(level)
  local r = Stats.data[level]
  return string.format("Won %d  ·  Lost %d  ·  Drawn %d", r.w, r.l, r.d)
end

return Stats
