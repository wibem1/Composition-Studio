-- Compare the actual embedded controllers against real instruments.
local R = reaper
local report = assert(os.getenv("EVENT_REALTIME_REPORT"))
local srcfile = assert(os.getenv("EVENT_REALTIME_CONTROLLER"))
local dir = assert(report:match("^(.*)/"))
local P, filename = R.EnumProjects(-1, "")
local log = {}
local function trace(fmt, ...)
  log[#log + 1] = string.format(fmt, ...)
end

local function wait(dt)
  local stop = R.time_precise() + dt
  repeat coroutine.yield() until R.time_precise() >= stop
end

local function exact_fx(track, label, format)
  for i = 0, 10000 do
    local ok, name = R.EnumInstalledFX(i)
    if not ok then break end
    if name:match("^" .. format .. "i?: ") and name:find(label, 1, true)
        and not name:find("Effects", 1, true) then
      local fx = R.TrackFX_AddByName(track, name, false, -1)
      assert(fx >= 0)
      local _, actual = R.TrackFX_GetFXName(track, fx)
      assert(actual:match("^" .. format .. "i?: ") and actual:find(label, 1, true)
        and not actual:find("Effects", 1, true), actual)
      return fx, R.TrackFX_GetFXGUID(track, fx)
    end
  end
  error("Missing " .. format .. " " .. label)
end

local function add_notes(track)
  local item = assert(R.CreateNewMIDIItemInProj(track, 0, 3, false))
  local take = assert(R.GetActiveTake(item))
  for _, note in ipairs({{.25, .75, 1}, {1.0, 1.65, 127}, {2.0, 2.5, 65}}) do
    assert(R.MIDI_InsertNote(take, false, false, R.MIDI_GetPPQPosFromProjTime(take, note[1]),
      R.MIDI_GetPPQPosFromProjTime(take, note[2]), 0, 60, note[3], true))
  end
  R.MIDI_Sort(take)
end

local function exercise(label, format, patterns)
  R.InsertTrackAtIndex(0, true)
  local track = assert(R.GetTrack(P, 0))
  R.SetOnlyTrackSelected(track)
  R.SetMediaTrackInfo_Value(track, "I_RECARM", 1)
  R.SetMediaTrackInfo_Value(track, "I_RECMON", 1)
  R.SetMediaTrackInfo_Value(track, "I_RECINPUT", 4096 + 62 * 32)
  add_notes(track)
  if label=="ReaEQ" then exact_fx(track,"ReaSynth","VST") end
  local fx, guid = exact_fx(track, label, format)
  local env = setmetatable({vocal_view = {}}, {__index = _G})
  assert(loadfile(srcfile, "t", env))()
  local s = assert(env.vocal_view.event.live)
  s.refresh()
  local p, label_target
  for _, pattern in ipairs(patterns) do
    for i, t in ipairs(s.targets) do
      if t.guid == guid and t.pn:lower():match(pattern) then
        s.target, p, label_target = i, t.p, t.pn
        break
      end
    end
    if p then break end
  end
  assert(p, "Missing target on " .. label)
  assert(R.TrackFX_SetParamNormalized(track, fx, p, .67))
  if s.set_absolute then
    s.set_absolute(0)
    assert(R.TrackFX_GetParamNormalized(track, fx, p)==0, "Immediate direct zero failed")
    s.set_absolute(.67)
  end
  s.source, s.absolute, s.low, s.high = 2, .4, .05, .1
  s.attack, s.release, s.reverse, s.sensitivity = 0, 0, false, 1
  local old_controller=s.remove and os.getenv("EVENT_REALTIME_LEGACY")
  if old_controller then
    local old_env=setmetatable({vocal_view = {}},{__index = _G})
    assert(loadfile(old_controller,"t",old_env))()
    local previous=old_env.vocal_view.event.live
    previous.refresh()
    for i,t in ipairs(previous.targets) do
      if t.guid==guid and t.p==p then previous.target=i;break end
    end
    previous.source,previous.absolute,previous.low,previous.high=2,.4,.05,.1
    previous.attack,previous.release=0,0
    previous.link()
    s.update_link()
    assert(s.matrix()[1].current,"Legacy link not migrated")
    trace("%s migrated an actual 1.9-test5 link",label)
  else
    s.link()
  end

  local function snap(phase, expected)
    local idx
    for i = 0, R.TrackFX_GetCount(track) - 1 do
      if R.TrackFX_GetFXGUID(track, i) == guid then idx = i break end
    end
    local dst = assert(idx)
    local function get(k)
      local ok, value = R.TrackFX_GetNamedConfigParm(track, dst, "param." .. p .. "." .. k)
      return ok and value or "-"
    end
    local src = tonumber(get("plink.effect"))
    local value = R.TrackFX_GetParamNormalized(track, dst, p)
    local mod = src and src >= 0 and R.TrackFX_GetParamNormalized(track, src, 16) or -1
    local _, shown = R.TrackFX_GetFormattedParamValue(track, dst, p)
    trace("%s / %s | %s expected %.6f target %.8f (%s) source %.8f basis %s offset %s scale %s active %s/%s",
      label, label_target, phase, expected, value, shown, mod, get("mod.baseline"), get("plink.offset"),
      get("plink.scale"), get("plink.active"), get("mod.active"))
    return math.abs(expected - value) < .006, value
  end

  wait(.25)
  local overall = snap("stopped idle", .4)
  R.StuffMIDIMessage(0, 0x90, 60, 127)
  wait(.25)
  overall = snap("stopped virtual MIDI note-on", .5) and overall
  R.StuffMIDIMessage(0, 0x80, 60, 0)
  wait(.25)
  overall = snap("stopped virtual MIDI note-off", .4) and overall

  R.SetEditCurPos(0, false, false)
  R.OnPlayButton()
  local clock = R.time_precise()
  for _, phase in ipairs({{.45, .35 + .15 / 127}, {.9, .4}, {1.3, .5}, {2.2, .35 + .15 * 65 / 127}}) do
    while R.GetPlayPosition() < phase[1] do
      assert(R.time_precise() - clock < 7, "Playback stalled")
      coroutine.yield()
    end
    overall = snap("MIDI item", phase[2]) and overall
  end
  if s.zero then
    s.zero()
    wait(.1)
    overall = snap("zero depth during playback",.4) and overall
    s.set_absolute(.6)
    wait(.10)
    overall = snap("immediate base during playback",.6) and overall
  end
  R.OnStopButton()
  wait(.18)
  if s.zero then
    s.set_absolute(.4)
    s.low,s.high=.05,.1
    s.update_link()
  end

  local function midi(velocity)
    R.StuffMIDIMessage(0, velocity>0 and 0x90 or 0x80, 60, velocity)
  end
  local function sample_value()
    for i=0,R.TrackFX_GetCount(track)-1 do
      if R.TrackFX_GetFXGUID(track,i)==guid then
        return R.TrackFX_GetParamNormalized(track,i,p)
      end
    end
    error("Instrument moved outside the chain")
  end
  if s.zero then
    local function send_and_measure(expected)
      local injection = R.time_precise()
      midi(127)
      local observed
      repeat
        coroutine.yield()
        if math.abs(sample_value()-expected)<.006 then observed=R.time_precise()-injection end
      until observed or R.time_precise()-injection>.3
      if not observed then snap("latency observation outside deadline",expected) end
      assert(observed, "Live note did not reach expected target")
      trace("%s host readback within %.2f ms of virtual MIDI injection (observation bound)",label,1000*observed)
      midi(0)
      wait(.12)
    end
    send_and_measure(.5)
    s.sensitivity=2
    s.update_link()
    midi(64)
    wait(.15)
    overall = snap("sensitivity 2x at velocity 64", .5) and overall
    midi(0)
    wait(.10)
    s.sensitivity,s.reverse=1,true
    s.update_link()
    midi(127)
    wait(.12)
    overall = snap("reversed maximum velocity", .35) and overall
    midi(0)
    wait(.12)
    s.reverse,s.attack,s.release=false,180,180
    s.update_link()
    midi(127)
    wait(.075)
    local rising=sample_value()
    trace("%s Attack 180 ms at 75 ms: %.8f",label,rising)
    assert(rising>.409 and rising<.48,"Attack must be gradual in the real target")
    wait(.85)
    overall = snap("after Attack", .5) and overall
    midi(0)
    wait(.075)
    local falling=sample_value()
    trace("%s Release 180 ms at 75 ms: %.8f",label,falling)
    assert(falling>.42 and falling<.492,"Release must be gradual in the real target")
    wait(.85)
    overall = snap("after Release", .4) and overall
    s.zero()
    wait(.15)
    overall = snap("immediate zero depth at nonzero base", .4) and overall
    s.set_absolute(0)
  else
    s.absolute, s.low, s.high = 0, 0, 0
    s.update_link()
  end
  wait(.25)
  overall = snap("zero base / zero depth", 0) and overall
  R.StuffMIDIMessage(0, 0x90, 60, 127)
  wait(.25)
  overall = snap("zero depth under MIDI", 0) and overall
  R.StuffMIDIMessage(0, 0x80, 60, 0)
  s.toggle()
  wait(.15)
  overall = snap("disabled", 0) and overall
  for i = 0, R.TrackFX_GetCount(track) - 1 do
    if R.TrackFX_GetFXGUID(track, i) == guid then fx = i break end
  end
  assert(R.TrackFX_SetParamNormalized(track, fx, p, .82))
  wait(.15)
  overall = snap("manual after disable", .82) and overall
  if s.remove then
    assert(#s.matrix()==1 and not s.matrix()[1].active, "Disabled link mapping missing")
    s.toggle()
    wait(.15)
    overall = snap("reactivated", 0) and overall
    local function find(g, param)
      s.refresh()
      for i,t in ipairs(s.targets) do
        if t.guid==g and t.p==param then s.target=i; return end
      end
      error("Could not recover the parameter by FX GUID and parameter")
    end
    if label=="ReaEQ" then
      s.remove()
      assert(#s.matrix()==0,"Effect link remained after removal")
      R.DeleteTrack(track)
      return overall
    end
    local second
    for i,t in ipairs(s.targets) do
      if t.guid==guid and t.p~=p and
          (t.pn=="Tune" or t.pn=="A Osc 1 Pitch" or t.pn:lower():find("saw mix",1,true)) then
        s.target,second=i,t.p
        break
      end
    end
    assert(second,"Missing second independent target")
    s.source,s.absolute,s.low,s.high=8,.5,0,.25
    s.sensitivity,s.attack,s.release=1,0,0
    s.link()
    wait(.1)
    assert(#s.matrix()==2,"Two independent links not found")
    midi(127)
    wait(.15)
    assert(math.abs(sample_value())<.005,"Second link changed the first target")
    for _,m in ipairs(s.matrix()) do
      if s.targets[m.index].p==second then
        assert(math.abs(m.actual-.75)<.012,"Second target did not respond independently")
      end
    end
    midi(0)
    wait(.1)
    local function process_seconds()
      local f=assert(io.open("/proc/self/stat","r"))
      local line=f:read("*l")
      f:close()
      local fields={}
      for token in line:match("^%d+ %(.+%) (.+)$"):gmatch("%S+") do fields[#fields+1]=token end
      return (tonumber(fields[12])+tonumber(fields[13]))/assert(tonumber(os.getenv("EVENT_REALTIME_CLOCK_TICKS")))
    end
    local function measure_cpu()
      midi(127)
      wait(.25)
      local wall,cpu=R.time_precise(),process_seconds()
      wait(1.35)
      local utilisation=100*(process_seconds()-cpu)/(R.time_precise()-wall)
      midi(0)
      wait(.10)
      return utilisation
    end
    local active_cpu=measure_cpu()
    for _,m in ipairs(s.matrix()) do R.TrackFX_SetEnabled(track,m.src,false); assert(not R.TrackFX_GetEnabled(track,m.src)) end
    local bypass_cpu=measure_cpu()
    for _,m in ipairs(s.matrix()) do R.TrackFX_SetEnabled(track,m.src,true); assert(R.TrackFX_GetEnabled(track,m.src)) end
    trace("%s REAPER process CPU, percent of one core: two sources %.2f, sources bypassed %.2f",
      label,active_cpu,bypass_cpu)
    local name=label:gsub(" ","-")
    local function render(suffix)
      R.GetSet_LoopTimeRange(true,false,0,3,false)
      R.GetSetProjectInfo(P,"RENDER_SETTINGS",0,true)
      R.GetSetProjectInfo(P,"RENDER_BOUNDSFLAG",2,true)
      R.GetSetProjectInfo(P,"RENDER_SRATE",48000,true)
      R.GetSetProjectInfo(P,"RENDER_CHANNELS",2,true)
      R.GetSetProjectInfo_String(P,"RENDER_FILE",dir,true)
      R.GetSetProjectInfo_String(P,"RENDER_FORMAT","ZXZhdxgAAA==",true)
      R.GetSetProjectInfo_String(P,"RENDER_PATTERN",name.."-linked-"..suffix,true)
      R.Main_OnCommand(42230,0)
      local f=assert(io.open(dir.."/"..name.."-linked-"..suffix..".wav","rb"))
      f:close()
    end
    render("modulated")
    s.toggle()
    render("base")
    s.toggle()
    local target_fx
    for i=0,R.TrackFX_GetCount(track)-1 do
      if R.TrackFX_GetFXGUID(track,i)==guid then target_fx=i;break end
    end
    local foreign_param=p+1
    if foreign_param==second then foreign_param=p+2 end
    assert(foreign_param<R.TrackFX_GetNumParams(track,target_fx))
    local foreign=assert(R.GetFXEnvelope(track,target_fx,foreign_param,true))
    local _,foreign_guid=R.GetSetEnvelopeInfo_String(foreign,"GUID","",false)
    find(guid,foreign_param)
    assert(not pcall(s.link),"Foreign automation accepted as free target")
    find(guid,second)
    local path=dir.."/"..name.."-links.RPP"
    R.Main_SaveProjectEx(P,path,0)
    R.Main_openProject("noprompt:"..path)
    wait(.2)
    local reopened,newpath=R.EnumProjects(-1,"")
    assert(newpath==path,"Project reload failed")
    P=reopened
    track=assert(R.GetTrack(P,0))
    R.SetOnlyTrackSelected(track)
    find(guid,p)
    assert(#s.matrix()==2,"Two connections were not restored")
    overall = snap("first target after project reload",0) and overall
    midi(127)
    wait(.15)
    for _,m in ipairs(s.matrix()) do
      if s.targets[m.index].p==second then
        assert(math.abs(m.actual-.75)<.012,"Restored link did not react to MIDI")
      end
    end
    midi(0)
    wait(.10)
    find(guid,second)
    s.remove()
    find(guid,p)
    s.remove()
    assert(#s.matrix()==0, "Removed link still appears in the matrix")
    for i=0,R.TrackFX_GetCount(track)-1 do
      if R.TrackFX_GetFXGUID(track,i)==guid then fx=i;break end
    end
    local preserved=assert(R.GetFXEnvelope(track,fx,foreign_param,false))
    local _,preserved_guid=R.GetSetEnvelopeInfo_String(preserved,"GUID","",false)
    assert(foreign_guid==preserved_guid,"Foreign automation envelope changed")
    assert(R.TrackFX_SetParamNormalized(track, fx, p, .29))
    wait(.15)
    overall = snap("manual after unlink", .29) and overall
  end
  R.DeleteTrack(track)
  return overall
end

local function run()
  trace("REAPER %s | %s", R.GetAppVersion(), srcfile)
  assert(filename == "" and R.CountTracks(P) == 0, "Expected empty project")
  R.Audio_Init()
  wait(.25)
  local audio = R.Audio_IsRunning()
  local _, mode = R.GetAudioDeviceInfo("MODE")
  local _, rate = R.GetAudioDeviceInfo("SRATE")
  local _, block = R.GetAudioDeviceInfo("BSIZE")
  trace("audio running %s | mode %s | rate %s | block %s", tostring(audio), mode or "", rate or "", block or "")
  assert(audio == 1 or audio == true, "Live audio engine is stopped")
  local all = true
  for _, spec in ipairs({
    {"Bazille", "VST3", {"^filt.*cutoff", "cutoff"}},
    {"Surge XT", "VST3", {"^filter 1 cutoff", "cutoff"}},
    {"ReaSynth", "VST", {"square.*mix", "saw.*mix", "saw"}},
    {"ReaEQ", "VST", {"^freq", "frequency"}},
  }) do
    local ok, pass = xpcall(function() return exercise(table.unpack(spec)) end, debug.traceback)
    if not ok then
      trace("%s FAIL %s", spec[1], pass)
      R.OnStopButton()
      local track = R.GetTrack(P, 0)
      if track then R.DeleteTrack(track) end
    end
    if not ok or not pass then all = false end
  end
  assert(all, "At least one controller test failed")
end

local thread = coroutine.create(run)
local function tick()
  local ok, err = coroutine.resume(thread)
  if ok and coroutine.status(thread) ~= "dead" then
    R.defer(tick)
    return
  end
  if not ok then trace("%s", debug.traceback(thread, err)) end
  local f = assert(io.open(report .. ".tmp", "w"))
  f:write(ok and "PASS\n" or "FAIL\n", table.concat(log, "\n"), "\n")
  assert(f:close())
  assert(os.rename(report .. ".tmp", report))
end
R.defer(tick)
