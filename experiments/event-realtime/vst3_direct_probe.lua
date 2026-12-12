-- Direct parameter acceptance: real VST3, no JSFX or parameter link.
local R=reaper
local report=assert(os.getenv("EVENT_REALTIME_REPORT"))
local P,name=R.EnumProjects(-1,"")
local log={}
local function run()
 assert(name=="" and R.CountTracks(P)==0,"Expected empty project")
 R.InsertTrackAtIndex(0,true)
 local tr=assert(R.GetTrack(P,0))
 local dst=R.TrackFX_AddByName(tr,"VST3i: Surge XT",false,1)
 if dst<0 then dst=R.TrackFX_AddByName(tr,"Surge XT",false,1) end
 for i=0,10000 do
  if dst>=0 then break end
  local ok,n=R.EnumInstalledFX(i)
  if not ok then break end
  log[#log+1]="Installed: "..n
  if n:find("Surge XT",1,true) and not n:find("Effects",1,true) and n:find("VST3",1,true) then dst=R.TrackFX_AddByName(tr,n,false,1);if dst>=0 then log[#log+1]=n;break end end
 end
 assert(dst>=0,"Surge XT VST3 instrument not discovered")
 local _,actualName=R.TrackFX_GetFXName(tr,dst,"")
 assert(actualName:find("VST3",1,true) and actualName:find("Surge XT",1,true) and not actualName:find("Effects",1,true),"Wrong plugin: "..actualName)
 log[#log+1]="Loaded: "..actualName
 local p
 for i=0,R.TrackFX_GetNumParams(tr,dst)-1 do
  local _,n=R.TrackFX_GetParamName(tr,dst,i,"")
  log[#log+1]=i.." "..n
  local low=n:lower()
  if not p and low:find("cutoff",1,true) and not low:find("mod",1,true) then p=i end
 end
 assert(p,"No cutoff parameter")
 log[#log+1]="Selected parameter "..p
 local item=assert(R.CreateNewMIDIItemInProj(tr,0,4,false))
 local take=assert(R.GetActiveTake(item))
 assert(R.MIDI_InsertNote(take,false,false,R.MIDI_GetPPQPosFromProjTime(take,.25),R.MIDI_GetPPQPosFromProjTime(take,3.5),0,60,100,true))
 R.MIDI_Sort(take)
 R.SetMediaTrackInfo_Value(tr,"I_SELECTED",1)
 R.GetSet_LoopTimeRange(true,false,0,4,false)
 R.GetSetProjectInfo(P,"RENDER_SETTINGS",0,true)
 R.GetSetProjectInfo(P,"RENDER_BOUNDSFLAG",2,true)
 R.GetSetProjectInfo(P,"RENDER_SRATE",48000,true)
 R.GetSetProjectInfo(P,"RENDER_CHANNELS",2,true)
 R.GetSetProjectInfo_String(P,"RENDER_FILE",report:match("^(.*)/"),true)
 
 R.GetSetProjectInfo_String(P,"RENDER_FORMAT","ZXZhdxgAAA==",true)

 for _,v in ipairs({0,.37,.8,0}) do
  assert(R.TrackFX_SetParamNormalized(tr,dst,p,v),"Write failed")
  local actual=R.TrackFX_GetParamNormalized(tr,dst,p)
  log[#log+1]=string.format("write %.3f read %.6f",v,actual)
  assert(math.abs(actual-v)<.002,"Readback mismatch")
  R.GetSetProjectInfo_String(P,"RENDER_PATTERN","direct-"..#log,true)
  log[#log+1]="render direct-"..(#log)..".wav"
  R.Main_OnCommand(42230,0)
 end
end
local ok,err=xpcall(run,debug.traceback)
local f=assert(io.open(report,"w"))
f:write(ok and "PASS\n" or "FAIL\n",table.concat(log,"\n"),"\n",tostring(err or ""),"\n")
f:close()
