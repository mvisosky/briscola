-- Minimal tweening: one active tween per object; a new tween starts from the current values.
local Tween = {}
local active = {}

-- easing curves: map linear progress 0..1 to animated progress
local ease = {
  linear = function(t) return t end,
  outCubic = function(t) t = t - 1; return t * t * t + 1 end,
  inOutCubic = function(t)
    if t < 0.5 then return 4 * t * t * t end
    t = 2 * t - 2
    return 0.5 * t * t * t + 1
  end,
  outBack = function(t)
    local s = 1.4
    t = t - 1
    return t * t * ((s + 1) * t + s) + 1
  end,
}
Tween.ease = ease

-- Animate numeric fields of `obj` towards the values in `props` over `dur` seconds.
function Tween.to(obj, dur, props, easing)
  local tw = { obj = obj, t = 0, dur = math.max(dur, 0.0001), from = {}, to = props,
    ease = ease[easing or "outCubic"] }
  for k, v in pairs(props) do tw.from[k] = obj[k] or v end
  active[obj] = tw
  return tw
end

-- is this object still animating?
function Tween.busy(obj) return active[obj] ~= nil end

-- advance all tweens; finished ones are removed
function Tween.update(dt)
  for obj, tw in pairs(active) do
    tw.t = tw.t + dt
    local p = math.min(1, tw.t / tw.dur)
    local e = tw.ease(p)
    for k, v in pairs(tw.to) do
      obj[k] = tw.from[k] + (v - tw.from[k]) * e
    end
    if p >= 1 then active[obj] = nil end
  end
end

-- cancel everything (used when switching scenes)
function Tween.clear() active = {} end

function Tween.anyActive() return next(active) ~= nil end

return Tween
