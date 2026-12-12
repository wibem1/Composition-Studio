-- Experimental native transfer, isolated from MIDI analysis and Studio.
local R = reaper
local report = assert(os.getenv("EVENT_REALTIME_REPORT"))
local P, filename = R.EnumProjects(-1, "")
local out = {}
local function log(fmt, ...)
  out[#out + 1] = string.format(fmt, ...)
end

local function wait(seconds)
  local until_time = R.time_precise() + seconds
  repeat coroutine.yield() until R.time_precise() >= until_time
end

local function target(track, label, format, patterns)
  local name
  for i = 0, 10000 do
    local ok, candidate = R.EnumInstalledFX(i)
    if not ok then break end
    if candidate:match("^" .. format .. "i?: ") and candidate:find(label, 1, true)
        and not candidate:find("Effects", 1, true) then
      name = candidate
      break
    end
  end
  local fx = R.TrackFX_AddByName(track, assert(name, "Missing " .. format .. " " .. label), false, -1)
  assert(fx >= 0)
  local _, actual = R.TrackFX_GetFXName(track, fx)
  assert(actual:match("^" .. format .. "i?: ") and actual:find(label, 1, true)
    and not actual:find("Effects", 1, true), actual)
  for _, pattern in ipairs(patterns) do
    for p = 0, R.TrackFX_GetNumParams(track, fx) - 1 do
      local _, title = R.TrackFX_GetParamName(track, fx, p)
      if title:lower():match(pattern) then return fx, p, title end
    end
  end
  error("No target parameter for " .. actual)
end

local function add_note(track)
  local item = assert(R.CreateNewMIDIItemInProj(track, 0, 4, false))
  local take = assert(R.GetActiveTake(item))
  assert(R.MIDI_InsertNote(take, false, false, R.MIDI_GetPPQPosFromProjTime(take, .1),
    R.MIDI_GetPPQPosFromProjTime(take, 3.9), 0, 60, 100, true))
  R.MIDI_Sort(take)
end

local function check_transfer(label, format, patterns)
  R.InsertTrackAtIndex(0, true)
  local track = assert(R.GetTrack(P, 0))
  R.SetMediaTrackInfo_Value(track, "I_RECARM", 1)
  R.SetMediaTrackInfo_Value(track, "I_RECMON", 1)
  R.SetMediaTrackInfo_Value(track, "I_RECINPUT", 4096 + 62 * 32)
  add_note(track)
  local src = R.TrackFX_AddByName(track, "JS:Instrument Link Ramp.jsfx", false, -1)
  assert(src == 0, "Test JSFX did not load")
  local fx, p, title = target(track, label, format, patterns)
  log("loaded %s %s / %s (#%d)", format, label, title, p)
  local prefix = "param." .. p .. "."
  local function set(k, v)
    assert(R.TrackFX_SetNamedConfigParm(track, fx, prefix .. k, tostring(v)), k)
  end
  local function get(k)
    local ok, v = R.TrackFX_GetNamedConfigParm(track, fx, prefix .. k)
    return ok and v or "-"
  end
  local function snapshot(phase)
    local source = R.TrackFX_GetParamNormalized(track, src, 0)
    local actual = R.TrackFX_GetParamNormalized(track, fx, p)
    local _, shown = R.TrackFX_GetFormattedParamValue(track, fx, p)
    log("%s %.6f source %.6f target %.6f shown %s base %s scale %s offset %s link %s mod %s",
      phase, R.GetPlayPosition(), source, actual, shown, get("mod.baseline"), get("plink.scale"),
      get("plink.offset"), get("plink.active"), get("mod.active"))
    return source, actual
  end
  local function transfer(phase, scale, baseline, offset)
    local minimum, maximum = 1, 0
    local maxerr = 0
    for i = 1, 14 do
      wait(.072)
      local source, actual = snapshot(phase)
      minimum, maximum = math.min(minimum, actual), math.max(maximum, actual)
      local expected = math.max(0, math.min(1, (source + offset) * scale + baseline))
      maxerr = math.max(maxerr, math.abs(actual - expected))
    end
    log("%s spread %.6f max absolute tracking error %.6f", phase, maximum - minimum, maxerr)
    return maximum - minimum > .08 and maxerr < .006
  end
  assert(R.TrackFX_SetParamNormalized(track, fx, p, .37))
  snapshot("direct")
  set("plink.effect", src)
  set("plink.param", 0)
  set("plink.scale", 1)
  set("plink.offset", 0)
  set("mod.baseline", 0)
  set("mod.active", 1)
  set("plink.active", 1)
  local stopped = transfer("stopped", 1, 0, 0)
  R.SetEditCurPos(0, false, false)
  R.OnPlayButton()
  local playing = transfer("playing", 1, 0, 0)
  set("plink.scale", .5)
  set("mod.baseline", .2)
  set("plink.offset", .1)
  local scaled = transfer("scaled", .5, .2, .1)
  R.OnStopButton()
  set("plink.active", 0)
  set("mod.active", 0)
  assert(R.TrackFX_SetParamNormalized(track, fx, p, 0))
  wait(.12)
  local _, released = snapshot("released")
  assert(math.abs(released) < .002, "Released target did not accept zero")
  R.DeleteTrack(track)
  return stopped and playing and scaled
end

local function run()
  assert(filename == "" and R.CountTracks(P) == 0, "Expected empty project")
  log("REAPER %s | audio running %s", R.GetAppVersion(), tostring(R.Audio_IsRunning()))
  R.Audio_Init()
  wait(.25)
  local audio = R.Audio_IsRunning()
  local _, mode = R.GetAudioDeviceInfo("MODE")
  local _, rate = R.GetAudioDeviceInfo("SRATE")
  local _, block = R.GetAudioDeviceInfo("BSIZE")
  log("audio running %s | mode %s | rate %s | block %s", tostring(audio), mode or "", rate or "", block or "")
  assert(audio == 1 or audio == true, "Live audio engine is stopped")
  local all = true
  for _, spec in ipairs({
    {"Bazille", "VST3", {"^filt.*cutoff", "cutoff"}},
    {"Surge XT", "VST3", {"^filter 1 cutoff", "cutoff"}},
    {"ReaSynth", "VST", {"square.*mix", "saw.*mix", "saw"}},
  }) do
    local ok, result = xpcall(function() return check_transfer(table.unpack(spec)) end, debug.traceback)
    if not ok then
      log("%s FAIL %s", spec[1], result)
      R.OnStopButton()
      local track = R.GetTrack(P, 0)
      if track then R.DeleteTrack(track) end
    end
    if not ok or not result then all = false end
  end
  assert(all, "At least one instrument did not follow the source during playback or at stop")
end

local thread = coroutine.create(run)
local function tick()
  local ok, err = coroutine.resume(thread)
  if ok and coroutine.status(thread) ~= "dead" then
    R.defer(tick)
    return
  end
  if not ok then log("%s", debug.traceback(thread, err)) end
  local f = assert(io.open(report .. ".tmp", "w"))
  f:write(ok and "PASS\n" or "FAIL\n", table.concat(out, "\n"), "\n")
  assert(f:close())
  assert(os.rename(report .. ".tmp", report))
end
R.defer(tick)
