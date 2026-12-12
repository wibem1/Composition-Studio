-- Run inside a fresh native REAPER profile. No mocks or generic FX fallback.
local R = reaper
local report = assert(os.getenv("EVENT_REALTIME_REPORT"))
local dir = assert(report:match("^(.*)/"))
local project, filename = R.EnumProjects(-1, "")
local log = {}
local function trace(fmt, ...)
  local message = string.format(fmt, ...)
  log[#log + 1] = message
  R.ShowConsoleMsg(message .. "\n")
end

local function installed(label, format)
  for i = 0, 10000 do
    local ok, name, ident = R.EnumInstalledFX(i)
    if not ok then break end
    if name:find(label, 1, true) then
      trace("discovered %s | %s", name, ident or "")
      if name:match("^" .. format .. "i?: ") and not name:find("Effects", 1, true) then
        return name
      end
    end
  end
  error("Missing " .. format .. " instrument " .. label)
end

local function param(track, fx, patterns)
  for _, pattern in ipairs(patterns) do
    for p = 0, R.TrackFX_GetNumParams(track, fx) - 1 do
      local _, name = R.TrackFX_GetParamName(track, fx, p)
      if name:lower():match(pattern) then return p, name end
    end
  end
  for p = 0, R.TrackFX_GetNumParams(track, fx) - 1 do
    local _, name = R.TrackFX_GetParamName(track, fx, p)
    trace("parameter %d %s", p, name)
  end
  error("No test parameter matching " .. table.concat(patterns, ", "))
end

local function render(name)
  assert(R.GetSetProjectInfo_String(project, "RENDER_PATTERN", name, true))
  R.Main_OnCommand(42230, 0)
  local f = assert(io.open(dir .. "/" .. name .. ".wav", "rb"), "Missing render " .. name)
  assert(f:seek("end") > 10000, "Incomplete render " .. name)
  f:close()
end

local function check(track, fx, p, label, value)
  assert(R.TrackFX_SetParamNormalized(track, fx, p, value), "Write rejected")
  local actual = R.TrackFX_GetParamNormalized(track, fx, p)
  local _, formatted = R.TrackFX_GetFormattedParamValue(track, fx, p)
  trace("%s %.3f => %.8f (%s)", label, value, actual, formatted or "")
  assert(math.abs(actual - value) < .002, "Normalized readback mismatch for " .. label)
end

local instruments = {
  {"bazille-vst3", "Bazille", "VST3", {"^filt.*cutoff", "cutoff"}, {"^tune$", "^osc.*tune"}},
  {"surge-vst3", "Surge XT", "VST3", {"^filter 1 cutoff", "cutoff"}, {"^a osc 1 pitch$", "^a pitch$"}},
  {"reasynth", "ReaSynth", "VST", {"square.*mix", "saw.*mix", "saw"}},
}

local function test(spec)
  local id, label, format, patterns, comparison = table.unpack(spec)
  R.InsertTrackAtIndex(0, true)
  local track = assert(R.GetTrack(project, 0))
  local ok, err = xpcall(function()
    local name = installed(label, format)
    local fx = R.TrackFX_AddByName(track, name, false, -1)
    assert(fx >= 0, "Could not instantiate " .. name)
    local _, actual = R.TrackFX_GetFXName(track, fx)
    local _, kind = R.TrackFX_GetNamedConfigParm(track, fx, "fx_type")
    local _, ident = R.TrackFX_GetNamedConfigParm(track, fx, "fx_ident")
    trace("loaded %s | type=%s | ident=%s | %d parameters", actual, kind or "", ident or "",
      R.TrackFX_GetNumParams(track, fx))
    assert(actual:match("^" .. format .. "i?: ") and actual:find(label, 1, true)
      and not actual:find("Effects", 1, true) and (kind or ""):match("^" .. format .. "i?$"),
      "Unexpected plugin identity " .. actual)

    local target, title = param(track, fx, patterns)
    local _, paramid = R.TrackFX_GetParamIdent(track, fx, target)
    trace("target %d %s | param_ident=%s", target, title, paramid or "")
    local item = assert(R.CreateNewMIDIItemInProj(track, 0, 2, false))
    local take = assert(R.GetActiveTake(item))
    assert(R.MIDI_InsertNote(take, false, false, R.MIDI_GetPPQPosFromProjTime(take, .25),
      R.MIDI_GetPPQPosFromProjTime(take, 1.65), 0, 60, 100, true))
    R.MIDI_Sort(take)

    for i, value in ipairs({0, .37, .8, 0}) do
      check(track, fx, target, title, value)
      render(id .. "-direct-" .. i)
    end
    if comparison then
      local p, ptitle = param(track, fx, comparison)
      check(track, fx, target, title, .6)
      for i, value in ipairs({.25, .75}) do
        assert(R.TrackFX_SetParamNormalized(track, fx, p, value), "Comparison write rejected")
        local actual = R.TrackFX_GetParamNormalized(track, fx, p)
        local _, formatted = R.TrackFX_GetFormattedParamValue(track, fx, p)
        trace("comparison %s %.3f => %.8f (%s)", ptitle, value, actual, formatted or "")
        render(id .. "-comparison-" .. i)
      end
    end
  end, debug.traceback)
  R.DeleteTrack(track)
  if not ok then trace("%s FAIL %s", id, err) end
  return ok
end

local function run()
  trace("REAPER %s | %s", R.GetAppVersion(), R.GetOS())
  assert(R.GetAppVersion():match("^7%.86/"), "Unexpected REAPER version")
  assert(filename == "" and R.CountTracks(project) == 0, "Expected empty project")
  R.GetSet_LoopTimeRange(true, false, 0, 2, false)
  R.GetSetProjectInfo(project, "RENDER_SETTINGS", 0, true)
  R.GetSetProjectInfo(project, "RENDER_BOUNDSFLAG", 2, true)
  R.GetSetProjectInfo(project, "RENDER_SRATE", 48000, true)
  R.GetSetProjectInfo(project, "RENDER_CHANNELS", 2, true)
  R.GetSetProjectInfo_String(project, "RENDER_FILE", dir, true)
  R.GetSetProjectInfo_String(project, "RENDER_FORMAT", "ZXZhdxgAAA==", true)
  local all = true
  for _, spec in ipairs(instruments) do
    if not test(spec) then all = false end
  end
  assert(all, "At least one real instrument probe failed")
end

local ok, err = xpcall(run, debug.traceback)
if not ok then log[#log + 1] = err end
local f = assert(io.open(report .. ".tmp", "w"))
f:write(ok and "PASS\n" or "FAIL\n", table.concat(log, "\n"), "\n")
assert(f:close())
assert(os.rename(report .. ".tmp", report))
