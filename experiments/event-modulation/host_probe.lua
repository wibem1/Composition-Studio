-- Event Modulation Studio: isolated native host probe 0.2.1-dev
-- Run ONLY in a new empty unsaved project. Leaves a test track for listening on success.
local R=reaper
local dir=debug.getinfo(1,"S").source:sub(2):match("^(.*[/\\])") or "./"
local E=dofile(dir.."engine.lua")
local H=dofile(dir.."host.lua")
local P,filename=R.EnumProjects(-1,"")
local ci=os.getenv("EVENT_MODULATION_REPORT")
local function run()
  assert(filename=="" and R.CountTracks(P)==0 and R.CountMediaItems(P)==0,"Bitte ein neues, leeres, ungespeichertes Projekt öffnen.")
  assert(R.GetPlayState()==0,"Wiedergabe stoppen.")
  if not ci and R.ShowMessageBox("Im leeren Projekt wird eine Testspur mit ReaSynth und zwei Parameterkurven angelegt. Fortfahren?","Event Modulation Host Probe",1)~=1 then return end
  local label="Event Modulation Host Probe "..tostring(R.time_precise())
  local report={}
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
    local function inspect(label,p)
      local fields={}
      for _,k in ipairs({"mod.active","plink.active","lfo.active","acs.active"}) do
        local ok,v=R.TrackFX_GetNamedConfigParm(tr,fx,"param."..p.."."..k)
        fields[#fields+1]=k.."="..tostring(ok).."/"..tostring(v)
      end
      return label..": "..table.concat(fields," ")
    end
    local p=targets[1].p
    local diagnostics={inspect("fresh",p)}
    for _,value in ipairs({"1","0"}) do
      local ok=R.TrackFX_SetNamedConfigParm(tr,fx,"param."..p..".mod.active",value)
      local lfo=R.TrackFX_SetNamedConfigParm(tr,fx,"param."..p..".lfo.active",value)
      diagnostics[#diagnostics+1]=inspect("set "..value.." mod="..tostring(ok).." lfo="..tostring(lfo),p)
    end
    error("API DIAGNOSTICS\n"..table.concat(diagnostics,"\n"))
    H.apply(P,tr,targets)
    for _,t in ipairs(targets) do
      local old=assert(H.load(P,tr,fx,t.p))
      assert(old.take==tid and math.abs(old.depth-t.depth)<1e-10)
      assert(H.check(P,tr,fx,t.p,tid))
      local env=assert(R.GetFXEnvelope(tr,fx,t.p,false))
      local mode=R.GetEnvelopeScalingMode(env)
      assert(R.CountEnvelopePoints(env)==#t.points+1)
      for i,p in ipairs(t.points) do
        local got,time,value=R.GetEnvelopePoint(env,i)
        assert(got and math.abs(time-p.t)<1e-6)
        assert(math.abs((R.ScaleFromEnvelopeMode(mode,value)-t.lo)/(t.hi-t.lo)-p.v)<1e-6)
      end
      log("Shared adapter points verified: "..#t.points)
    end
    for _,t in ipairs(targets) do t.depth=t.depth*.5; t.points=E.plan(notes,t) end
    H.apply(P,tr,targets)
    local t=targets[1]
    local env=assert(R.GetFXEnvelope(tr,fx,t.p,false))
    assert(R.InsertEnvelopePoint(env,3.8,.123,0,0,false,false))
    assert(not pcall(H.check,P,tr,fx,t.p,tid),"Manual edit not protected")
    log("Manual envelope modification protected")
    local afterOk,after=R.MIDI_GetAllEvts(take,"")
    assert(afterOk and before==after,"MIDI verändert")
    log("MIDI bytegleich")
  end,debug.traceback)
  if not ok then error(err) end
  R.UpdateArrange()
  R.ShowConsoleMsg("Event Modulation Host Probe 0.2.1-dev\n"..table.concat(report,"\n").."\nOFFEN: hörbare Wiedergabe, GUI, erneutes Öffnen, Undo des gemeinsamen Adapters.\n")
end
local ok,err=xpcall(run,debug.traceback)
if ci then
  local f=assert(io.open(ci,"w"))
  f:write(ok and "PASS\n" or ("FAIL\n"..tostring(err).."\n"))
  f:close()
elseif not ok then R.ShowConsoleMsg("HOST PROBE FAILED\n"..tostring(err).."\n") end
