-- Actual Studio controller, bridge state machine, verifier and EQ planner.
-- Only REAPER and the stream of synchronized meter frames are simulated.
local file=assert(io.open("Composition Studio.lua"))
local src=file:read("a");file:close()
local start=assert(src:find("local core=(function()",1,true))
local core,controller,verify=assert(load(src:sub(start,assert(src:find("local function ensure_effects()",start,true))-1)..
 "return core,controller,verify"))()
local function zero()return 0 end
local function yes()return true end
local function noop()end
local function test(mode)
 local selective=mode:match("^sel")
 local adaptive=mode:match("^search")
 local winner=tonumber(mode:match("^search(%d)$"))
 local playing,clock,rev,cursor,lock,run,undo=false,1,0,9,"",0,0
 local ids={"a","b","c"}
 local refs,targets,fx={}, {},{master={}}
 local report,click
 for _,id in ipairs(ids) do
  local t={name=id,trackGuid=id,fxGuid=id,instance=id,instanceId=id,binding="stored",protected=id=="c" and mode=="protect"}
  refs[id]={row=t,t=id};targets[#targets+1]=t
  fx[id]={{id=id},{id="original-"..id}}
 end
 fx.a[2][0]=63;fx.a[2][1]=-2.52
 local R={TrackFX_GetFXName=function(t,i)return true,t=="a" and i==1 and "JS: Mix Intelligence Cut" or "Instrument" end,time_precise=function()return clock end,GetExtState=function()return lock end,
 SetExtState=function(_,_,v)lock=v end,DeleteExtState=function()lock="" end,
 GetPlayState=function()return playing and 1 or 0 end,GetSetRepeat=zero,
 TimeMap2_QNToTime=function(_,x)return x end,TimeMap2_timeToQN=function(_,x)return x end,
 EnumProjects=function()return "p" end,GetProjExtState=function()return 1,"p" end,
 GetCursorPositionEx=function()return cursor end,SetEditCurPos2=function(_,v)cursor=v end,
 OnPlayButtonEx=function()playing=true end,OnStopButtonEx=function()playing=false end,
 GetPlayPositionEx=function()return 4.3 end,ValidatePtr=yes,ValidatePtr2=yes,
 GetProjectStateChangeCount=function()return rev end,GetMasterTrack=function()return "master" end,
 GetMediaTrackInfo_Value=function(t,k)
  if t=="master" and k=="D_VOL" and mode=="master" and run==2 then return .8 end
  return ({D_VOL=1,I_FXEN=1,I_NCHAN=2,B_MAINSEND=1,D_WIDTH=1})[k] or 0
 end,
 GetGlobalAutomationOverride=function()return -1 end,Master_GetPlayRate=function()return 1 end,
 GetTrack=function(_,i)return ids[i+1] end,GetTrackGUID=function(t)return t end,
 CountTracks=function()return #ids end,GetTrackNumSends=zero,CountTrackEnvelopes=zero,
 CountTrackMediaItems=zero,GetParentTrack=noop,TrackFX_GetNumParams=zero,
 TrackFX_GetCount=function(t)return #fx[t] end,
 TrackFX_GetFXGUID=function(t,i)return fx[t][i+1].id end,
 TrackFX_GetEnabled=yes,TrackFX_GetOffline=function()return false end,
 TrackFX_AddByName=function(t,name)
  if mode=="partial" and t=="b" and name:find("Cut") then return -1 end
  rev=rev+1;table.insert(fx[t],{id="new"..rev,name=name});return #fx[t]-1
 end,
 TrackFX_SetParam=function(t,i,k,v)fx[t][i+1][k]=v;return true end,
 TrackFX_GetParam=function(t,i,k)return fx[t][i+1][k] end,
 TrackFX_Delete=function(t,i)
  if mode=="cleanup" and t=="a" and fx[t][i+1].name:find("Cut") then return false end
  rev=rev+1;table.remove(fx[t],i+1);return true
 end,TrackFX_Show=noop,UpdateArrange=noop,gmem_attach=noop,gmem_write=noop,
 Undo_BeginBlock2=function()undo=undo+1 end,Undo_EndBlock2=noop,file_exists=function()return false end,
 ImGui_TextWrapped=noop,ImGui_BeginChild=yes,ImGui_EndChild=noop,
 ImGui_Button=function(_,title)return click and title:find(click,1,true) end}
 local receiver={address=zero}
 function receiver.new()
  run=run+1
  if adaptive and run>1 then
   for _,id in ipairs(ids) do
    assert(#fx[id]==4 and fx[id][2].id=="original-"..id and fx[id][3].name:find("Cut") and fx[id][4].name:find("Meter"))
   end
  end
  local frames={}
  for n=1,40 do
   local f={window=n,weighted=.15,power={["@master"]=.15},peaks={["@master"]=.8},["@master"]={}}
   for i,id in ipairs(ids) do
    local x=.1
    if selective and run>1 then
     if #fx[id]==4 and id~="c" and mode~="selNone" and (mode~="selSingle" or id=="b") then
      x=.09
      if mode=="selFail" and report.confirmingIndex then x=.1 end
      if mode=="selFine" and report.stage=="refined" then x=.081 end
     end
     if mode=="selDrift" and id=="b" and run==2 then x=.14 end
     if mode=="selMaster" and run==8 then f.peaks["@master"]=1.2 end
    elseif adaptive and run>1 then
     local best=winner or 2
     x=run==best+1 and .081 or .09
     if run==5 then x=mode=="searchFailConfirm" and .1 or .081 end
     if mode=="searchNoGain" then x=.1 end
     if mode=="searchSafety" and run==4 then f.peaks["@master"]=1.2 end
    elseif mode=="none" then x=.04
    elseif run==2 and not targets[i].protected and not (mode=="onebad" and i==3) then x=.075 end
    f[id]={.041,.041,.041,0,0,0,0,0};f[id][i]=x
    f.power[id]=x+.08;f.peaks[id]=.6
   end
   frames[n]=f
  end
  return {frames=frames,poll=noop,complete=function()return mode~="missing" or run==1 end}
 end
 local engine={controller=controller,core=core,receiver=receiver,verify=verify,ensure=noop}
 local mix=dofile("Codex Mix.lua")(R,engine,{snapshot=function()return {},refs end},nil,"/","/",
   function(path,obj)assert(path:match("^results/"));report=obj end)
 mix.start({command=selective and "optimize_eq_selective" or adaptive and "optimize_eq" or "propose_eq",mode="proposal",requestId=string.rep("a",32),startQN=0,endQN=4,targets=targets},"p")
 mix.poll()
 if mode=="none" then assert(report.status=="unchanged" and lock=="");return end
 assert(report.status=="ready",report.reason)
 assert(#report.plan==(mode=="protect" and 2 or 3))
 for _,v in ipairs(report.plan) do assert(v.trim_db==0 and v.gain_db<0 and v.q==1) end
 mix.draw({});mix.poll()
 assert(not playing and run==1 and #fx.master==0 and cursor==9)
 for _,id in ipairs(ids) do assert(#fx[id]==2) end
 if mode=="expire" then clock=650 end
 if mode=="stale" then rev=rev+1 end
 click=mode=="reject" and "abbrechen" or "Testen"
 mix.draw({});mix.poll()
 if mode=="edit" then fx.a[3][1]=-2.99 end
 if mode=="close" then mix.close() else mix.poll() end
 if adaptive then
  assert(run==3 and #report.variants==1 and report.status=="verifying")
  if mode=="searchCancel" then click="abbrechen";mix.draw({}) end
  if mode=="searchEdit" then fx.b[3][1]=-2.99 end
  for i=1,3 do if mix.status() then mix.poll() end end
  if mode=="searchCancel" or mode=="searchEdit" then assert(run==3)
  elseif mode=="searchNoGain" or mode=="searchSafety" then
   assert(run==4 and not report.confirmation)
   if mode=="searchSafety" then assert(report.bestIndex==2) end
  else
   assert(run==5 and report.bestIndex==(winner or 2),mode.." "..tostring(report.bestIndex))
   assert(report.confirmation.eligible==(winner~=nil))
   assert(report.confirmation.plan==report.variants[report.bestIndex].plan)
   if winner then
    for i,cut in ipairs(report.plan) do
     assert(fx[cut.id][3][1]==cut.gain_db and fx[cut.id][3][2]==cut.q)
     assert(cut.gain_db>=report.limitPlan[i].gain_db)
    end
   end
  end
 end
 if selective then
  assert(report.limitPlan[1].existingGainDb==-2.52 and report.limitPlan[1].gain_db>report.limitPlan[2].gain_db)
  for n=1,10 do
   if not mix.status() then break end
   assert(report.status=="verifying")
   if report.stage=="single" then assert(#report.plan==1)
   else for _,cut in ipairs(report.plan) do assert(cut.id~="c") end end
   if mode=="selCancel" and report.stage=="combined" then click="abbrechen";mix.draw({}) else mix.poll() end
  end
  local pass=mode=="selSingle" or mode=="selGroup" or mode=="selFine"
  assert(report.status==(pass and "applied" or "restored"),mode.." "..tostring(report.reason))
  assert(lock=="" and not playing and cursor==9 and #fx.master==0 and undo==(pass and 1 or 0))
  if mode=="selSingle" then assert(run==8 and #report.plan==1 and report.plan[1].id=="b")
  elseif mode=="selNone" then assert(run==7 and not report.bestIndex and #report.variants[1].check.reasons>=2)
  elseif mode=="selDrift" then assert(run==2 and report.reason:find("Geschützte"))
  elseif mode=="selMaster" or mode=="selCancel" then assert(run==8 and not report.confirmation)
  else
   assert(run==10 and report.bestIndex==(mode=="selFine" and 8 or 7))
   assert(report.confirmation.eligible==pass and #report.plan==2)
  end
  for _,id in ipairs(ids) do
   local keep=pass and id~="c" and (mode~="selSingle" or id=="b")
   assert(#fx[id]==(keep and 3 or 2) and fx[id][2].id=="original-"..id)
  end
  return
 end
 local applied=winner~=nil or mode=="better" or mode=="protect"
 local expected=applied and "applied" or (mode=="reject" or mode=="stale" or mode=="expire") and "discarded"
  or mode=="cleanup" and "restore_failed" or "restored"
 assert(report.status==expected,mode.." "..report.status.." "..tostring(report.reason))
 if applied or mode=="onebad" then
  assert(report.eqCheck.pairedWindows==40 and #report.eqCheck.bands==#report.plan)
 end
 if mode=="cleanup" then assert(#report.remainingFX==1 and report.remainingFX[1].id=="a") end
 assert(lock=="" and cursor==9 and not playing and #fx.master==0 and undo==(applied and 1 or 0))
 for i,id in ipairs(ids) do
  assert(fx[id][2].id=="original-"..id)
  local keep=applied and not targets[i].protected or mode=="cleanup" and id=="a"
  assert(#fx[id]==(keep and 3 or 2))
  if keep then assert(fx[id][3][0]==core.centers[i] and fx[id][3][3]==0) end
 end
end
for _,mode in ipairs({"better","protect","onebad","reject","expire","stale","partial","master","close","missing","edit","none","cleanup"}) do test(mode) end
for _,mode in ipairs({"search1","search2","search3","searchNoGain","searchFailConfirm","searchSafety","searchCancel","searchEdit"}) do test(mode) end
print("PASS: adaptive EQ winner 1/2/3, confirmation, no gain, master peak, cancellation, tampering")
print("PASS: joint EQ approval, A/B, protected tracks, cancellation, rollback, safety and Undo")

-- Different filter strengths and bandwidths within the third group.
local policy=dofile("Codex Adaptive EQ.lua")
local r={plan={{id="a",gain_db=-1,q=1},{id="b",gain_db=-2,q=1}}}
policy.init(r)
for i=1,2 do
 policy.nextPlan(r)
 r.eqCheck={score=.03,bands={
  {windows=100,reductionDb=.8,trackLossDb=.7,conflictGain=-i},
  {windows=100,reductionDb=1,trackLossDb=.1,conflictGain=i}}}
 assert(policy.record(r,{score=.03})=="next")
end
policy.nextPlan(r)
assert(r.plan[1].gain_db==-.25 and r.plan[1].q==1.5)
assert(r.plan[2].gain_db==-1.5 and r.plan[2].q==1)
assert(policy.record(r,{score=.03})=="restore" and not r.bestIndex)
print("PASS: per-band adaptation and minimum score")

for _,mode in ipairs({"selSingle","selGroup","selFine","selNone","selFail","selDrift","selMaster","selCancel"}) do test(mode) end
print("PASS: selective singles, elimination, combination, refinement, safety and confirmation")
