-- WRONGHOUSE
-- a dream house for your sound
-- v1
--
-- play anything into the input.
-- your sound wanders a house
-- whose rooms rearrange
-- behind you.
--
-- E1: depth (how far in)
-- E2: choose a door
-- E3: lucidity
-- K3: walk through the door
-- K2: wake up / drift back
--
-- low lucidity:
-- doors lie, old sounds
-- come back, and the house
-- moves on its own.

local TAPE_START = 1
local TAPE_LEN = 60
local DELAY_BASE = 70

local tape_now = 1
local depth = 0.8
local lucidity = 0.5
local awake = false
local walking = false
local t = 0
local ticks = 0
local sec = 0

local target = {0, 0, 0, 0, 0, 0}
local rooms = {}
local current = 1
local doors = {2, 3, 4}
local sel = 2
local line = ""
local message = ""
local message_timer = 0
local anim = 0
local specks = {}
local main_metro, screen_metro

-------------------------------------------------
-- helpers
-------------------------------------------------

local function say(txt, secs)
  message = txt
  message_timer = secs or 3
end

local function wrap_tape(s)
  while s < TAPE_START do s = s + TAPE_LEN end
  while s >= TAPE_START + TAPE_LEN do s = s - TAPE_LEN end
  return s
end

-- loop a slice of the tape, `ago` seconds back in time
local function grab(i, len, ago, rate)
  local s = wrap_tape(tape_now - ago)
  if s + len > TAPE_START + TAPE_LEN then s = TAPE_START + TAPE_LEN - len end
  softcut.buffer(i, 1)
  softcut.rec(i, 0)
  softcut.loop_start(i, s)
  softcut.loop_end(i, s + len)
  softcut.position(i, rate < 0 and (s + len) or s)
  softcut.rate(i, rate)
  softcut.play(i, 1)
end

-- turn a voice into a delay with feedback
local function delay(i, time, fb, rate)
  local s = DELAY_BASE + (i - 2) * 12
  softcut.buffer(i, 2)
  softcut.loop_start(i, s)
  softcut.loop_end(i, s + time)
  softcut.position(i, s)
  softcut.rate(i, rate or 1)
  softcut.level_input_cut(1, i, 0.7)
  softcut.level_input_cut(2, i, 0.7)
  softcut.rec_level(i, 1)
  softcut.pre_level(i, fb)
  softcut.rec(i, 1)
  softcut.play(i, 1)
end

local function filt(i, kind, fc, rq)
  softcut.post_filter_dry(i, 0)
  softcut.post_filter_lp(i, kind == "lp" and 1 or 0)
  softcut.post_filter_hp(i, kind == "hp" and 1 or 0)
  softcut.post_filter_bp(i, kind == "bp" and 1 or 0)
  softcut.post_filter_br(i, 0)
  softcut.post_filter_fc(i, fc)
  softcut.post_filter_rq(i, rq or 2)
end

local function reset_voice(i)
  softcut.rec(i, 0)
  softcut.level_input_cut(1, i, 0)
  softcut.level_input_cut(2, i, 0)
  softcut.pre_level(i, 1)
  softcut.rate_slew_time(i, 0.3)
  softcut.pan(i, 0)
  softcut.post_filter_dry(i, 1)
  softcut.post_filter_lp(i, 0)
  softcut.post_filter_hp(i, 0)
  softcut.post_filter_bp(i, 0)
  softcut.post_filter_br(i, 0)
  for j = 2, 6 do softcut.level_cut_cut(i, j, 0) end
  target[i] = 0
end

local function apply()
  for i = 2, 6 do
    softcut.level(i, awake and 0 or target[i] * depth)
  end
end

local function pick(list)
  return list[math.random(#list)]
end

-------------------------------------------------
-- the rooms
-------------------------------------------------

rooms[1] = {
  name = "the hallway", rev = 0.3,
  lines = {"it was shorter before", "the end keeps leaving", "your steps arrive late"},
  enter = function(r)
    r.len = 0.4
    delay(2, 0.4, 0.55); softcut.pan(2, -0.7); filt(2, "lp", 3500, 1.5); target[2] = 0.8
    delay(3, 0.6, 0.55); softcut.pan(3, 0.7); filt(3, "lp", 2500, 1.5); target[3] = 0.7
  end,
  tick = function(r)
    r.len = r.len * 1.04
    if r.len > 6 then
      r.len = 0.4
      line = "back at the front door"
    end
    softcut.loop_end(2, DELAY_BASE + r.len)
    softcut.loop_end(3, DELAY_BASE + 12 + r.len * 1.5)
  end,
}

rooms[2] = {
  name = "the stairwell", rev = 0.4,
  lines = {"only down", "one more step. one more", "the floor forgot itself"},
  enter = function(r)
    r.rates = {0.5, 0.75, 0.25}
    for k = 1, 3 do
      local i = k + 1
      softcut.rate_slew_time(i, 1.5)
      grab(i, 3, 3.2, r.rates[k])
      softcut.pan(i, (k - 2) * 0.6)
      filt(i, "lp", 4000 - k * 800, 1.8)
      target[i] = 0.7
    end
  end,
  tick = function(r, s)
    if s % 6 == 0 then
      local k = math.random(3)
      r.rates[k] = r.rates[k] * 0.5
      if r.rates[k] < 0.12 then
        r.rates[k] = 0.5
        line = "the first step again"
      end
      grab(k + 1, 3, 3.2, r.rates[k])
    end
  end,
}

rooms[3] = {
  name = "the kitchen", rev = 0.5,
  lines = {"the kitchen is underwater", "the kettle won't stop", "everything is slow here"},
  enter = function(r)
    delay(2, 0.8, 0.7); softcut.pan(2, -0.4); filt(2, "lp", 500, 0.6); target[2] = 0.9
    delay(3, 1.3, 0.6); softcut.pan(3, 0.4); filt(3, "lp", 350, 0.4); target[3] = 0.8
    softcut.rate_slew_time(2, 0.15)
    softcut.rate_slew_time(3, 0.15)
    grab(4, 4, 4.5, 0.5); filt(4, "lp", 220, 1); target[4] = 0.5
  end,
  fast = function(r, now)
    softcut.rate(2, 1 + 0.012 * math.sin(now * 1.3))
    softcut.rate(3, 1 + 0.018 * math.sin(now * 0.7 + 1))
  end,
}

rooms[4] = {
  name = "the clock room", rev = 0.25,
  lines = {"the clocks disagree", "it's yesterday again", "tick. tock. kcit."},
  enter = function(r)
    r.v = {
      {2, 2.0, 2.2, -1, -0.5, 0.75},
      {3, 0.25, 0.4, -1, 0.6, 0.5},
      {4, 0.125, 0.3, 2, -0.2, 0.35},
    }
    for _, v in ipairs(r.v) do
      softcut.rate_slew_time(v[1], 0)
      grab(v[1], v[2], v[3], v[4])
      softcut.pan(v[1], v[5])
      target[v[1]] = v[6]
    end
    filt(3, "hp", 800, 1.5)
    filt(4, "bp", 2000, 0.8)
  end,
  tick = function(r, s)
    if s % 4 == 0 then
      local v = pick(r.v)
      grab(v[1], v[2], v[3], v[4])
    end
  end,
}

local function scatter(i)
  local len = 0.04 + math.random() * 0.16
  grab(i, len, len + 0.2 + math.random() * 3, pick({1, 1.5, 2, -1, 3, -2}))
  softcut.pan(i, math.random() * 2 - 1)
  filt(i, "hp", 500 + math.random(1500), 1.5)
  target[i] = 0.25 + math.random() * 0.35
end

rooms[5] = {
  name = "the room of teeth", rev = 0.35,
  lines = {"something is loose", "don't smile", "click. click. click."},
  enter = function(r)
    for i = 2, 5 do
      softcut.rate_slew_time(i, 0)
      scatter(i)
    end
  end,
  tick = function(r)
    scatter(math.random(2, 5))
    if math.random() < 0.5 then scatter(math.random(2, 5)) end
  end,
}

rooms[6] = {
  name = "the classroom", rev = 0.2,
  lines = {"the test is today", "you never went to class", "pencils down"},
  enter = function(r)
    r.rate = 1
    grab(2, 2.5, 2.7, 1); softcut.pan(2, -0.5); filt(2, "lp", 6000, 2); target[2] = 0.6
    grab(3, 1.7, 1.9, 1.5); softcut.pan(3, 0.5); filt(3, "lp", 6000, 2); target[3] = 0.5
    delay(4, 0.25, 0.5); filt(4, "hp", 400, 1.5); target[4] = 0.4
  end,
  tick = function(r)
    r.rate = r.rate * 1.03
    if r.rate > 2.2 then
      r.rate = 1
      line = "you forgot the question"
      grab(2, 2.5, 2.7, 1)
      grab(3, 1.7, 1.9, 1.5)
    end
    softcut.rate(2, r.rate)
    softcut.rate(3, r.rate * 1.5)
    softcut.loop_end(4, DELAY_BASE + 24 + 0.25 / r.rate)
  end,
}

rooms[7] = {
  name = "the attic", rev = 0.7,
  lines = {"boxes of your old sounds", "someone is playing up here", "it's you, earlier"},
  enter = function(r)
    for k = 1, 3 do
      local i = k + 1
      grab(i, 2 + math.random() * 3, 15 + math.random() * 40, pick({1, 0.5, 1}))
      filt(i, "bp", 900 + k * 300, 0.5)
      softcut.pan(i, (k - 2) * 0.8)
      target[i] = 0.45
    end
  end,
  tick = function(r, s)
    if s % 8 == 0 then
      grab(math.random(2, 4), 2 + math.random() * 3, 15 + math.random() * 40, pick({1, 0.5, 1}))
    end
  end,
}

rooms[8] = {
  name = "the other door", rev = 0.45,
  lines = {"it opens onto itself", "you, and you, and you", "which side are you on"},
  enter = function(r)
    delay(2, 0.37, 0.3); softcut.pan(2, -0.9); filt(2, "lp", 5000, 1.5); target[2] = 0.7
    delay(3, 0.53, 0.3); softcut.pan(3, 0.9); filt(3, "lp", 5000, 1.5); target[3] = 0.7
    softcut.level_cut_cut(2, 3, 0.3)
    softcut.level_cut_cut(3, 2, 0.3)
  end,
  tick = function(r, s)
    if s % 5 == 0 then
      local i = math.random(2, 3)
      softcut.loop_end(i, DELAY_BASE + (i - 2) * 12 + 0.2 + math.random() * 0.6)
    end
  end,
}

-------------------------------------------------
-- dream logic
-------------------------------------------------

local function deal_doors()
  local pool = {}
  for i = 1, #rooms do
    if i ~= current then table.insert(pool, i) end
  end
  for k = 1, 3 do
    doors[k] = table.remove(pool, math.random(#pool))
  end
end

local function enter_room(n)
  for i = 2, 5 do reset_voice(i) end
  current = n
  rooms[n]:enter()
  audio.level_cut_rev(rooms[n].rev)
  line = pick(rooms[n].lines)
  deal_doors()
  apply()
end

local function walk(d, by_itself)
  if walking or awake then return end
  walking = true
  sel = d
  clock.run(function()
    anim = 0.01
    for i = 2, 5 do target[i] = 0 end
    apply()
    clock.sleep(0.5)
    local dest = doors[d]
    local honest = 0.25 + lucidity * 0.75
    if math.random() > honest then
      local other
      repeat other = math.random(#rooms) until other ~= dest and other ~= current
      say("this isn't " .. rooms[dest].name, 4)
      dest = other
    elseif by_itself then
      say("a door opened by itself", 4)
    end
    enter_room(dest)
    clock.sleep(0.3)
    anim = 0
    walking = false
  end)
end

local function deja_vu()
  if awake or target[6] > 0 then return end
  clock.run(function()
    local len = 1.5 + math.random() * 3
    reset_voice(6)
    grab(6, len, 15 + math.random() * 40, pick({1, 0.5, -1, 1}))
    softcut.pan(6, math.random() * 1.6 - 0.8)
    filt(6, "bp", 600 + math.random(1800), 0.8)
    target[6] = 0.5
    say("you've heard this before", 3)
    apply()
    clock.sleep(len * 2.5)
    target[6] = 0
    apply()
  end)
end

local function step()
  t = t + 0.1
  ticks = ticks + 1
  if message_timer > 0 then message_timer = message_timer - 0.1 end
  local r = rooms[current]
  if r.fast and not walking then r:fast(t) end

  if ticks % 10 == 0 then
    sec = sec + 1
    if r.tick and not walking then r:tick(sec) end
    apply()
    if sec % 12 == 0 and message_timer <= 0 then line = pick(r.lines) end
    if math.random() < 0.01 + (1 - lucidity) * 0.04 then deja_vu() end
    if params:get("wander") == 2 and lucidity < 0.5 then
      if math.random() < (0.5 - lucidity) * 0.02 then
        walk(math.random(3), true)
      end
    end
  end
end

-------------------------------------------------
-- norns
-------------------------------------------------

function init()
  audio.level_adc_cut(1)
  audio.level_eng_cut(0)
  audio.level_tape_cut(0)
  audio.rev_on()

  softcut.reset()
  softcut.buffer_clear()
  for i = 1, 6 do
    softcut.enable(i, 1)
    softcut.buffer(i, 1)
    softcut.level(i, 0)
    softcut.pan(i, 0)
    softcut.rate(i, 1)
    softcut.loop(i, 1)
    softcut.loop_start(i, TAPE_START)
    softcut.loop_end(i, TAPE_START + 1)
    softcut.position(i, TAPE_START)
    softcut.fade_time(i, 0.05)
    softcut.level_slew_time(i, 0.8)
    softcut.pan_slew_time(i, 0.5)
    softcut.rec_level(i, 1)
    softcut.pre_level(i, 0)
    softcut.pre_filter_dry(i, 1)
    softcut.pre_filter_lp(i, 0)
    softcut.pre_filter_hp(i, 0)
    softcut.pre_filter_bp(i, 0)
    softcut.pre_filter_br(i, 0)
    softcut.play(i, 1)
    softcut.rec(i, 0)
    if i > 1 then reset_voice(i) end
  end

  -- voice 1 is the house's memory: it silently records everything
  softcut.loop_end(1, TAPE_START + TAPE_LEN)
  softcut.level_input_cut(1, 1, 1)
  softcut.level_input_cut(2, 1, 1)
  softcut.pre_level(1, 0)
  softcut.rec(1, 1)

  softcut.phase_quant(1, 0.05)
  softcut.event_phase(function(i, pos)
    if i == 1 then tape_now = pos end
  end)
  softcut.poll_start_phase()

  params:add_separator("WRONGHOUSE")
  params:add_control("depth", "depth", controlspec.new(0, 1, "lin", 0.01, 0.8, ""))
  params:set_action("depth", function(x)
    depth = x
    apply()
    say("depth " .. math.floor(x * 100), 1.2)
  end)
  params:add_control("lucidity", "lucidity", controlspec.new(0, 1, "lin", 0.01, 0.5, ""))
  params:set_action("lucidity", function(x)
    lucidity = x
    say("lucidity " .. math.floor(x * 100), 1.2)
  end)
  params:add_option("wander", "house moves itself", {"no", "yes"}, 2)

  for k = 1, 14 do
    specks[k] = {x = math.random(128), y = math.random(64), v = 0.05 + math.random() * 0.15, p = math.random() * 6}
  end

  params:bang()
  enter_room(1)
  message_timer = 0

  main_metro = metro.init(step, 0.1, -1)
  main_metro:start()
  screen_metro = metro.init(function() redraw() end, 1 / 15, -1)
  screen_metro:start()
end

function enc(n, d)
  if n == 1 then
    params:delta("depth", d)
  elseif n == 2 then
    if not walking then sel = util.clamp(sel + d, 1, 3) end
  elseif n == 3 then
    params:delta("lucidity", d)
  end
end

function key(n, z)
  if z == 0 then return end
  if n == 3 then
    walk(sel, false)
  elseif n == 2 then
    awake = not awake
    apply()
    if awake then say("you wake up on the couch", 3) else say("you drift back in", 3) end
  end
end

function redraw()
  screen.clear()
  screen.aa(0)
  screen.font_face(1)
  screen.font_size(8)

  -- dust in the air
  for _, s in ipairs(specks) do
    s.y = s.y - s.v
    s.x = s.x + math.sin(t + s.p) * 0.2
    if s.y < 0 then s.y = 64; s.x = math.random(128) end
    screen.level(2)
    screen.pixel(math.floor(s.x), math.floor(s.y))
    screen.fill()
  end

  -- walking through a door
  if anim > 0 then
    anim = math.min(anim + 0.08, 1)
    local dx = 20 + (sel - 1) * 36
    local x = dx * (1 - anim)
    local y = 24 * (1 - anim)
    local w = 18 + 110 * anim
    local h = 30 + 34 * anim
    screen.level(math.max(1, math.floor(15 * (1 - anim))))
    screen.rect(x, y, w, h)
    screen.stroke()
    screen.update()
    return
  end

  if awake then
    screen.level(6)
    screen.move(64, 32)
    screen.text_center("you are awake")
    screen.level(2)
    screen.move(64, 44)
    screen.text_center("K2 to drift back in")
    screen.update()
    return
  end

  -- where you are
  screen.level(15)
  screen.move(2, 8)
  screen.text(rooms[current].name)

  -- lucidity: how open your eyes are
  screen.level(3)
  screen.rect(105, 3, 20, 4)
  screen.stroke()
  screen.level(8)
  screen.rect(105, 3, math.max(1, math.floor(20 * lucidity)), 4)
  screen.fill()

  -- the dream speaks
  screen.level(message_timer > 0 and 10 or 4)
  screen.move(2, 18)
  screen.text(message_timer > 0 and message or line)

  -- three doors
  for k = 1, 3 do
    local x = 20 + (k - 1) * 36
    local on = (k == sel)
    screen.level(on and 15 or 3)
    screen.rect(x, 24, 18, 30)
    screen.stroke()
    if on then
      screen.level(5 + math.floor(2 * math.sin(t * 2)))
      screen.rect(x + 1, 25, 4, 29)
      screen.fill()
    end
    screen.level(on and 12 or 3)
    screen.pixel(x + 14, 40)
    screen.fill()
  end

  screen.level(2)
  screen.move(0, 55)
  screen.line(128, 55)
  screen.stroke()

  screen.level(10)
  screen.move(64, 63)
  screen.text_center(rooms[doors[sel]].name)

  screen.update()
end

function cleanup()
  softcut.poll_stop_phase()
end
