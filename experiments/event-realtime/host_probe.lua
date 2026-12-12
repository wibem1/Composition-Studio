-- Native probe, isolated empty project; no VANIX binaries or credentials.
local R=reaper
local report=assert(os.getenv("EVENT_REALTIME_REPORT"))
local P,name=R.EnumProjects(-1,"")
local log={}
local function finish(ok,err)
 local f=assert(io.open(report,"w"))
 f:write(ok and "PASS\n" or "FAIL\n",table.concat(log,"\n"),"\n",tostring(err or ""), "\n")
 f:close()
end
local function run()
 assert(name=="" and R.CountTracks(P)==0,"Expected new empty project")
 R.InsertTrackAtIndex(0,true)
 local tr=assert(R.GetTrack(P,0))
 local src=R.TrackFX_AddByName(tr,"JS:CompositionStudio_EventRealtime_091.jsfx",false,1)
 assert(src>=0,"JSFX missing")
 local dst=R.TrackFX_AddByName(tr,"JS:Realtime Probe Target.jsfx",false,1)
 assert(dst>src,"Target missing")
 assert(R.TrackFX_GetNumParams(tr,src)>=12,"JSFX compilation or parameter count")
 local _,n=R.TrackFX_GetParamName(tr,src,1,"")
 assert(n=="Velocity output",n)
 assert(R.TrackFX_SetParam(tr,src,8,0))
 assert(R.TrackFX_SetParam(tr,src,9,0))
 local function set(k,v) assert(R.TrackFX_SetNamedConfigParm(tr,dst,"param.0."..k,tostring(v)),k) end
 set("plink.effect",src);set("plink.scale",1);set("plink.offset",0);set("mod.baseline",0);set("mod.active",1);set("plink.active",1)
 assert(not R.GetFXEnvelope(tr,dst,0,false),"Unexpected automation")
 local item=assert(R.CreateNewMIDIItemInProj(tr,0,4,false))
 local take=assert(R.GetActiveTake(item))
 for _,a in ipairs({{0.25,1.25,60,32},{0.75,1.5,67,96},{1.75,2.25,67,127},{2.75,3.75,55,64}}) do
  assert(R.MIDI_InsertNote(take,false,false,R.MIDI_GetPPQPosFromProjTime(take,a[1]),R.MIDI_GetPPQPosFromProjTime(take,a[2]),0,a[3],a[4],true))
 end
 R.MIDI_Sort(take)
 local ok,before=R.MIDI_GetAllEvts(take,"");assert(ok)
 R.SetMediaTrackInfo_Value(tr,"I_SELECTED",1)
 R.GetSet_LoopTimeRange(true,false,0,4,false)
 R.GetSetProjectInfo(P,"RENDER_SETTINGS",0,true)
 R.GetSetProjectInfo(P,"RENDER_BOUNDSFLAG",2,true)
 R.GetSetProjectInfo(P,"RENDER_SRATE",48000,true)
 R.GetSetProjectInfo(P,"RENDER_CHANNELS",2,true)
 R.GetSetProjectInfo_String(P,"RENDER_FILE",report:match("^(.*)/"),true)
 
 R.GetSetProjectInfo_String(P,"RENDER_FORMAT","ZXZhdxgAAA==",true)
 for source=0,7 do
  set("plink.param",source)
  R.GetSetProjectInfo_String(P,"RENDER_PATTERN","realtime-source-"..source,true)
  R.Main_OnCommand(42230,0)
 end
 set("plink.param",16)
 assert(R.TrackFX_SetParam(tr,src,15,2))
 for _,c in ipairs({{"range-low",.4,.05,.1,.5,1,0},{"range-high",.4,.05,.1,2,1,0},{"range-reverse",.4,.05,.1,2,1,1},{"zero",.37,0,0,8,1,0},{"disabled",.37,.2,.3,8,0,0},{"zero-origin",0,0,0,8,1,0}}) do
  assert(R.TrackFX_SetParam(tr,src,17,c[2]));assert(R.TrackFX_SetParam(tr,src,13,c[3]));assert(R.TrackFX_SetParam(tr,src,14,c[4]));assert(R.TrackFX_SetParam(tr,src,12,c[5]));assert(R.TrackFX_SetParam(tr,src,18,c[6]));assert(R.TrackFX_SetParam(tr,src,19,c[7]))
  R.GetSetProjectInfo_String(P,"RENDER_PATTERN",c[1],true);R.Main_OnCommand(42230,0)
 end
 assert(select(2,R.MIDI_GetAllEvts(take,""))==before,"MIDI changed")
 assert(not R.GetFXEnvelope(tr,dst,0,false),"Automation created")
 log[#log+1]="Host configured and render requested; waveform verification required."
end
local ok,err=xpcall(run,debug.traceback)
finish(ok,err)
