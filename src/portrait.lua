-- Opponent portraits: one illustrated character per difficulty, drawn live in code in
-- the same folk-art style as the court cards. Faces blend smoothly between expressions,
-- blink, breathe, and can deliver short quips in a speech bubble.
local lg = love.graphics
local Art = require "src.art"
local UI = require "src.ui"

local Portrait = {}
Portrait.__index = Portrait

local P = Art.P
local function col(c, a) lg.setColor(c[1], c[2], c[3], a or 1) end

---------------------------------------------------------------- expressions
-- raise: brow height, tilt: + angry / - sad, open: eye openness, lx/ly: gaze,
-- curve: + smile / - frown, mopen: mouth open
local EXPR = {
  neutral     = { raise = 0, tilt = 0, open = 1, lx = 0, ly = 0, curve = 0.1, mopen = 0 },
  thinking    = { raise = 0.55, tilt = -0.2, open = 0.9, lx = 0.8, ly = -0.8, curve = -0.15, mopen = 0 },
  pleased     = { raise = 0.3, tilt = 0, open = 0.72, lx = 0, ly = 0, curve = 0.85, mopen = 0.15 },
  annoyed     = { raise = -0.35, tilt = 0.95, open = 0.85, lx = -0.3, ly = 0.3, curve = -0.65, mopen = 0 },
  delighted   = { raise = 0.65, tilt = -0.1, open = 0.5, lx = 0, ly = 0, curve = 1.05, mopen = 0.65 },
  crestfallen = { raise = 0.3, tilt = -0.95, open = 0.8, lx = 0, ly = 0.8, curve = -0.85, mopen = 0.1 },
}
local KEYS = { "raise", "tilt", "open", "lx", "ly", "curve", "mopen" }

---------------------------------------------------------------- characters
local CHARS = {}
Portrait.CHARS = CHARS

-- small shape helpers (unit space: the oval is 120 x 140, centred on the origin)
local function curve(pts) return love.math.newBezierCurve(pts):render(4) end
local function fillShape(pts)
  local ok, tris = pcall(love.math.triangulate, pts)
  if ok then for _, t in ipairs(tris) do lg.polygon("fill", t) end end
end
local function ellipsePts(cx, cy, rx, ry, a0, a1, n)
  local pts = {}
  for i = 0, n do
    local a = a0 + (a1 - a0) * i / n
    pts[#pts + 1] = cx + math.cos(a) * rx
    pts[#pts + 1] = cy + math.sin(a) * ry
  end
  return pts
end

-- Each character defines colours, optional face tweaks (base expression, mouthY, nose, skew,
-- browR), drawing layers (back, body, front, hair) and speech lines per game event.
CHARS.easy = {
  name = "Nonna Rosa", blurb = "Plays mostly at random",
  bg = { 0.55, 0.24, 0.30 }, skin = { 0.97, 0.82, 0.71 }, skinD = { 0.80, 0.60, 0.50 },
  eye = { 0.35, 0.25, 0.15 }, brow = { 0.78, 0.78, 0.80 }, browW = 2.2,
  base = { curve = 0.25 },
  back = function()
    col({ 0.80, 0.80, 0.84 }); lg.circle("fill", 0, -36, 12)
    col({ 0.68, 0.68, 0.72 }); lg.circle("line", 0, -36, 12); lg.arc("line", "open", 0, -36, 7, 0.4, 2.6)
    col({ 0.80, 0.80, 0.84 })
    lg.ellipse("fill", -23, -6, 8, 17); lg.ellipse("fill", 23, -6, 8, 17)
  end,
  body = function()
    col({ 0.28, 0.20, 0.38 }); lg.ellipse("fill", 0, 74, 54, 34)
    -- shawl
    col({ 0.74, 0.46, 0.30 })
    fillShape({ -56, 52, -16, 34, 0, 62, -40, 80 })
    fillShape({ 56, 52, 16, 34, 0, 62, 40, 80 })
    col({ 0.90, 0.70, 0.40 })
    for i = 0, 5 do lg.circle("fill", -50 + i * 7, 58 + i * 3.4, 1.4); lg.circle("fill", 50 - i * 7, 58 + i * 3.4, 1.4) end
    -- pearls
    col({ 0.97, 0.95, 0.90 })
    for i = -4, 4 do lg.circle("fill", i * 3.4, 34 + i * i * 0.25, 1.6) end
  end,
  front = function()
    -- crow's feet and gentle laugh lines
    col({ 0.70, 0.50, 0.42 }, 0.7); lg.setLineWidth(0.8)
    for s = -1, 1, 2 do
      lg.line(s * 17, -3, s * 20, -5); lg.line(s * 17, -1, s * 20.5, -1)
      lg.line(s * 11, 10, s * 13, 16)
    end
    -- earrings
    col(P.gold); lg.circle("fill", -27, 10, 2.2); lg.circle("fill", 27, 10, 2.2)
  end,
  hair = function()
    col({ 0.82, 0.82, 0.86 })
    lg.polygon("fill", ellipsePts(0, -14, 28.5, 20, math.pi, 2 * math.pi, 24))
    col({ 0.68, 0.68, 0.72 }); lg.setLineWidth(1)
    lg.line(curve({ -2, -33, -10, -24, -24, -16 })); lg.line(curve({ 2, -33, 10, -24, 24, -16 }))
  end,
  lines = {
    start = { "Mangia, mangia... I mean, play!", "Come, sit with Nonna." },
    bigWin = { "Oh! Grazie, caro.", "Nonna keeps these." },
    bigLoss = { "Bravo, tesoro!", "Ah, you take after me." },
    briscola = { "Briscola, amore!", "Sorry, caro... briscola!" },
    gameWon = { "Nonna still has it!" },
    gameLost = { "Bravissimo! Now eat something." },
  },
}

CHARS.medium = {
  name = "Zio Beppe", blurb = "Plays sensible, solid cards",
  bg = { 0.33, 0.38, 0.20 }, skin = { 0.90, 0.70, 0.55 }, skinD = { 0.72, 0.50, 0.38 },
  eye = { 0.25, 0.18, 0.10 }, brow = { 0.15, 0.12, 0.10 }, browW = 4,
  base = { curve = 0.05 }, mouthY = 20, nose = 1.35,
  back = function()
    col({ 0.30, 0.28, 0.26 })
    lg.ellipse("fill", -25, -4, 6, 11); lg.ellipse("fill", 25, -4, 6, 11)
  end,
  body = function()
    col({ 0.95, 0.94, 0.90 }); lg.ellipse("fill", 0, 74, 54, 34)
    col({ 0.42, 0.26, 0.14 })
    fillShape({ -54, 60, -10, 36, -4, 72, -6, 110, -50, 100 })
    fillShape({ 54, 60, 10, 36, 4, 72, 6, 110, 50, 100 })
    col({ 0.85, 0.75, 0.45 }); lg.circle("fill", -6, 62, 1.6); lg.circle("fill", -6, 72, 1.6)
    col({ 0.95, 0.94, 0.90 }); fillShape({ -10, 36, 10, 36, 0, 52 })
  end,
  front = function()
    -- big mustache
    col({ 0.14, 0.11, 0.09 })
    lg.push(); lg.translate(-6, 14); lg.rotate(0.22); lg.ellipse("fill", 0, 0, 9.5, 4.2); lg.pop()
    lg.push(); lg.translate(6, 14); lg.rotate(-0.22); lg.ellipse("fill", 0, 0, 9.5, 4.2); lg.pop()
    -- ruddy cheeks
    col({ 0.85, 0.35, 0.30 }, 0.3); lg.ellipse("fill", -16, 8, 6, 4); lg.ellipse("fill", 16, 8, 6, 4)
  end,
  hair = function()
    -- flat cap (coppola)
    col({ 0.34, 0.24, 0.16 }); lg.ellipse("fill", 4, -20, 34, 7.5)
    col({ 0.46, 0.33, 0.22 }); lg.polygon("fill", ellipsePts(-1, -20, 29, 17, math.pi, 2 * math.pi, 24))
    col({ 0.36, 0.25, 0.16 }, 0.8); lg.setLineWidth(0.8)
    for i = -3, 3 do lg.line(i * 7, -36 + math.abs(i) * 1.6, i * 8.5, -21) end
    col({ 0.30, 0.20, 0.12 }); lg.circle("fill", -1, -36, 2)
  end,
  lines = {
    start = { "Allora, let's play!", "Deal 'em, nipote!" },
    bigWin = { "Ecco fatto!", "Into the pile it goes!" },
    bigLoss = { "Mannaggia...", "Eh, beginner's luck." },
    briscola = { "Briscola!", "Ha! Briscola!" },
    gameWon = { "Espresso's on you!" },
    gameLost = { "Bah! Lucky cards." },
  },
}

CHARS.hard = {
  name = "Il Professore", blurb = "Counts every card played",
  bg = { 0.18, 0.28, 0.42 }, skin = { 0.95, 0.83, 0.73 }, skinD = { 0.78, 0.60, 0.50 },
  eye = { 0.20, 0.32, 0.45 }, brow = { 0.85, 0.85, 0.85 }, browW = 3.2,
  base = { curve = -0.05, tilt = 0.15 },
  back = function()
    col({ 0.90, 0.90, 0.90 })
    lg.ellipse("fill", -25, -10, 8, 13); lg.ellipse("fill", 25, -10, 8, 13)
    lg.ellipse("fill", -29, -16, 5, 6); lg.ellipse("fill", 29, -16, 5, 6)
  end,
  body = function()
    col({ 0.40, 0.36, 0.30 }); lg.ellipse("fill", 0, 74, 54, 34)
    col({ 0.30, 0.27, 0.22 })
    fillShape({ -12, 36, -26, 46, -16, 60, -4, 64 }); fillShape({ 12, 36, 26, 46, 16, 60, 4, 64 })
    col({ 0.96, 0.95, 0.92 }); fillShape({ -11, 36, 11, 36, 0, 62 })
    -- bow tie
    col({ 0.70, 0.12, 0.14 })
    lg.polygon("fill", 0, 40, -10, 35, -10, 45); lg.polygon("fill", 0, 40, 10, 35, 10, 45)
    col({ 0.50, 0.08, 0.10 }); lg.circle("fill", 0, 40, 2.4)
  end,
  front = function()
    -- goatee and trim mustache
    col({ 0.86, 0.86, 0.86 })
    lg.polygon("fill", -5, 24, 5, 24, 0, 33)
    lg.setLineWidth(2.2); lg.line(curve({ -8, 15, 0, 12.5, 8, 15 }))
    -- round spectacles
    col({ 0.22, 0.18, 0.15 }); lg.setLineWidth(1.4)
    lg.circle("line", -10.5, -2, 7.5); lg.circle("line", 10.5, -2, 7.5)
    lg.line(-3, -3, 3, -3); lg.line(-18, -3, -26, -5); lg.line(18, -3, 26, -5)
    col({ 1, 1, 1 }, 0.25); lg.arc("fill", -12.5, -4.5, 3, math.pi, math.pi * 1.5); lg.arc("fill", 8.5, -4.5, 3, math.pi, math.pi * 1.5)
  end,
  hair = function()
    col({ 0.88, 0.88, 0.88 }); lg.setLineWidth(1.4)
    lg.line(curve({ -12, -28, -4, -33, 6, -30 })); lg.line(curve({ -6, -30, 2, -35, 12, -29 }))
  end,
  lines = {
    start = { "Shall we begin?", "A fine game of probability." },
    bigWin = { "As calculated.", "Precisely." },
    bigLoss = { "Hmm. Unexpected.", "Interesting choice." },
    briscola = { "Briscola. Elementary.", "Briscola, of course." },
    gameWon = { "Probability favors the prepared." },
    gameLost = { "A statistical anomaly." },
  },
}

CHARS.insane = {
  name = "Il Conte", blurb = "Reads your every move",
  bg = { 0.24, 0.09, 0.30 }, skin = { 0.94, 0.87, 0.83 }, skinD = { 0.76, 0.64, 0.60 },
  eye = { 0.15, 0.10, 0.10 }, brow = { 0.08, 0.06, 0.08 }, browW = 2.6,
  base = { curve = 0.15, open = -0.12 }, skew = 0.7, browR = 0.45,
  back = function()
    -- high cape collar rising behind the head
    col({ 0.08, 0.05, 0.08 })
    lg.polygon("fill", -50, 66, -38, 0, -12, 44); lg.polygon("fill", 50, 66, 38, 0, 12, 44)
    col({ 0.62, 0.08, 0.12 })
    lg.polygon("fill", -45, 62, -37, 8, -16, 44); lg.polygon("fill", 45, 62, 37, 8, 16, 44)
  end,
  body = function()
    col({ 0.08, 0.05, 0.08 }); lg.ellipse("fill", 0, 76, 56, 34)
    col({ 0.96, 0.95, 0.92 }); fillShape({ -10, 36, 10, 36, 0, 60 })
    col({ 0.62, 0.08, 0.12 }); lg.ellipse("fill", 0, 42, 5, 6); lg.polygon("fill", -4, 44, 4, 44, 0, 56)
  end,
  front = function()
    -- thin curled mustache
    col({ 0.08, 0.06, 0.08 }); lg.setLineWidth(1.8)
    lg.line(curve({ -1, 13, -7, 11, -12, 12, -13, 7 })); lg.line(curve({ 1, 13, 7, 11, 12, 12, 13, 7 }))
    -- monocle and chain
    col(P.gold); lg.setLineWidth(1.6); lg.circle("line", 10.5, -2, 7.5)
    col(P.goldL, 0.35); lg.arc("fill", 8.5, -4.5, 3, math.pi, math.pi * 1.5)
    col(P.gold); lg.setLineWidth(0.8); lg.line(curve({ 17, 2, 22, 18, 18, 30, 24, 44 }))
  end,
  hair = function()
    col({ 0.07, 0.05, 0.07 })
    lg.polygon("fill", ellipsePts(0, -15, 28.5, 19, math.pi, 2 * math.pi, 24))
    lg.polygon("fill", -7, -15.5, 7, -15.5, 0, -8) -- widow's peak
    lg.rectangle("fill", -28, -16, 4, 14); lg.rectangle("fill", 24, -16, 4, 14)
    col({ 0.35, 0.30, 0.40 }, 0.5); lg.setLineWidth(1)
    lg.line(curve({ -4, -32, -14, -26, -24, -18 })); lg.line(curve({ 4, -32, 14, -26, 24, -18 }))
  end,
  lines = {
    start = { "I already know your hand.", "Shall we, my friend?" },
    bigWin = { "Delizioso.", "How predictable." },
    bigLoss = { "...Enjoy it while it lasts.", "A rare treat for you." },
    briscola = { "Briscola, naturalmente.", "Did you forget the briscola?" },
    gameWon = { "As foreseen." },
    gameLost = { "Impossible!" },
  },
}

---------------------------------------------------------------- quips setting
local QUIP_FILE = "quips.txt"
Portrait.quips = true
-- the quips on/off setting is remembered between sessions
function Portrait.loadSettings()
  if love.filesystem.getInfo(QUIP_FILE) then
    Portrait.quips = (love.filesystem.read(QUIP_FILE) or ""):find("off") == nil
  end
end
function Portrait.toggleQuips()
  Portrait.quips = not Portrait.quips
  pcall(love.filesystem.write, QUIP_FILE, Portrait.quips and "on" or "off")
end

---------------------------------------------------------------- instance
-- a live portrait: its character, current expression, mood, blink timers and speech bubble
function Portrait.new(level)
  local self = setmetatable({}, Portrait)
  self.char = CHARS[level] or CHARS.medium
  self.level = level
  self.base = "neutral"
  self.temp, self.tempT = nil, 0
  self.cur = {}
  for _, k in ipairs(KEYS) do self.cur[k] = EXPR.neutral[k] end
  self.t = love.math.random() * 10
  self.blinkIn = 1 + love.math.random() * 3
  self.blinkT = 0
  self.bubble = nil
  self.mood, self.moodShown, self.momentum = 0, 0, 0
  self.tgt = {}
  return self
end

---------------------------------------------------------------- running mood
-- How each character's face follows the game. Input m: -1 (losing badly) .. +1 (winning
-- comfortably). Output: how far the resting face leans to crestfallen (-1) or pleased (+1).
local MOOD_SHAPE = {
  -- Nonna barely dips: she's happy to be playing, and happy for you when you do well
  easy = function(m) return m >= 0 and m * 0.75 or m * 0.25 end,
  -- Zio Beppe wears his heart on his sleeve
  medium = function(m) return m end,
  -- Il Professore keeps it academic: mild furrowing or quiet satisfaction
  hard = function(m) return m * 0.45 end,
  -- Il Conte holds a smug poker face... until he is clearly losing, then it cracks
  insane = function(m)
    if m > -0.45 then return 0.25 + m * 0.15 end
    return 0.1825 + (m + 0.45) / 0.55 * 1.1825
  end,
}

-- Called after every trick with public information only: points the opponent won
-- (negative if you won them) and the opponent's current lead in points.
function Portrait:trick(signedPts, lead)
  self.momentum = math.max(-1.5, math.min(1.5, self.momentum * 0.55 + signedPts / 21))
  local leadTerm = math.max(-1, math.min(1, lead / 30))
  self.mood = math.max(-1, math.min(1, 0.65 * leadTerm + 0.45 * self.momentum))
end

-- blend expression a towards b by t, writing the result into `out`
local function mix(out, a, b, t)
  for _, k in ipairs(KEYS) do out[k] = a[k] + (b[k] - a[k]) * t end
  return out
end

function Portrait:name() return self.char.name end

-- persistent mood ("neutral", "thinking", "delighted", ...)
function Portrait:setBase(mood) self.base = mood end

-- temporary mood for `dur` seconds
function Portrait:react(mood, dur) self.temp, self.tempT = mood, dur or 2 end

function Portrait:say(text, dur)
  if not Portrait.quips or not text then return end
  -- never talk over table talk that is still showing
  if self.bubble and self.bubble.talk and self.bubble.t < self.bubble.dur - 0.4 then return end
  self.bubble = { text = text, t = 0, dur = dur or 2.6 }
end

-- table talk (4 players): always shown, whatever the quips setting
function Portrait:talk(text, dur)
  self.bubble = { text = text, t = 0, dur = dur or 3.2, talk = true }
end

-- In 4-player games: who sits where, by chosen difficulty (seat 2 = right,
-- 3 = partner opposite, 4 = left). Every computer player uses the chosen difficulty.
Portrait.CAST4 = {
  easy   = { [2] = "easy",   [3] = "hard",   [4] = "medium" },
  medium = { [2] = "medium", [3] = "insane", [4] = "easy" },
  hard   = { [2] = "hard",   [3] = "medium", [4] = "insane" },
  insane = { [2] = "insane", [3] = "easy",   [4] = "hard" },
}
Portrait.SHORT = { easy = "Nonna", medium = "Beppe", hard = "Professore", insane = "Conte" }

-- game events: "start", "bigWin", "bigLoss", "briscola", "gameWon", "gameLost"
-- quiet: react with the face only (when another player is the one talking)
function Portrait:event(name, quiet)
  local lines = self.char.lines[name]
  local pick = lines and lines[love.math.random(#lines)]
  if quiet then pick = nil end
  if name == "start" then
    self:say(pick, 2.8)
  elseif name == "bigWin" then
    self:react("pleased", 2.2)
    if love.math.random() < 0.5 then self:say(pick) end
  elseif name == "briscola" then
    self:react("pleased", 2.2)
    if love.math.random() < 0.8 then self:say(pick) end
  elseif name == "bigLoss" then
    self:react("annoyed", 2.2)
    if love.math.random() < 0.5 then self:say(pick) end
  elseif name == "gameWon" or name == "gameLost" then
    self:setBase(name == "gameWon" and "delighted" or "crestfallen")
    self.temp = nil
    if pick and not self.endSaid then self.endSaid = true; self:say(pick, 4) end
  end
end

-- advance timers, ease the face towards its target expression, blink and expire bubbles
function Portrait:update(dt)
  self.t = self.t + dt
  if self.temp then
    self.tempT = self.tempT - dt
    if self.tempT <= 0 then self.temp = nil end
  end
  -- the resting face drifts slowly with the running mood
  local shape = MOOD_SHAPE[self.level] or MOOD_SHAPE.medium
  self.moodShown = self.moodShown + (shape(self.mood) - self.moodShown) * math.min(1, dt * 1.5)
  local target
  if self.temp then
    target = EXPR[self.temp]
  elseif self.base == "neutral" or self.base == "thinking" then
    local d = self.moodShown
    if d >= 0 then mix(self.tgt, EXPR.neutral, EXPR.pleased, d * 0.85)
    else mix(self.tgt, EXPR.neutral, EXPR.crestfallen, -d * 0.85) end
    if self.base == "thinking" then mix(self.tgt, self.tgt, EXPR.thinking, 0.7) end
    target = self.tgt
  else
    target = EXPR[self.base] or EXPR.neutral
  end
  -- move a fraction of the way each frame so expressions blend smoothly
  local k = math.min(1, dt * 7)
  for _, key in ipairs(KEYS) do
    self.cur[key] = self.cur[key] + (target[key] - self.cur[key]) * k
  end
  -- blinking
  if self.blinkT > 0 then
    self.blinkT = self.blinkT - dt
  else
    self.blinkIn = self.blinkIn - dt
    if self.blinkIn <= 0 then
      self.blinkT = 0.13
      self.blinkIn = 2.2 + love.math.random() * 3.5
    end
  end
  if self.bubble then
    self.bubble.t = self.bubble.t + dt
    if self.bubble.t > self.bubble.dur then self.bubble = nil end
  end
end

---------------------------------------------------------------- face drawing
-- Draw head, eyes, brows, nose and mouth from the current expression values.
local function drawFace(self)
  local ch, e = self.char, self.cur
  local base = ch.base or {}
  local curveV = e.curve + (base.curve or 0)
  local tilt = e.tilt + (base.tilt or 0)
  local open = math.max(0.05, e.open + (base.open or 0))
  if self.blinkT > 0 then open = 0.08 end
  local skin, skinD = ch.skin, ch.skinD

  -- ears and head
  col(skinD); lg.ellipse("fill", -26.5, 3, 5, 8); lg.ellipse("fill", 26.5, 3, 5, 8)
  col(skin); lg.ellipse("fill", -26, 3, 4, 7); lg.ellipse("fill", 26, 3, 4, 7)
  col(skinD); lg.ellipse("fill", 0, 0, 27.5, 32.5)
  col(skin); lg.ellipse("fill", 0, -0.5, 26.5, 31.5)
  -- soft shading on the jaw
  col(skinD, 0.25); lg.ellipse("fill", 0, 20, 20, 9)
  col(skin); lg.ellipse("fill", 0, 16, 21, 10)
  -- cheeks
  col({ 0.95, 0.45, 0.45 }, 0.18); lg.ellipse("fill", -15, 9, 5.5, 3.5); lg.ellipse("fill", 15, 9, 5.5, 3.5)

  -- eyes
  for s = -1, 1, 2 do
    local ex, ey = s * 10.5, -2
    local ry = 3.9 * open
    col({ 0.98, 0.96, 0.92 }); lg.ellipse("fill", ex, ey, 5.6, math.max(0.4, ry))
    if ry > 0.8 then
      local ix, iy = ex + e.lx * 2.3, ey + e.ly * 1.3 * math.min(1, open)
      col(ch.eye); lg.ellipse("fill", ix, iy, 2.7, math.min(2.7, ry))
      col({ 0.05, 0.03, 0.03 }); lg.ellipse("fill", ix, iy, 1.25, math.min(1.25, ry * 0.5))
      col({ 1, 1, 1 }, 0.9); lg.circle("fill", ix - 0.8, iy - 0.8, 0.7)
    end
    -- upper lid / lashes
    col({ 0.20, 0.12, 0.10 }); lg.setLineWidth(1.3)
    lg.line(curve({ ex - 5.8, ey + 0.3, ex, ey - ry * 2 - 0.4, ex + 5.8, ey + 0.3 }))
  end

  -- brows
  lg.setLineWidth(ch.browW or 2.8)
  col(ch.brow)
  for s = -1, 1, 2 do
    local by = -12 - e.raise * 3 - ((s == 1) and (ch.browR or 0) * 3 or 0)
    local inner = by + tilt * 3
    local outer = by - tilt * 1.2 + 1
    lg.line(curve({ s * 4, inner, s * 11, by - 1.8 - tilt * 0.4, s * 17.5, outer }))
  end

  -- nose
  local ns = ch.nose or 1
  col(skinD); lg.setLineWidth(1.3)
  lg.line(curve({ -0.5, 1, -2.5 * ns, 8 * ns, -2.5 * ns, 10 * ns, 1.5, 11 * ns }))
  lg.circle("fill", -3 * ns, 10.5 * ns, 0.8); lg.circle("fill", 3 * ns, 10.5 * ns, 0.8)

  -- mouth
  -- the mouth is a curve through both corners and a middle point set by the smile amount
  local my = ch.mouthY or 18
  local skew = ch.skew or 0
  local c = math.max(-1.2, math.min(1.2, curveV))
  local lyC = my - c * 3.5 + skew * 1
  local ryC = my - c * 3.5 - skew * 3
  local cy = my + c * 2.6
  local ctrlY = 2 * cy - (lyC + ryC) / 2
  local upper = curve({ -9, lyC, 0, ctrlY, 9, ryC })
  if e.mopen > 0.06 then
    local lower = curve({ 9, ryC, 0, ctrlY + e.mopen * 14, -9, lyC })
    local poly = {}
    for i = 1, #upper do poly[#poly + 1] = upper[i] end
    for i = 3, #lower - 2 do poly[#poly + 1] = lower[i] end
    col({ 0.38, 0.08, 0.08 }); fillShape(poly)
    col({ 0.98, 0.96, 0.92 }); lg.setLineWidth(1.6); lg.line(upper)
  end
  col({ 0.62, 0.25, 0.22 }); lg.setLineWidth(2); lg.line(upper)
  lg.setLineWidth(1)
end

-- Draw the framed portrait centred at cx, cy with oval width w (height = w * 7/6).
function Portrait:draw(cx, cy, w)
  local ch = self.char
  local s = w / 120
  lg.push("all")
  lg.translate(cx, cy)
  lg.scale(s)

  -- clip to the oval
  lg.stencil(function() lg.ellipse("fill", 0, 0, 60, 70) end, "replace", 1)
  lg.setStencilTest("greater", 0)
  -- background with a soft glow
  col(ch.bg); lg.ellipse("fill", 0, 0, 60, 70)
  for r = 5, 1, -1 do
    col({ 1, 0.95, 0.8 }, 0.035)
    lg.ellipse("fill", 0, -10, 12 * r, 13 * r)
  end
  -- figure with gentle breathing and head tilt
  local breathe = math.sin(self.t * 1.6) * 0.8
  local tiltA = math.sin(self.t * 0.5) * 0.02
  if self.base == "thinking" and not self.temp then tiltA = tiltA + 0.07 end
  lg.push()
  lg.translate(0, 10 + breathe)
  lg.scale(1.16)
  ch.back()
  ch.body()
  col(ch.skinD); lg.rectangle("fill", -8, 22, 16, 18)
  lg.push()
  lg.translate(0, 34); lg.rotate(tiltA); lg.translate(0, -34)
  drawFace(self)
  ch.front()
  ch.hair()
  lg.pop()
  lg.pop()
  -- vignette
  lg.setLineWidth(10)
  col({ 0, 0, 0 }, 0.18); lg.ellipse("line", 0, 0, 58, 68)
  lg.setStencilTest()

  -- gilded frame
  lg.setLineWidth(6); col(P.goldD); lg.ellipse("line", 0, 0, 62, 72)
  lg.setLineWidth(3.5); col(P.gold); lg.ellipse("line", 0, 0, 62, 72)
  lg.setLineWidth(1); col(P.goldL); lg.ellipse("line", 0, 0, 59, 69)
  col(P.gold); lg.circle("fill", 0, -73, 5)
  col(P.red); lg.circle("fill", 0, -73, 2.5)
  for _, a in ipairs({ math.pi * 0.25, math.pi * 0.75, math.pi * 1.25, math.pi * 1.75 }) do
    col(P.gold); lg.circle("fill", math.cos(a) * 62, math.sin(a) * 72, 2.6)
  end
  lg.pop()
end

-- Name plaque under a portrait drawn at cx, cy with width w
function Portrait:drawPlaque(cx, cy, w, sub)
  local pf = UI.phoneFactor
  local y = cy + w * 7 / 12 + 4
  local nameSize = math.floor(17 + 5 * pf + 0.5)
  local subSize = math.floor(13 + 4 * pf + 0.5)
  local h = math.floor(26 + 6 * pf + 0.5)
  local pw = math.max(w * 1.15, UI.textWidth(self.char.name, nameSize) + 28)
  lg.setColor(0, 0, 0, 0.3); lg.rectangle("fill", cx - pw / 2 + 2, y + 3, pw, h, 5, 5)
  col(P.redD); lg.rectangle("fill", cx - pw / 2, y, pw, h, 5, 5)
  lg.setLineWidth(1.5); col(P.gold); lg.rectangle("line", cx - pw / 2 + 2, y + 2, pw - 4, h - 4, 4, 4)
  lg.setLineWidth(1)
  UI.text(self.char.name, cx - pw / 2, y + math.floor((h - UI.textHeight(nameSize)) / 2 + 0.5), nameSize, UI.CREAM, "center", pw, true)
  if sub then UI.text(sub, cx - 130, y + h + 4, subSize, UI.DIM, "center", 260) end
end

-- Speech bubble. (x, y) = top-left; tail points at (tx, ty). alignRight: x is the right edge.
-- The tail leaves from the top or bottom edge, or from a side when ty is level with the bubble.
-- Table talk is drawn on pale gold paper so it stands out from idle quips.
function Portrait:drawBubble(x, y, tx, ty, alignRight)
  local b = self.bubble
  if not b then return end
  local a = math.min(1, b.t * 6, (b.dur - b.t) * 3)
  if a <= 0 then return end
  local size = math.floor(16 + 5 * UI.phoneFactor + 0.5)
  local bw = UI.textWidth(b.text, size) + 26
  local bh = UI.textHeight(size) + 14
  if alignRight then x = x - bw end
  x = math.max(UI.left + 12, math.min(UI.right - bw - 12, x))
  y = math.max(UI.top + 12, math.min(UI.bottom - bh - 12, y))
  local paper = b.talk and { 1.0, 0.92, 0.66 } or { 0.98, 0.95, 0.86 }
  local pop = 0.9 + 0.1 * math.min(1, b.t * 8)
  lg.push()
  lg.translate(tx, ty); lg.scale(pop); lg.translate(-tx, -ty)
  lg.setColor(0, 0, 0, 0.25 * a)
  lg.rectangle("fill", x + 2, y + 4, bw, bh, 10, 10)
  -- tail: base points (b1, b2) on the bubble edge, inset base (i1, i2) to hide the seam
  local b1x, b1y, b2x, b2y, i1x, i1y, i2x, i2y, dx, dy
  if ty >= y and ty <= y + bh then
    local side = (tx < x) and x or (x + bw)
    local s = (tx < x) and 1 or -1
    local cy = math.max(y + 10, math.min(y + bh - 10, ty))
    b1x, b1y, b2x, b2y = side, cy - 7, side, cy + 7
    i1x, i1y, i2x, i2y = side + s * 1.5, cy - 5.5, side + s * 1.5, cy + 5.5
    dx, dy = s * 2, 0
  else
    local bx = math.max(x + 14, math.min(x + bw - 14, tx))
    local by = (ty < y) and y or (y + bh)
    local s = (ty < y) and 1 or -1
    b1x, b1y, b2x, b2y = bx - 8, by, bx + 8, by
    i1x, i1y, i2x, i2y = bx - 6.5, by + s * 1.5, bx + 6.5, by + s * 1.5
    dx, dy = 0, s * 2
  end
  lg.setColor(paper[1], paper[2], paper[3], a)
  lg.polygon("fill", b1x, b1y, b2x, b2y, tx, ty)
  lg.rectangle("fill", x, y, bw, bh, 10, 10)
  lg.setColor(0.52, 0.36, 0.06, a)
  lg.setLineWidth(b.talk and 2.2 or 1.5)
  lg.rectangle("line", x, y, bw, bh, 10, 10)
  lg.setColor(paper[1], paper[2], paper[3], a)
  lg.polygon("fill", i1x, i1y, i2x, i2y, tx + dx, ty + dy)
  lg.setColor(0.52, 0.36, 0.06, a)
  lg.line(b1x, b1y, tx, ty, b2x, b2y)
  lg.setLineWidth(1)
  UI.text(b.text, x, y + 7, size, { 0.22, 0.14, 0.08, a }, "center", bw)
  lg.pop()
end

return Portrait
