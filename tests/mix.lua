-- Real Mix Intelligence conflict/verification functions, simulated transport and worker.
local file=assert(io.open("Composition Studio.lua"))
local src=file:read("a");file:close()
local function part(a,b)
 local i=assert(src:find(a,1,true))
 return src:sub(i,assert(src:find(b,i,true))-1)
end
local w,decode,core,verify=assert(load(part("local function decode_engine_json","local function lily_composition_prompt")..
 part("local workflow_adapter={labels=","function workflow_adapter.normalize_guard")..
 part("local core=(function()","local receiver=(function()")..
 part("local verify=(function()","local function ensure_effects()")..
 "return workflow_adapter,decode_engine_json,core,verify"))()
local root=assert(arg[1]).."/"
local function write(k,val)
 local f=assert(io.open(root..k,"w"));f:write(w.encode(val));f:close()
end
local function read(k)
 local f=assert(io.open(root..k));local s=f:read("a");f:close();return decode(s)
end
local function yes()return true end
local function zero()return 0 end
local function noop()end
local function test(mode,i)
 local id=("%032x"):format(100+i)
 local stem="mix/"..id.."."
 local result="results/"..id..".json"
 local active,lock,revision,run,cursor=false,"",0,0,12
 local gain,fx,clock=.19366266655447931,1,10
 local R={time_precise=function()return clock end,
 GetMasterTrack=function()return "@master" end,
 GetMediaTrackInfo_Value=function(_,key) if key=="D_VOL" then return gain end;assert(key=="I_FXEN");return fx end,
 TimeMap2_timeToQN=function(_,x)return x end,genGuid=function()return ("%032x"):format(200+i) end,GetExtState=function()return lock end,
 SetExtState=function(_,_,v)lock=v end,DeleteExtState=function()lock="" end,
 GetPlayState=function()return active and 1 or 0 end,GetSetRepeat=zero,
 TimeMap2_QNToTime=function(_,x)return x end,EnumProjects=function()return "p" end,
 GetProjExtState=function()return 1,"p" end,GetCursorPositionEx=function()return cursor end,
 SetEditCurPos2=function(_,v)cursor=v end,TrackFX_GetCount=function()return 1 end,
 TrackFX_GetFXGUID=function(t)return t end,TrackFX_GetEnabled=yes,TrackFX_GetOffline=function()return false end,
 OnPlayButtonEx=function()active=true end,OnStopButtonEx=function()active=false end,
 GetPlayPositionEx=function()return 4.3 end,ValidatePtr=yes,GetProjectStateChangeCount=function()return revision end,
 file_exists=function()return false end,ExecProcess=function()return "0" end,ImGui_TextWrapped=noop,
 ImGui_BeginChild=function()return false end,ImGui_Button=function(_,text)return text:match("^Testen") end}
 local refs,targets={},{}
 for _,t in ipairs({"a","b"}) do
  local row={name=t,trackGuid=t,fxGuid=t,instance=t,instanceId=t,binding="stored"}
  refs[t]={row=row,t=t};targets[#targets+1]=row
 end
 local engine={ensure=noop,core=core,verify=verify,controller={master_id="m"}}
 function engine.controller.new()
  run=run+1
  local a=.1
  if run==2 and mode=="better" then a=.07943 end
  local frames={}
  for n=1,30 do
   frames[n]={window=n,a={a,0,0,0,0,0,0,0},b={.02,0,0,0,0,0,0,0},m={},
    power={a=a,b=.02,m=.15},peaks={a=.7,b=.3,m=.8},weighted=.15}
  end
  return {prepare=yes,rollback=yes,poll=yes,collector={complete=yes,frames=frames}}
 end
 local module=dofile("Codex Mix.lua")(R,engine,{snapshot=function()return {},refs end},decode,root,"/",write)
 local q={command=mode=="analyze" and "analyze_mix" or "optimize_mix",mode="proposal",requestId=id,startQN=0,endQN=4,targets=targets}
 module.start(q,"p");module.poll()
 if mode=="analyze" then assert(read(result).status=="analyzed" and lock=="" and cursor==12);return end
 assert(module.status()=="preparing")
 write(stem.."plan",{{id="a",hz=63,track=targets[1],before={volume=-3},after={volume=-4}}})
 module.poll();assert(module.status()=="ready")
 if mode=="race" then revision=1 end
 if mode=="preview" then gain=.18 end
 module.draw({});module.poll()
 if mode~="race" and mode~="preview" then
  assert(read(stem.."approve"))
  if mode=="gap" then gain=.2 end
  write(stem.."changed",{verified=true});module.poll()
  if mode~="gap" then
   assert(module.status()=="verifying")
   if mode=="master" then gain=.16 end
   if mode=="tiny" then gain=gain+1e-14 end
   if mode=="fx" then fx=0 end
   module.poll()
  end
 end
 local expected=mode=="better" and "applied" or ((mode=="preview" or mode=="race") and "discarded" or "restored")
 if mode=="preview" or mode=="race" then assert(not io.open(root..stem.."approve")) end
 if mode=="fx" or mode=="gap" or mode=="master" or mode=="tiny" or mode=="preview" then
  local err=read(result).interruption
  assert(err.code==(mode=="fx" and "master_fx" or "master_gain") and err.actual.fx==fx)
  assert(err.phase==(mode=="preview" and "ready" or mode=="gap" and "optimizing" or "verifying"))
  assert(not io.open(root..stem.."keep"))
 end
 assert(read(stem..(mode=="better" and "keep" or "abort")))
 write(stem.."done",{status=expected});module.poll()
 assert(not module.status() and not active and cursor==12 and lock=="" and read(result).status==expected)
 if mode=="master" then
  R.ImGui_Button=function(_,text)return text:match("^Mit aktuellem") end
  module.draw({});assert(not module.status())
  clock=clock+1;gain=.17;module.draw({})
  clock=clock+1.5;module.draw({});assert(not module.status())
  clock=clock+1;module.draw({});assert(module.status()=="measuring")
  local rid=R.genGuid()
  local retry=read("results/"..rid..".json")
  assert(retry.retryOf==id and retry.masterReference.gain==gain)
  module.poll();assert(module.status()=="preparing")
  assert(not io.open(root.."mix/"..rid..".approve"))
  module.close()
 end
end
for i,mode in ipairs({"analyze","better","worse","race","master","tiny","fx","gap","preview"}) do test(mode,i) end
print("PASS: mix analysis, comparison, rollback and changed project")
