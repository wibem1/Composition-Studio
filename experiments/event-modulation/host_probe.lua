-- Event Modulation Studio: isolated native host probe 0.6.0-test1
-- Run ONLY in a new empty unsaved project. Leaves a test track for listening on success.
local R=reaper
local dir=debug.getinfo(1,"S").source:sub(2):match("^(.*[/\\])") or "./"
local E=dofile(dir.."engine.lua")
local H=dofile(dir.."host.lua")
local P,filename=R.EnumProjects(-1,"")
local ci=os.getenv("EVENT_MODULATION_REPORT")
local report={}
local function run()
  assert(filename=="" and R.CountTracks(P)==0 and R.CountMediaItems(P)==0,"Bitte ein neues, leeres, ungespeichertes Projekt öffnen.")
  assert(R.GetPlayState()==0,"Wiedergabe stoppen.")
  if not ci and R.ShowMessageBox("Im leeren Projekt wird eine Testspur mit ReaSynth und zwei Parameterkurven angelegt. Fortfahren?","Event Modulation Host Probe",1)~=1 then return end
  local label="Event Modulation Host Probe "..tostring(R.time_precise())
  local function log(s) report[#report+1]=s end
  R.Undo_BeginBlock2(P)
  local ok,err=xpcall(function()
    R.InsertTrackAtIndex(0,true)
    local tr=assert(R.GetTrack(P,0))
    R.GetSetMediaTrackInfo_String(tr,"P_NAME","Event Modulation Test",true)
    local fx=R.TrackFX_AddByName(tr,"ReaSynth",false,1)
    assert(fx>=0,"ReaSynth nicht verfügbar")
    local item=assert(R.CreateNewMIDIItemInProj(tr,0,4,false))
    local take=assert(R.GetActiveTake(item))
    local notes={}
    for _,n in ipairs({{.25,1.25,60,100},{.75,1.75,67,85},{2,3.5,64,110}}) do
      local a,b=R.MIDI_GetPPQPosFromProjTime(take,n[1]),R.MIDI_GetPPQPosFromProjTime(take,n[2])
      assert(R.MIDI_InsertNote(take,true,false,a,b,0,n[3],n[4],true))
      notes[#notes+1]={a=n[1],b=n[2],pitch=n[3],vel=n[4]}
    end
    R.MIDI_Sort(take)
    local beforeOk,before=R.MIDI_GetAllEvts(take,"")
    assert(beforeOk)
    local chosen={}
    for p=0,R.TrackFX_GetNumParams(tr,fx)-1 do
      local _,name=R.TrackFX_GetParamName(tr,fx,p,"")
      local lower=name:lower()
      if lower:find("attack",1,true) or lower:find("release",1,true) then
        chosen[#chosen+1]={p=p,name=name}
      end
      if #chosen==2 then break end
    end
    assert(#chosen==2,"ReaSynth Attack/Release nicht gefunden")
    local _,tid=R.GetSetMediaItemTakeInfo_String(take,"GUID","",false)
    local targets={}
    for _,t in ipairs(chosen) do
      local _,lo,hi=R.TrackFX_GetParam(tr,fx,t.p)
      local base=R.TrackFX_GetParamNormalized(tr,fx,t.p)
      local depth=base<.5 and .3 or -.3
      targets[#targets+1]={fx=fx,p=t.p,lo=lo,hi=hi,base=base,take=tid,depth=depth,shape="arch",source="velocity",peak=.5,height=1,duration_ref=1,points=E.plan(notes,{base=base,depth=depth,shape="arch",source="velocity"})}
    end
    -- Close fixture undo block before shared adapter starts its own block.
    R.Undo_EndBlock2(P,label,-1)
    local p=targets[1].p
    H.check(P,tr,fx,p)
    assert(R.TrackFX_SetNamedConfigParm(tr,fx,"param."..p..".mod.active","1"))
    assert(R.TrackFX_SetNamedConfigParm(tr,fx,"param."..p..".lfo.active","1"))
    local accepted,reason=pcall(H.check,P,tr,fx,p)
    assert(not accepted and tostring(reason):find("Active or unknown modulation",1,true),"Active modulation not protected")
    assert(R.TrackFX_SetNamedConfigParm(tr,fx,"param."..p..".lfo.active","0"))
    assert(R.TrackFX_SetNamedConfigParm(tr,fx,"param."..p..".mod.active","0"))
    H.check(P,tr,fx,p)
    log("Fresh and disabled modulation accepted, active modulation protected")
    H.apply(P,tr,targets)
    local function verify_curves()
      for _,t in ipairs(targets) do
        local old=assert(H.load(tr,fx,t.p),"Missing saved settings")
        assert(old.take==tid and math.abs(old.depth-t.depth)<1e-10)
        local env=assert(R.GetFXEnvelope(tr,fx,t.p,false))
        local mode=R.GetEnvelopeScalingMode(env)
        assert(R.CountEnvelopePoints(env)==#t.points+1)
        for i,p in ipairs(t.points) do
          local got,time,value=R.GetEnvelopePoint(env,i)
          assert(got and math.abs(time-p.t)<1e-6)
          assert(math.abs((R.ScaleFromEnvelopeMode(mode,value)-t.lo)/(t.hi-t.lo)-p.v)<1e-6)
          local evaluated,actual=R.Envelope_Evaluate(env,p.t,48000,1)
          assert(evaluated>0 and math.abs(actual-value)<1e-6,"REAPER envelope evaluation mismatch")
        end
        log("REAPER FX envelope points and evaluation verified: "..#t.points)
      end
    end
    verify_curves()
    local undo=R.Undo_CanUndo2(P)
    assert(undo and undo:find("Event Modulation Studio",1,true),"Adapter undo missing")
    assert(R.Undo_DoUndo2(P)>0)
    tr=assert(R.GetTrack(P,0))
    for _,t in ipairs(targets) do
      assert(not R.GetFXEnvelope(tr,fx,t.p,false),"Undo left automation behind")
      assert(not H.load(tr,fx,t.p),"Undo left settings behind")
    end
    assert(R.Undo_DoRedo2(P)>0)
    tr=assert(R.GetTrack(P,0))
    verify_curves()
    log("Native undo/redo verified for envelopes and settings")
    if ci then
      local file=ci..".rpp"
      R.Main_SaveProjectEx(P,file,0)
      local f=assert(io.open(file,"rb"));f:close()
      R.Main_openProject("noprompt:"..file)
      local opened
      P,opened=R.EnumProjects(-1,"")
      assert(opened==file,"REAPER did not reopen saved project")
      tr=assert(R.GetTrack(P,0))
      verify_curves()
      log("Saved and reopened project: both envelopes and settings retained")
    end
    take=assert(R.GetActiveTake(R.GetTrackMediaItem(tr,0)))
    local t=targets[1]
    local env=assert(R.GetFXEnvelope(tr,fx,t.p,false))
    assert(R.InsertEnvelopePoint(env,3.8,.123,0,0,false,false))
    local _,edited=R.GetEnvelopeStateChunk(env,"",false)
    assert(not pcall(H.apply,P,tr,targets),"Replacement of an edited envelope was allowed")
    assert(select(2,R.GetEnvelopeStateChunk(env,"",false))==edited,"Edited curve changed")
    local foreign=0
    while foreign==targets[1].p or foreign==targets[2].p do foreign=foreign+1 end
    local foreign_env=assert(R.GetFXEnvelope(tr,fx,foreign,true))
    local _,foreign_before=R.GetEnvelopeStateChunk(foreign_env,"",false)
    local candidate={}
    for k,v in pairs(t) do candidate[k]=v end
    local free=foreign+1
    while free==targets[1].p or free==targets[2].p do free=free+1 end
    candidate.p=free
    local conflict={}
    for k,v in pairs(t) do conflict[k]=v end
    conflict.p=foreign
    assert(not pcall(H.apply,P,tr,{candidate,conflict}),"Foreign curve was accepted")
    assert(not R.GetFXEnvelope(tr,fx,free,false),"Conflicting batch partially applied")
    assert(select(2,R.GetEnvelopeStateChunk(foreign_env,"",false))==foreign_before,"Foreign curve changed")
    log("Existing, edited and foreign automation protected; conflicting batch left untouched")
    local afterOk,after=R.MIDI_GetAllEvts(take,"")
    assert(afterOk and before==after,"MIDI verändert")
    log("MIDI bytegleich")
  end,debug.traceback)
  if not ok then error(err) end
  R.UpdateArrange()
  R.ShowConsoleMsg("Event Modulation Host Probe 0.6.0-test1\n"..table.concat(report,"\n").."\nOFFEN: hörbare Wiedergabe, GUI, Windows.\n")
end
local ok,err=xpcall(run,debug.traceback)
if ci then
  local f=assert(io.open(ci,"w"))
  f:write((ok and "PASS\n" or ("FAIL\n"..tostring(err).."\n"))..table.concat(report,"\n").."\n")
  f:close()
elseif not ok then R.ShowConsoleMsg("HOST PROBE FAILED\n"..tostring(err).."\n") end
