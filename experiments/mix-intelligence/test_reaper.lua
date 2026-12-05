-- Invoked by the native GitHub Actions job against a disposable resource directory.
local R=reaper
local result=assert(os.getenv("MI_RESULT"))
local package=assert(os.getenv("MI_PACKAGE"))
local dir=debug.getinfo(1,"S").source:sub(2):match("^(.*[/\\])")
local core=dofile(dir.."core.lua")
local receiver=dofile(dir.."receiver.lua")
local controller=dofile(dir.."controller.lua")
local verify=dofile(dir.."verify.lua")

local function write(status)
  local f=assert(io.open(result,"w"))
  f:write(status,"\n"); f:close()
end

local project=R.EnumProjects(-1,"")
local c,tracks,master,trial
local function fail(err)
  R.OnStopButtonEx(project)
  if c then c:rollback() end
  write("FAIL\n"..err)
end
local function expect(ok,detail)
  assert(ok,detail)
  return detail
end
local function assert_original_fx(track,guid)
  assert(R.TrackFX_GetFXGUID(track,0)==guid,"existing FX GUID changed")
end
local baseline_guid
local function instantiate(token)
  return controller.new(R,core,receiver,project,tracks,trial==2 and {[tracks[1].id]=true} or {},token,0.3,3.3)
end

local function play()
  assert(R.GetProjectLength(project)>3.6,"fixture items missing or too short")
  local audio_ok,rate=R.GetAudioDeviceInfo("SRATE")
  assert(audio_ok and tonumber(rate) and tonumber(rate)>0,"REAPER audio device is not initialized: "..tostring(rate))
  R.SetEditCurPos2(project,0,false,false)
  R.OnPlayButtonEx(project)
  return R.time_precise()
end

local started,wait_until,ending,max_pos
local function resume()
  wait_until=R.time_precise()+0.12
  started,ending,max_pos=nil,nil,0
end
local function tick()
  local ok,err=xpcall(function()
    local now=R.time_precise()
    if now<wait_until then R.defer(tick); return end
    if not started then
      started=play()
      R.defer(tick)
      return
    end
    local position=R.GetPlayPositionEx(project)
    max_pos=math.max(max_pos,position)
    assert(now-started<10,
      ("playback timeout (trial %d, candidate %s, state %d, furthest %.3f)")
        :format(trial,tostring(c.attempt),R.GetPlayState(),max_pos))
    if not ending then
      if R.GetPlayState()==1 then expect(c:poll(position)) end
      if R.GetPlayState()==1 and position>=3.6 then
        R.OnStopButtonEx(project)
        ending=now
        wait_until=now+0.12
      end
      R.defer(tick)
      return
    end
    local phase=expect(c:finish(verify.compare))
    if phase=="measure" then resume(); R.defer(tick); return end
    assert(phase=="preview",c.reason)
    assert(#c.baseline>=26 and c.best.match>0)
    local targets={}
    for _,cut in ipairs(c.best.plan) do targets[cut.id]=cut end
    assert(targets[tracks[2].id] and targets[tracks[4].id],"expected independent pad and bass corrections")
    assert(not targets[tracks[1].id] and not targets[tracks[3].id],"unexpected corrections")
    local quiet,loud
    for _,frame in ipairs(c.baseline) do
      if frame.window==8 then quiet=frame elseif frame.window==12 then loud=frame end
    end
    assert(quiet and loud,"missing synchronization fixture windows")
    for _,t in ipairs(tracks) do
      assert(loud.power[t.id]>quiet.power[t.id]*2,"signal step misaligned on "..t.id)
    end
    assert_original_fx(tracks[1].ptr,baseline_guid)
    assert(R.TrackFX_GetCount(tracks[1].ptr)==1)
    expect(c:ab(false))
    assert(not R.TrackFX_GetEnabled(tracks[2].ptr,0))
    assert(R.TrackFX_GetParam(master,0,3)<0)
    expect(c:ab(true))
    assert(R.TrackFX_GetEnabled(tracks[2].ptr,0))
    if trial==1 then
      assert(c:rollback())
      assert(R.TrackFX_GetCount(tracks[2].ptr)==0 and R.TrackFX_GetCount(tracks[4].ptr)==0 and R.TrackFX_GetCount(master)==0)
      trial=2; c=instantiate(538); expect(c:prepare()); resume(); R.defer(tick); return
    end
    expect(c:commit())
    assert(R.TrackFX_GetCount(tracks[2].ptr)==1 and R.TrackFX_GetCount(tracks[4].ptr)==1 and R.TrackFX_GetCount(master)==0)
    assert(R.Undo_CanUndo2(project):find("Mix Intelligence",1,true))
    R.Undo_DoUndo2(project)
    assert(R.TrackFX_GetCount(tracks[2].ptr)==0 and R.TrackFX_GetCount(tracks[4].ptr)==0)
    assert_original_fx(tracks[1].ptr,baseline_guid)
    write(("PASS\nREAPER %s; %d baseline windows; pad and bass independently corrected; %d candidate passes; %.2f dB A/B trim")
      :format(R.GetAppVersion(),#c.baseline,c.attempt,c.best.match))
  end,debug.traceback)
  if not ok then fail(err) end
end

local ok,err=xpcall(function()
  local installs=0
  local env=setmetatable({reaper=setmetatable({ShowMessageBox=function(message,_,kind)
    if kind==4 then return 6 end
    assert(message:match("^Installiert"),message)
    installs=installs+1
    return 0
  end},{__index=R})},{__index=_G})
  assert(loadfile(package,"t",env))()
  assert(loadfile(package,"t",env))()
  assert(installs==2,"install and repeat update")
  local launcher=R.GetResourcePath().."/Scripts/Mix Intelligence/Mix Intelligence.lua"
  assert(loadfile(launcher))
  assert(R.AddRemoveReaScript(true,0,launcher,true)>0,"installed action missing")

  R.Audio_Init()
  master=R.GetMasterTrack(project)
  tracks={}
  for i,name in ipairs({"lead","pad","kick","bass"}) do
    R.InsertTrackAtIndex(i-1,true)
    local ptr=R.GetTrack(project,i-1)
    R.GetSetMediaTrackInfo_String(ptr,"P_NAME",name,true)
    local item=R.AddMediaItemToTrack(ptr)
    local take=R.AddTakeToMediaItem(item)
    local wav=assert(os.getenv("MI_WAV_DIR")).."/"..name..".wav"
    local source=assert(R.PCM_Source_CreateFromFile(wav))
    assert(R.SetMediaItemTake_Source(take,source))
    R.SetMediaItemInfo_Value(item,"D_LENGTH",5)
    tracks[i]={ptr=ptr,id=R.GetTrackGUID(ptr)}
  end
  assert(R.TrackFX_AddByName(tracks[1].ptr,"ReaEQ",false,-1)==0,"ReaEQ not found")
  baseline_guid=R.TrackFX_GetFXGUID(tracks[1].ptr,0)
  R.UpdateArrange()
  trial=1; c=instantiate(537); expect(c:prepare()); resume()
  R.defer(tick)
end,debug.traceback)
if not ok then fail(err) end
