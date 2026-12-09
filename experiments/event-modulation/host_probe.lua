-- Event Modulation Studio: isolated native host probe 0.1.1-dev
-- Run ONLY in a new empty unsaved project. Leaves a test track for listening on success.
local R=reaper
local dir=debug.getinfo(1,"S").source:sub(2):match("^(.*[/\\])") or "./"
local E=dofile(dir.."engine.lua")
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
    for _,t in ipairs(chosen) do
      assert(not R.GetFXEnvelope(tr,fx,t.p,false))
      local _,lo,hi=R.TrackFX_GetParam(tr,fx,t.p)
      local base=R.TrackFX_GetParamNormalized(tr,fx,t.p)
      local depth=base<.5 and .3 or -.3
      local points=E.plan(notes,{base=base,depth=depth,shape="arch",source="velocity"})
      local env=assert(R.GetFXEnvelope(tr,fx,t.p,true))
      local mode=R.GetEnvelopeScalingMode(env)
      for i=R.CountEnvelopePoints(env)-1,0,-1 do assert(R.DeleteEnvelopePointEx(env,-1,i)) end
      local function put(time,v)
        assert(R.InsertEnvelopePoint(env,time,R.ScaleToEnvelopeMode(mode,lo+v*(hi-lo)),0,0,false,true))
      end
      put(0,base)
      for _,p in ipairs(points) do put(p.t,p.v) end
      R.Envelope_SortPoints(env)
      assert(R.CountEnvelopePoints(env)==#points+1,"Punktanzahl stimmt nicht")
      for i,p in ipairs(points) do
        local got,time,value=R.GetEnvelopePoint(env,i)
        assert(got and math.abs(time-p.t)<1e-6,"Zeitpunkt stimmt nicht")
        local normalized=(R.ScaleFromEnvelopeMode(mode,value)-lo)/(hi-lo)
        assert(math.abs(normalized-p.v)<1e-6,"Parameterwert stimmt nicht")
      end
      log(t.name..": "..#points.." Kurvenpunkte gelesen und verglichen")
    end
    local afterOk,after=R.MIDI_GetAllEvts(take,"")
    assert(afterOk and before==after,"MIDI verändert")
    log("MIDI bytegleich")
  end,debug.traceback)
  R.Undo_EndBlock2(P,label,-1)
  if not ok then
    if R.Undo_CanUndo2(P)==label then R.Undo_DoUndo2(P) end
    error(err)
  end
  assert(R.Undo_CanUndo2(P)==label,"Undo-Eintrag fehlt")
  R.Undo_DoUndo2(P)
  assert(R.CountTracks(P)==0 and R.CountMediaItems(P)==0,"Undo hat Testprojekt nicht geleert")
  log("Undo: Testspur und MIDI entfernt")
  assert(R.Undo_CanRedo2(P)==label,"Redo-Eintrag fehlt")
  R.Undo_DoRedo2(P)
  assert(R.CountTracks(P)==1 and R.CountMediaItems(P)==1,"Redo fehlgeschlagen")
  log("Redo: Testspur und MIDI wiederhergestellt")
  R.UpdateArrange()
  R.ShowConsoleMsg("Event Modulation Host Probe 0.1.1-dev\n"..table.concat(report,"\n").."\nOFFEN: hörbare Wiedergabe, GUI, aktive Modulationskonflikte.\n")
end
local ok,err=xpcall(run,debug.traceback)
if ci then
  local f=assert(io.open(ci,"w"))
  f:write(ok and "PASS\n" or ("FAIL\n"..tostring(err).."\n"))
  f:close()
elseif not ok then R.ShowConsoleMsg("HOST PROBE FAILED\n"..tostring(err).."\n") end
