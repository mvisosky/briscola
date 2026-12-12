-- Procedural background music: a small book of warm, slightly woozy "elevator music" songs.
-- Original compositions generated live: detuned pads with "tape wobble", FM electric
-- piano, soft bass, light drums and an occasional improvised melody with echo.
-- Each song (a STYLES entry) sets the tempo, metre, groove, chords and melody scale;
-- a new song is picked at random whenever a match starts (Music.newSong).
-- Audio is synthesized a chunk at a time into a QueueableSource, so there is no load delay.
local Music = {}

local RATE = 44100
local CHUNK = 2048
local NBUF = 8 -- ~0.37 s of audio queued ahead

local BASE_VOLUME = 0.42
local FILE = "music.txt"

local floor, exp, abs, min = math.floor, math.exp, math.abs, math.min

---------------------------------------------------------------- wavetables
-- one cycle of each waveform, precomputed; index TN repeats index 0 for interpolation
local TN = 4096
local SIN, SAW = {}, {}
for i = 0, TN do
  local x = i / TN
  SIN[i] = math.sin(2 * math.pi * x)
  local s = 0
  for h = 1, 10 do s = s + math.sin(2 * math.pi * h * x) / h * (1 - (h - 1) / 12) end
  SAW[i] = s * 0.55 -- soft, band-limited saw: warm rather than buzzy
end

-- read a wavetable with linear interpolation
local function tab(t, ph) -- ph in [0, 1)
  local f = ph * TN
  local i = floor(f)
  return t[i] + (t[i + 1] - t[i]) * (f - i)
end

---------------------------------------------------------------- songs
-- prog: 8 bars of rootless jazz voicings (the bass carries the root; minor = minor third)
-- ep: electric-piano comping rhythms, as eighth-note positions within the bar
-- bass / drums: groove names handled in fireStep; lead: "sine" or "vibes"
local STYLES = {
  {
    name = "Lounge in D minor", bpm = 72, beats = 4, swing = 0.30, echo = 0.75,
    bass = "lounge", drums = "lounge", lead = "sine", epDecay = 1.3,
    prog = {
      { root = 38, notes = { 53, 57, 60, 64 } }, -- Dm9
      { root = 43, notes = { 58, 62, 65, 69 } }, -- Gm9
      { root = 36, notes = { 52, 55, 57, 62 } }, -- C6/9
      { root = 45, notes = { 55, 59, 61, 66 } }, -- A13
      { root = 38, notes = { 53, 57, 60, 64 } }, -- Dm9
      { root = 46, notes = { 57, 62, 65, 69 } }, -- Bbmaj7
      { root = 43, notes = { 53, 58, 62, 65 } }, -- Gm7
      { root = 45, notes = { 55, 58, 61, 64 } }, -- A7(b9)
    },
    scale = { 62, 64, 65, 67, 69, 72, 74, 76 }, -- D dorian-pentatonic flavour
    endings = { 69, 64, 74 },
    ep = { { 2, 5 }, { 1, 4 }, { 3, 6 }, { 2, 4, 7 }, { 0, 3 }, { 5 }, { 3, 7 } },
  },
  {
    name = "Bossa in F", gain = 0.78, bpm = 118, beats = 4, swing = 0, echo = 0.75,
    bass = "bossa", drums = "bossa", lead = "vibes", epDecay = 0.7,
    prog = {
      { root = 41, notes = { 57, 60, 64, 67 } }, -- Fmaj9
      { root = 43, notes = { 58, 62, 65, 69 } }, -- Gm9
      { root = 45, notes = { 60, 64, 67, 71 } }, -- Am9
      { root = 38, notes = { 54, 57, 60, 63 } }, -- D7(b9)
      { root = 43, notes = { 58, 62, 65, 69 } }, -- Gm9
      { root = 36, notes = { 52, 58, 62, 67 } }, -- C9
      { root = 41, notes = { 53, 57, 60, 64 } }, -- Fmaj7
      { root = 36, notes = { 53, 58, 62, 67 } }, -- C9sus
    },
    scale = { 65, 67, 69, 72, 74, 77, 79, 81 }, -- F major pentatonic
    endings = { 69, 72, 77 },
    ep = { { 1, 3, 6 }, { 0, 3, 5 }, { 2, 5 }, { 1, 4, 6 }, { 0, 3, 6 } },
  },
  {
    name = "Waltz in G", gain = 0.77, bpm = 126, beats = 3, swing = 0.28, echo = 1,
    bass = "waltz", drums = "waltz", lead = "vibes", epDecay = 1.0,
    prog = {
      { root = 43, notes = { 54, 57, 59, 62 } }, -- Gmaj9
      { root = 40, notes = { 55, 59, 62, 66 } }, -- Em9
      { root = 45, notes = { 55, 59, 60, 64 } }, -- Am9
      { root = 38, notes = { 54, 59, 60, 64 } }, -- D13
      { root = 47, notes = { 54, 57, 62, 64 } }, -- Bm11
      { root = 40, notes = { 56, 59, 62, 65 } }, -- E7(b9)
      { root = 45, notes = { 55, 60, 64, 67 } }, -- Am7
      { root = 38, notes = { 55, 60, 62, 64 } }, -- D9sus
    },
    scale = { 62, 64, 67, 69, 71, 74, 76, 79 }, -- G major pentatonic
    endings = { 67, 71, 74 },
    ep = { { 2, 4 }, { 2, 5 }, { 3 }, { 1, 4 }, { 2, 4, 5 } },
  },
  {
    name = "Easy swing in Bb", gain = 0.86, bpm = 100, beats = 4, swing = 0.36, echo = 0.667,
    bass = "walk", drums = "swing", lead = "sine", epDecay = 0.9,
    prog = {
      { root = 46, notes = { 57, 60, 62, 65 } },               -- Bbmaj9
      { root = 43, notes = { 53, 56, 59, 62 } },               -- G7(b9)
      { root = 36, notes = { 51, 55, 58, 62 }, minor = true }, -- Cm9
      { root = 41, notes = { 51, 55, 57, 62 } },               -- F13
      { root = 38, notes = { 53, 57, 60, 64 }, minor = true }, -- Dm9
      { root = 43, notes = { 53, 57, 59, 64 } },               -- G13
      { root = 36, notes = { 55, 58, 62, 63 }, minor = true }, -- Cm(add9)
      { root = 41, notes = { 51, 55, 57, 60 } },               -- F9
    },
    scale = { 62, 65, 67, 70, 72, 74, 77, 79 }, -- Bb major pentatonic
    endings = { 70, 74, 65 },
    ep = { { 0, 3 }, { 1, 4 }, { 3, 6 }, { 2, 7 }, { 5 }, { 3, 7 } },
  },
}
Music.STYLES = STYLES

---------------------------------------------------------------- synth state
local style, songIdx, transpose
local SPB, EIGHTH, SWING, STEPS -- samples per beat / eighth, swing amount, eighths per bar 
local GAIN -- per-song master level so every song sits at about the same loudness
local rng
local voices
local clock, step, nextStepAt
local melody -- [absolute step] = { note, len }
local epPattern
local wph1, wph2
local noiseSeed
local dlL, dlR, dSize, dIdx, fbL, fbR
local mLpL, mLpR

-- MIDI note number -> frequency in Hz, including the current key shift
local function mtof(n) return 440 * 2 ^ ((n + transpose - 69) / 12) end

-- Prepare the synth to play song `idx`, transposed by `shift` semitones, from the start.
local function reset(idx, shift)
  songIdx = idx or 1
  style = STYLES[songIdx]
  transpose = shift or 0
  SPB = RATE * 60 / style.bpm
  EIGHTH = SPB / 2
  SWING = style.swing
  STEPS = style.beats * 2
  GAIN = 1.5 * (style.gain or 1)
  rng = love.math.newRandomGenerator(os.time() + songIdx)
  voices = {}
  clock, step, nextStepAt = 0, 0, 0
  melody = {}
  epPattern = nil
  wph1, wph2 = 0, 0
  noiseSeed = 12345
  dSize = floor(SPB * style.echo) -- ping-pong echo
  dlL, dlR = {}, {}
  for i = 0, dSize - 1 do dlL[i], dlR[i] = 0, 0 end
  dIdx, fbL, fbR = 0, 0, 0
  mLpL, mLpR = 0, 0
end

-- sample position of eighth-note step k; off-beats are delayed by the swing amount
local function stepTime(k)
  local t = k * EIGHTH
  if k % 2 == 1 then t = t + SWING * EIGHTH end
  return floor(t)
end

-- kinds: 1 pad, 2 electric piano, 3 bass, 4 lead, 5 kick, 6 hat, 7 rim
-- start a new voice (one sounding note or drum hit) with an equal-power stereo pan
local function add(v)
  v.age = -(v.delay or 0) -- negative age = humanized late start
  v.env = v.env or 0
  local pan = v.pan or 0
  v.pl, v.pr = math.sqrt(0.5 - pan * 0.5), math.sqrt(0.5 + pan * 0.5)
  voices[#voices + 1] = v
end

local function jitter() return floor(rng:random() * 0.012 * RATE) end -- up to 12 ms late

---------------------------------------------------------------- composition
-- Random one-bar melody: a walk over the song's scale with some rests.
local function makeMotif(startIdx)
  -- one bar of melody: list of { pos, scaleIdx, len }
  local scale = style.scale
  local m, pos, idx = {}, 0, startIdx
  while pos < STEPS do
    if rng:random() < 0.55 then
      local len = ({ 1, 1, 2, 2, 3 })[rng:random(5)]
      m[#m + 1] = { pos = pos, idx = idx, len = len }
      idx = math.max(1, math.min(#scale, idx + ({ -2, -1, -1, 1, 1, 2 })[rng:random(6)]))
      pos = pos + len
    else
      pos = pos + 1
    end
  end
  return m
end

-- schedule a motif at `barStep`, moved up or down the scale by `shift`
local function writeMotif(m, barStep, shift)
  local scale = style.scale
  for _, n in ipairs(m) do
    local idx = math.max(1, math.min(#scale, n.idx + shift))
    melody[barStep + n.pos] = { scale[idx], n.len }
  end
end

-- 4-bar phrase: motif, motif varied, new motif, long resolving note
local function composePhrase(firstStep)
  local a = makeMotif(rng:random(3, 6))
  writeMotif(a, firstStep, 0)
  writeMotif(a, firstStep + STEPS, ({ -1, 1, 2 })[rng:random(3)])
  writeMotif(makeMotif(rng:random(2, 7)), firstStep + 2 * STEPS, 0)
  local endings = style.endings
  melody[firstStep + 3 * STEPS + rng:random(0, 1)] = { endings[rng:random(#endings)], 5 }
end

-- bass note lasting `beats` beats
local function bassNote(note, amp, beats)
  add({ kind = 3, inc = mtof(note) / RATE, ph = 0, amp = amp, len = floor(SPB * beats), delay = jitter() })
end

-- bass patterns, one per groove; pos is the eighth-note position within the bar
local BASS = {
  lounge = function(pos, chord, nextRoot)
    if pos == 0 then bassNote(chord.root, 0.30, 2.3)
    elseif pos == 5 and rng:random() < 0.7 then bassNote(chord.root + 7, 0.22, 0.7)
    elseif pos == 7 and rng:random() < 0.4 then
      bassNote(nextRoot + (rng:random() < 0.5 and -1 or 1), 0.18, 0.4)
    end
  end,
  bossa = function(pos, chord) -- root ... fifth, fifth ... root
    if pos == 0 then bassNote(chord.root, 0.30, 1.4)
    elseif pos == 3 then bassNote(chord.root + 7, 0.20, 0.45)
    elseif pos == 4 then bassNote(chord.root + 7, 0.24, 1.4)
    elseif pos == 7 then bassNote(chord.root, 0.18, 0.45)
    end
  end,
  waltz = function(pos, chord, nextRoot)
    if pos == 0 then bassNote(chord.root, 0.30, 1.8)
    elseif pos == 4 and rng:random() < 0.75 then bassNote(chord.root + 7, 0.21, 0.9)
    elseif pos == 5 and rng:random() < 0.25 then bassNote(nextRoot - 1, 0.16, 0.4)
    end
  end,
  walk = function(pos, chord, nextRoot) -- a quiet walking line in quarter notes
    if pos == 0 then bassNote(chord.root, 0.27, 0.9)
    elseif pos == 2 then
      local third = chord.minor and 3 or 4
      bassNote(chord.root + (rng:random() < 0.6 and third or 2), 0.21, 0.9)
    elseif pos == 4 then bassNote(chord.root + (rng:random() < 0.7 and 7 or 5), 0.22, 0.9)
    elseif pos == 6 then bassNote(nextRoot + (rng:random() < 0.5 and -1 or 1), 0.19, 0.9)
    end
  end,
}

-- drum hits
local function kick(amp) add({ kind = 5, ph = 0, amp = amp, delay = jitter() }) end
local function rim(amp) add({ kind = 7, amp = amp, pan = -0.2, lp = 0, hp = 0, prev = 0, ph = 0, delay = jitter() }) end
local function hat(amp) add({ kind = 6, amp = amp, pan = 0.35, hp = 0, prev = 0, delay = jitter() }) end

-- drum patterns, one per groove
local DRUMS = {
  lounge = function(pos, bar, kickOn) -- soft and swung
    if kickOn and (pos == 0 or (pos == 5 and rng:random() < 0.6) or (pos == 3 and rng:random() < 0.3)) then
      kick(pos == 0 and 0.42 or 0.28)
    end
    if pos == 2 or pos == 6 then rim(0.055) end
    hat((pos % 2 == 0) and 0.030 or 0.020)
  end,
  bossa = function(pos, bar, kickOn) -- cross-stick clave over a shaker
    if kickOn and (pos == 0 or pos == 4) then kick(pos == 0 and 0.34 or 0.26)
    elseif kickOn and (pos == 3 or pos == 7) and rng:random() < 0.5 then kick(0.16) end
    local clave = (bar % 2 == 0) and { [0] = true, [3] = true, [6] = true } or { [2] = true, [4] = true }
    if clave[pos] then rim(0.05) end
    hat((pos % 2 == 0) and 0.022 or 0.016)
  end,
  waltz = function(pos, bar, kickOn) -- boom, tick, tick
    if kickOn and pos == 0 then kick(0.34) end
    if pos == 2 or pos == 4 then rim(0.042) end
    hat((pos % 2 == 0) and 0.026 or 0.016)
  end,
  swing = function(pos, bar, kickOn) -- ride "ding, ding-a ding", feathered kick
    if kickOn and (pos == 0 or pos == 4) then kick(pos == 0 and 0.24 or 0.18) end
    if pos == 2 or pos == 6 then rim(0.040) end
    if pos % 2 == 0 then hat(0.032) elseif pos == 3 or pos == 7 then hat(0.020) end
  end,
}

-- Sequencer: called once per eighth note to start the pads, bass, piano, drums and melody
-- that fall on step k.
local function fireStep(k)
  local bar, pos = floor(k / STEPS), k % STEPS
  local cyc = bar % 32 -- 32-bar arrangement
  local prog = style.prog
  local chord = prog[bar % #prog + 1]
  -- parts come and go over the cycle so the loop doesn't sound repetitive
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
    -- choose this bar's electric piano rhythm
    epPattern = style.ep[rng:random(#style.ep)]
    if melodic and (cyc % 4 == 0) then composePhrase(k) end
  end

  BASS[style.bass](pos, chord, prog[(bar + 1) % #prog + 1].root)

  -- electric piano comping (sparser in the intro)
  for _, p in ipairs(epPattern or {}) do
    if p == pos and (cyc >= 4 or rng:random() < 0.5) then
      local vel = 0.06 + rng:random() * 0.05
      local strum = jitter()
      for j, n in ipairs(chord.notes) do
        add({ kind = 2, inc = mtof(n + 12) / RATE, pc = 0, pm = 0, amp = vel, env = 0,
          decMul = exp(-1 / (style.epDecay * RATE)), idx = 1.6, idxMul = exp(-1 / (0.18 * RATE)),
          pan = (j - 2.5) * 0.25, delay = strum + j * 70 })
      end
    end
  end

  if drums then DRUMS[style.drums](pos, bar, kickOn) end

  -- melody
  local m = melody[k]
  if m then
    melody[k] = nil
    if style.lead == "vibes" then
      add({ kind = 4, vibes = true, inc = mtof(m[1]) / RATE, ph = 0, amp = 0.15,
        decMul = exp(-1 / ((0.45 + 0.25 * m[2]) * RATE)), pan = 0.15, delay = jitter() })
    else
      add({ kind = 4, inc = mtof(m[1]) / RATE, ph = 0, amp = 0.13, len = floor(m[2] * EIGHTH * 0.92),
        pan = 0.1, delay = jitter() })
    end
  end
end

---------------------------------------------------------------- render
-- Fill n stereo frames into out(i, l, r).
-- For each sample: run the sequencer, mix the active voices, then apply echo and mastering.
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
    -- synthesize each voice according to its kind; finished voices are swapped out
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
        elseif kind == 4 and v.vibes then -- vibraphone: struck, decaying, with tremolo
          local a = min(1, age / 90)
          local env = (v.env == 0 and 1 or v.env) * v.decMul
          v.env = env
          local trem = 1 - 0.22 * (0.5 + 0.5 * tab(SIN, (age / RATE * 5.5) % 1))
          local ph = v.ph + v.inc * wob; if ph >= 1 then ph = ph - 1 end
          v.ph = ph
          local p4 = ph * 4; p4 = p4 - floor(p4)
          s = (tab(SIN, ph) + 0.06 * tab(SIN, p4) * env) * env * a * trem * v.amp
          dead = env < 1e-3
          send = send + s * 0.5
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
          -- cheap linear congruential noise source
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
    local oL = mLpL * GAIN; oL = oL / (1 + abs(oL))
    local oR = mLpR * GAIN; oR = oR / (1 + abs(oR))
    out(i, oL, oR)
    clock = clock + 1
  end
end

---------------------------------------------------------------- playback
local source, sd, ptr
local volume, target = 0, 0
local pending -- { idx, shift }: next song, started once the current one has faded out
Music.enabled = true
Music.volume = 1 -- master music level, set from Options

-- Returns the function that stores a stereo frame in the playback buffer: through a raw
-- FFI pointer when available (faster), otherwise with setSample.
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

-- create the audio stream and restore the saved on/off setting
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

-- Pick a different song at random (and a slightly different key) for a new match.
-- If music is playing, the current song fades out first.
function Music.newSong()
  local idx = songIdx
  if #STYLES > 1 then
    repeat idx = love.math.random(#STYLES) until idx ~= songIdx
  end
  local shift = love.math.random(-2, 2)
  if source and volume > 0 then
    pending = { idx, shift }
  else
    pending = nil
    reset(idx, shift)
    if source then source:stop() end
  end
end

function Music.songName() return style and style.name end

-- fade the music in (true) or out (false)
function Music.setPlaying(on) target = on and 1 or 0 end

-- switch music on or off and remember the choice
function Music.toggle()
  Music.enabled = not Music.enabled
  pcall(love.filesystem.write, FILE, Music.enabled and "on" or "off")
end

-- `muted`: global sound mute (sound effects key)
-- per frame: move the fade towards its goal and keep the audio queue filled
function Music.update(dt, muted)
  if not source then return end
  local goal = (Music.enabled and not muted and Music.volume > 0 and not pending) and target or 0
  local rate = goal > volume and 0.5 or (pending and 1.6 or 1.2) -- slow fade in, quicker fade out
  if volume < goal then volume = math.min(goal, volume + dt * rate)
  elseif volume > goal then volume = math.max(goal, volume - dt * rate) end

  if volume <= 0 then
    if pending then
      source:stop() -- drops the old song's queued audio
      reset(pending[1], pending[2])
      pending = nil
    end
    if source:isPlaying() then source:pause() end
    return
  end
  source:setVolume(volume * BASE_VOLUME * Music.volume)
  local rendered = 0
  while rendered < 2 and source:getFreeBufferCount() > 0 do
    render(CHUNK, write)
    source:queue(sd)
    rendered = rendered + 1
  end
  if not source:isPlaying() then source:play() end
end

-- Dev: render `seconds` of music offline into a WAV in the save folder; returns stats.
function Music.renderWav(name, seconds, idx)
  local keepIdx, keepShift = songIdx, transpose
  reset(idx)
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
  reset(keepIdx, keepShift)
  return { renderSeconds = secs, peak = peak, rms = math.sqrt(sum / n) }
end

return Music
