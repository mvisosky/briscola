-- Procedurally synthesized card sounds: shuffle riffle, deal swish, card snap.
local Sfx = {}

local RATE = 44100
local pools = {}
local SETTINGS = "settings.txt"
Sfx.muted = false
Sfx.volume = 1 -- master sound-effect level, set from Options

-- fixed seed, so the sounds are synthesized identically every run
local rng = love.math.newRandomGenerator(1234)
local function noise() return rng:random() * 2 - 1 end

-- Highpass then lowpass a sample buffer in place (simple one-pole filters).
local function bandpass(buf, hpA, lpA)
  local hp, prevX, lp = 0, 0, 0
  for i = 1, #buf do
    local x = buf[i]
    hp = hpA * (hp + x - prevX)
    prevX = x
    lp = lp + (hp - lp) * lpA
    buf[i] = lp
  end
end

local function toSoundData(buf, gain)
  -- normalize to a target peak so every sound sits at a consistent level
  local peak = 0.0001
  for i = 1, #buf do local a = math.abs(buf[i]); if a > peak then peak = a end end
  local k = (gain or 0.8) / peak
  local sd = love.sound.newSoundData(#buf, RATE, 16, 1)
  for i = 1, #buf do
    local v = buf[i] * k
    if v > 1 then v = 1 elseif v < -1 then v = -1 end
    sd:setSample(i - 1, v)
  end
  return sd
end

-- silent sample buffer `dur` seconds long
local function zeros(dur)
  local b = {}
  for i = 1, math.floor(dur * RATE) do b[i] = 0 end
  return b
end

-- Add a short noise "click" (one card edge hitting another) into buf at time t.
local function addClick(buf, t, amp, decay, len)
  local start = math.floor(t * RATE) + 1
  local n = math.floor((len or 0.02) * RATE)
  for j = 0, n - 1 do
    local i = start + j
    if i > #buf then break end
    buf[i] = buf[i] + noise() * amp * math.exp(-(j / RATE) * decay)
  end
end

---------------------------------------------------------------- sounds
-- A card slapped onto the felt: bright noise snap plus a soft low thump.
local function makePlay()
  local buf = zeros(0.2)
  for i = 1, #buf do
    local t = (i - 1) / RATE
    local env = math.min(1, t / 0.0015) * math.exp(-t * 42)
    buf[i] = noise() * env
  end
  bandpass(buf, 0.86, 0.45)
  for i = 1, #buf do
    local t = (i - 1) / RATE
    buf[i] = buf[i] + math.sin(2 * math.pi * 120 * t) * math.exp(-t * 55) * 0.35
  end
  return toSoundData(buf, 0.75)
end

-- A card sliding off the deck: soft rising swish ending in a light tap.
local function makeDeal()
  local buf = zeros(0.14)
  for i = 1, #buf do
    local t = (i - 1) / RATE
    local env
    if t < 0.05 then env = (t / 0.05) ^ 2 else env = math.exp(-(t - 0.05) * 38) end
    buf[i] = noise() * env * 0.5
  end
  addClick(buf, 0.085, 0.9, 260, 0.03)
  bandpass(buf, 0.93, 0.30)
  return toSoundData(buf, 0.55)
end

-- A riffle shuffle: a run of card-edge clicks, then the "bridge" cascade.
local function makeShuffle()
  local buf = zeros(1.35)
  -- riffle: ~48 clicks, speeding up through the middle
  local t = 0.04
  for k = 1, 48 do
    local p = k / 48
    local amp = 0.35 + rng:random() * 0.35
    addClick(buf, t, amp, 420, 0.015)
    t = t + 0.022 - 0.010 * math.sin(p * math.pi) + rng:random() * 0.004
  end
  -- airy bed under the riffle
  for i = 1, math.floor(0.85 * RATE) do
    local tt = (i - 1) / RATE
    buf[i] = buf[i] + noise() * 0.06 * math.sin(math.min(1, tt / 0.85) * math.pi)
  end
  -- bridge: dense purring cascade that fades out
  local bt = 0.92
  while bt < 1.3 do
    local p = (bt - 0.92) / 0.38
    addClick(buf, bt, 0.45 * (1 - p) + 0.05, 600, 0.01)
    bt = bt + 0.0055 + rng:random() * 0.002
  end
  bandpass(buf, 0.90, 0.40)
  return toSoundData(buf, 0.6)
end

---------------------------------------------------------------- playback
-- several copies of one sound, so quick repeats can overlap
local function pool(sd, n)
  local p = { idx = 0 }
  local base = love.audio.newSource(sd, "static")
  p[1] = base
  for i = 2, n do p[i] = base:clone() end
  return p
end

-- synthesize the sounds and restore the saved mute setting
function Sfx.load()
  if not love.audio then return end
  pools.play = pool(makePlay(), 4)
  pools.deal = pool(makeDeal(), 6)
  pools.shuffle = pool(makeShuffle(), 1)
  if love.filesystem.getInfo(SETTINGS) then
    local s = love.filesystem.read(SETTINGS) or ""
    Sfx.muted = s:find("muted") ~= nil
  end
end

-- name: "play" | "deal" | "shuffle"; volume 0..1 (default 1)
function Sfx.play(name, volume)
  local p = pools[name]
  if not p or Sfx.muted or Sfx.volume <= 0 then return end
  p.idx = p.idx % #p + 1
  local src = p[p.idx]
  src:stop()
  src:setVolume((volume or 1) * Sfx.volume)
  src:setPitch(1 + (love.math.random() - 0.5) * 0.12) -- slight variation so repeats don't sound robotic
  src:play()
end

-- mute stops all audio at once; the choice is saved
function Sfx.toggleMute()
  Sfx.muted = not Sfx.muted
  if Sfx.muted then love.audio.stop() end
  pcall(love.filesystem.write, SETTINGS, Sfx.muted and "muted" or "sound")
end

return Sfx
