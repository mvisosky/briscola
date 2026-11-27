-- Procedural background music: a slow, warm, slightly woozy lounge loop in D minor.
-- Original composition generated live: detuned pads with "tape wobble", FM electric
-- piano, soft bass, a light swung beat and an occasional improvised melody with echo.
-- Audio is synthesized a chunk at a time into a QueueableSource, so there is no load delay.
local Music = {}

local RATE = 44100
local CHUNK = 2048
local NBUF = 8 -- ~0.37 s of audio queued ahead
local BPM = 72
local SPB = RATE * 60 / BPM -- samples per beat
local EIGHTH = SPB / 2
local SWING = 0.30          -- off-beat eighths are pushed late by this fraction

local BASE_VOLUME = 0.42
local FILE = "music.txt"

local floor, exp, abs, min = math.floor, math.exp, math.abs, math.min

---------------------------------------------------------------- wavetables
local TN = 4096
local SIN, SAW = {}, {}
for i = 0, TN do
  local x = i / TN
  SIN[i] = math.sin(2 * math.pi * x)
  local s = 0
  for h = 1, 10 do s = s + math.sin(2 * math.pi * h * x) / h * (1 - (h - 1) / 12) end
  SAW[i] = s * 0.55 -- soft, band-limited saw: warm rather than buzzy
end

local function tab(t, ph) -- ph in [0, 1)
  local f = ph * TN
  local i = floor(f)
  return t[i] + (t[i + 1] - t[i]) * (f - i)
end

local function mtof(n) return 440 * 2 ^ ((n - 69) / 12) end

---------------------------------------------------------------- harmony
-- 8-bar progression in D minor (rootless jazz voicings; bass carries the root)
local PROG = {
  { root = 38, notes = { 53, 57, 60, 64 } }, -- Dm9
  { root = 43, notes = { 58, 62, 65, 69 } }, -- Gm9
  { root = 36, notes = { 52, 55, 57, 62 } }, -- C6/9
  { root = 45, notes = { 55, 59, 61, 66 } }, -- A13
  { root = 38, notes = { 53, 57, 60, 64 } }, -- Dm9
  { root = 46, notes = { 57, 62, 65, 69 } }, -- Bbmaj7
  { root = 43, notes = { 53, 58, 62, 65 } }, -- Gm7
  { root = 45, notes = { 55, 58, 61, 64 } }, -- A7(b9)
}
local SCALE = { 62, 64, 65, 67, 69, 72, 74, 76 } -- D dorian-pentatonic flavour for melody
local EP_PATTERNS = { { 2, 5 }, { 1, 4 }, { 3, 6 }, { 2, 4, 7 }, { 0, 3 }, { 5 }, { 3, 7 } }

---------------------------------------------------------------- synth state
local rng
local voices
local clock, step, nextStepAt
local melody -- [absolute step] = { note, len }
local wph1, wph2
local noiseSeed
local dlL, dlR, dSize, dIdx, fbL, fbR
local mLpL, mLpR

local function reset()
  rng = love.math.newRandomGenerator(os.time())
  voices = {}
  clock, step, nextStepAt = 0, 0, 0
  melody = {}
  wph1, wph2 = 0, 0
  noiseSeed = 12345
  dSize = floor(SPB * 0.75) -- dotted-eighth ping-pong echo
  dlL, dlR = {}, {}
  for i = 0, dSize - 1 do dlL[i], dlR[i] = 0, 0 end
  dIdx, fbL, fbR = 0, 0, 0
  mLpL, mLpR = 0, 0
end

local function stepTime(k)
  local t = k * EIGHTH
  if k % 2 == 1 then t = t + SWING * EIGHTH end
  return floor(t)
end

-- kinds: 1 pad, 2 electric piano, 3 bass, 4 lead, 5 kick, 6 hat, 7 rim
local function add(v)
  v.age = -(v.delay or 0) -- negative age = humanized late start
  v.env = v.env or 0
  local pan = v.pan or 0
  v.pl, v.pr = math.sqrt(0.5 - pan * 0.5), math.sqrt(0.5 + pan * 0.5)
  voices[#voices + 1] = v
end

local function jitter() return floor(rng:random() * 0.012 * RATE) end -- up to 12 ms late

---------------------------------------------------------------- composition
local function makeMotif(startIdx)
  -- one bar (8 eighths) of melody: list of { pos, scaleIdx, len }
  local m, pos, idx = {}, 0, startIdx
  while pos < 8 do
    if rng:random() < 0.55 then
      local len = ({ 1, 1, 2, 2, 3 })[rng:random(5)]
      m[#m + 1] = { pos = pos, idx = idx, len = len }
      idx = math.max(1, math.min(#SCALE, idx + ({ -2, -1, -1, 1, 1, 2 })[rng:random(6)]))
      pos = pos + len
    else
      pos = pos + 1
    end
  end
  return m
end

local function writeMotif(m, barStep, shift)
  for _, n in ipairs(m) do
    local idx = math.max(1, math.min(#SCALE, n.idx + shift))
    melody[barStep + n.pos] = { SCALE[idx], n.len }
  end
end

-- 4-bar phrase: motif, motif varied, new motif, long resolving note
local function composePhrase(firstStep)
  local a = makeMotif(rng:random(3, 6))
  writeMotif(a, firstStep, 0)
  writeMotif(a, firstStep + 8, ({ -1, 1, 2 })[rng:random(3)])
  writeMotif(makeMotif(rng:random(2, 7)), firstStep + 16, 0)
  melody[firstStep + 24 + rng:random(0, 1)] = { ({ 69, 64, 74 })[rng:random(3)], 5 }
end

local function fireStep(k)
  local bar, pos = floor(k / 8), k % 8
  local cyc = bar % 32 -- 32-bar arrangement
  local chord = PROG[bar % 8 + 1]
  local drums = cyc >= 8 and cyc < 28
  local kickOn = drums and cyc < 24
  local melodic = (cyc >= 12 and cyc < 16) or (cyc >= 20 and cyc < 24) or cyc >= 28

  if pos == 0 then
    -- pads: crossfade to the new chord
    for _, v in ipairs(voices) do if v.kind == 1 then v.rel = true end end
    for j, n in ipairs(chord.notes) do
      for side = -1, 1, 2 do
        local f = mtof(n) * (1 + side * 0.0035) -- ±6 cents detune, spread in stereo
        add({ kind = 1, inc = f / RATE, ph = rng:random(), amp = 0.055, pan = side * 0.6,
          att = 1 / (0.9 * RATE), relMul = exp(-1 / (0.7 * RATE)), lp = 0, delay = j * 40 })
      end
    end
    -- bass root
    add({ kind = 3, inc = mtof(chord.root) / RATE, ph = 0, amp = 0.30, len = floor(SPB * 2.3),
      delay = jitter() })
    -- choose this bar's electric piano rhythm
    Music.epPattern = EP_PATTERNS[rng:random(#EP_PATTERNS)]
    if melodic and (cyc % 4 == 0) then composePhrase(k) end
  end

  -- bass movement
  if pos == 5 and rng:random() < 0.7 then
    add({ kind = 3, inc = mtof(chord.root + 7) / RATE, ph = 0, amp = 0.22, len = floor(SPB * 0.7), delay = jitter() })
  elseif pos == 7 and rng:random() < 0.4 then
    local nextRoot = PROG[(bar + 1) % 8 + 1].root
    local approach = nextRoot + (rng:random() < 0.5 and -1 or 1)
    add({ kind = 3, inc = mtof(approach) / RATE, ph = 0, amp = 0.18, len = floor(SPB * 0.4), delay = jitter() })
  end

  -- electric piano comping (sparser in the intro)
  for _, p in ipairs(Music.epPattern or {}) do
    if p == pos and (cyc >= 4 or rng:random() < 0.5) then
      local vel = 0.06 + rng:random() * 0.05
      local strum = jitter()
      for j, n in ipairs(chord.notes) do
        add({ kind = 2, inc = mtof(n + 12) / RATE, pc = 0, pm = 0, amp = vel, env = 0,
          decMul = exp(-1 / (1.3 * RATE)), idx = 1.6, idxMul = exp(-1 / (0.18 * RATE)),
          pan = (j - 2.5) * 0.25, delay = strum + j * 70 })
      end
    end
  end

  -- drums: soft and swung
  if drums then
    if kickOn and (pos == 0 or (pos == 5 and rng:random() < 0.6) or (pos == 3 and rng:random() < 0.3)) then
      add({ kind = 5, ph = 0, amp = pos == 0 and 0.42 or 0.28, delay = jitter() })
    end
    if pos == 2 or pos == 6 then
      add({ kind = 7, amp = 0.055, pan = -0.2, lp = 0, hp = 0, prev = 0, ph = 0, delay = jitter() })
    end
    add({ kind = 6, amp = (pos % 2 == 0) and 0.030 or 0.020, pan = 0.35, hp = 0, prev = 0, delay = jitter() })
  end

  -- melody
  local m = melody[k]
  if m then
    melody[k] = nil
    add({ kind = 4, inc = mtof(m[1]) / RATE, ph = 0, amp = 0.13, len = floor(m[2] * EIGHTH * 0.92),
      pan = 0.1, delay = jitter() })
  end
end

---------------------------------------------------------------- render
-- Fill n stereo frames into out(i, l, r).
local function render(n, out)
  local voices = voices
  for i = 0, n - 1 do
    if clock >= nextStepAt then
      fireStep(step)
      step = step + 1
      nextStepAt = stepTime(step)
    end

    -- slow "tape" wobble + faint flutter applied to the pitched voices
    wph1 = wph1 + 0.31 / RATE; if wph1 >= 1 then wph1 = wph1 - 1 end
    wph2 = wph2 + 5.3 / RATE; if wph2 >= 1 then wph2 = wph2 - 1 end
    local wob = 1 + 0.0028 * tab(SIN, wph1) + 0.0006 * tab(SIN, wph2)

    local L, R, send = 0, 0, 0
    local j = 1
    while j <= #voices do
      local v = voices[j]
      local age = v.age
      v.age = age + 1
      local s, dead = 0, false
      if age >= 0 then
        local kind = v.kind
        if kind == 1 then -- pad
          local env = v.env
          if v.rel then env = env * v.relMul; dead = env < 1e-4
          else env = env + v.att; if env > 1 then env = 1 end end
          v.env = env
          local ph = v.ph + v.inc * wob; if ph >= 1 then ph = ph - 1 end
          v.ph = ph
          local lp = v.lp + (tab(SAW, ph) - v.lp) * 0.10 -- darken
          v.lp = lp
          s = lp * env * v.amp
        elseif kind == 2 then -- FM electric piano
          local a = min(1, age / 130)
          local env = (v.env == 0 and 1 or v.env)
          env = env * v.decMul
          v.env = env
          v.idx = v.idx * v.idxMul
          local pm = v.pm + v.inc * wob; if pm >= 1 then pm = pm - 1 end
          v.pm = pm
          local pc = v.pc + v.inc * wob; if pc >= 1 then pc = pc - 1 end
          v.pc = pc
          local p = pc + (0.18 + v.idx * 0.25) * tab(SIN, pm)
          p = p - floor(p)
          s = tab(SIN, p) * env * a * v.amp
          dead = env < 2e-3
          send = send + s * 0.25
        elseif kind == 3 then -- bass
          local env = v.env
          if age < 350 then env = age / 350
          elseif age < v.len then env = exp(-(age - 350) / (0.9 * RATE))
          else env = env * 0.9997 end
          v.env = env
          local ph = v.ph + v.inc; if ph >= 1 then ph = ph - 1 end
          v.ph = ph
          local p2 = ph * 2; if p2 >= 1 then p2 = p2 - 1 end
          s = (tab(SIN, ph) + 0.22 * tab(SIN, p2)) * env * v.amp
          dead = age > v.len and env < 1e-3
        elseif kind == 4 then -- lead
          local env
          if age < 1800 then env = age / 1800
          elseif age < v.len then env = 1
          else env = v.env * 0.99975 end
          v.env = env
          local vib = 1 + 0.0045 * tab(SIN, (age / RATE * 5.2) % 1) * min(1, age / (0.3 * RATE))
          local ph = v.ph + v.inc * wob * vib; if ph >= 1 then ph = ph - 1 end
          v.ph = ph
          s = (tab(SIN, ph) * 0.88 + tab(SAW, ph) * 0.10) * env * v.amp
          dead = age > v.len and env < 1e-3
          send = send + s * 0.55
        elseif kind == 5 then -- kick
          local t = age / RATE
          local f = 46 + 75 * exp(-t * 32)
          local ph = v.ph + f / RATE; if ph >= 1 then ph = ph - 1 end
          v.ph = ph
          s = tab(SIN, ph) * exp(-t * 9) * v.amp
          dead = t > 0.5
        else -- 6 hat, 7 rim: filtered noise
          noiseSeed = (noiseSeed * 1103515245 + 12345) % 2147483648
          local nz = noiseSeed / 1073741824 - 1
          local t = age / RATE
          local hp = 0.92 * (v.hp + nz - v.prev)
          v.prev = nz; v.hp = hp
          if kind == 6 then
            s = hp * exp(-t * 75) * v.amp
            dead = t > 0.12
          else
            local lp = v.lp + (hp - v.lp) * 0.25
            v.lp = lp
            local ph = v.ph + 1750 / RATE; if ph >= 1 then ph = ph - 1 end
            v.ph = ph
            s = (lp * 1.6 + tab(SIN, ph) * 0.35) * exp(-t * 45) * v.amp
            dead = t > 0.2
          end
        end
        L = L + s * v.pl
        R = R + s * v.pr
      end
      if dead then
        voices[j] = voices[#voices]
        voices[#voices] = nil
      else
        j = j + 1
      end
    end

    -- ping-pong echo with darkened feedback
    local eL, eR = dlL[dIdx], dlR[dIdx]
    fbL = fbL + (eR - fbL) * 0.35
    fbR = fbR + (eL - fbR) * 0.35
    dlL[dIdx] = send + fbL * 0.38
    dlR[dIdx] = fbR * 0.38
    dIdx = dIdx + 1; if dIdx >= dSize then dIdx = 0 end
    L = L + eL * 0.55
    R = R + eR * 0.55

    -- master: gentle low-pass and soft saturation for warmth
    mLpL = mLpL + (L - mLpL) * 0.45
    mLpR = mLpR + (R - mLpR) * 0.45
    local oL = mLpL * 1.5; oL = oL / (1 + abs(oL))
    local oR = mLpR * 1.5; oR = oR / (1 + abs(oR))
    out(i, oL, oR)
    clock = clock + 1
  end
end

---------------------------------------------------------------- playback
local source, sd, ptr
local volume, target = 0, 0
Music.enabled = true
Music.volume = 1 -- master music level, set from Options

local function writer()
  if ptr then
    return function(i, l, r)
      ptr[2 * i] = floor(l * 32000)
      ptr[2 * i + 1] = floor(r * 32000)
    end
  end
  return function(i, l, r)
    sd:setSample(i, 1, l)
    sd:setSample(i, 2, r)
  end
end
local write

function Music.load()
  if not love.audio then return end
  reset()
  source = love.audio.newQueueableSource(RATE, 16, 2, NBUF)
  sd = love.sound.newSoundData(CHUNK, RATE, 16, 2)
  local okFfi, ffi = pcall(require, "ffi")
  if okFfi and sd.getFFIPointer then
    ptr = ffi.cast("int16_t*", sd:getFFIPointer())
  end
  write = writer()
  if love.filesystem.getInfo(FILE) then
    Music.enabled = (love.filesystem.read(FILE) or ""):find("off") == nil
  end
end

-- fade the music in (true) or out (false)
function Music.setPlaying(on) target = on and 1 or 0 end

function Music.toggle()
  Music.enabled = not Music.enabled
  pcall(love.filesystem.write, FILE, Music.enabled and "on" or "off")
end

-- `muted`: global sound mute (sound effects key)
function Music.update(dt, muted)
  if not source then return end
  local goal = (Music.enabled and not muted and Music.volume > 0) and target or 0
  local rate = goal > volume and 0.5 or 1.2 -- slow fade in, quicker fade out
  if volume < goal then volume = math.min(goal, volume + dt * rate)
  elseif volume > goal then volume = math.max(goal, volume - dt * rate) end

  if volume <= 0 then
    if source:isPlaying() then source:pause() end
    return
  end
  source:setVolume(volume * BASE_VOLUME * Music.volume)
  while source:getFreeBufferCount() > 0 do
    render(CHUNK, write)
    source:queue(sd)
  end
  if not source:isPlaying() then source:play() end
end

-- Dev: render `seconds` of music offline into a WAV in the save folder; returns stats.
function Music.renderWav(name, seconds)
  reset()
  local n = floor(seconds * RATE)
  local data = love.sound.newSoundData(n, RATE, 16, 2)
  local peak, sum = 0, 0
  local t0 = love.timer.getTime()
  render(n, function(i, l, r)
    data:setSample(i, 1, l); data:setSample(i, 2, r)
    local a = math.max(abs(l), abs(r))
    if a > peak then peak = a end
    sum = sum + l * l
  end)
  local secs = love.timer.getTime() - t0
  -- WAV header + PCM
  local function u32(x) return string.char(x % 256, floor(x / 256) % 256, floor(x / 65536) % 256, floor(x / 16777216) % 256) end
  local function u16(x) return string.char(x % 256, floor(x / 256) % 256) end
  local bytes = n * 4
  local hdr = "RIFF" .. u32(36 + bytes) .. "WAVEfmt " .. u32(16) .. u16(1) .. u16(2) .. u32(RATE) ..
    u32(RATE * 4) .. u16(4) .. u16(16) .. "data" .. u32(bytes)
  love.filesystem.write(name, hdr .. data:getString())
  reset()
  return { renderSeconds = secs, peak = peak, rms = math.sqrt(sum / n) }
end

return Music
