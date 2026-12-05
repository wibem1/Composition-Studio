local dir="experiments/mix-intelligence/"
local test=dofile(dir.."controller.lua")
local core=dofile(dir.."core.lua")
local receiver=dofile(dir.."receiver.lua")
local verify=dofile(dir.."verify.lua")

local function fixture()
  local function tr(id)
    return {id=id,fx={{guid="foreign-"..id,enabled=true}}}
  end
  local lead,pad,keys,master=tr("lead"),tr("pad"),tr("keys"),tr("master")
  local tracks={lead,pad,keys}
  local project={}
  local R={current=project,rev=0,mem={},serial=0,undo=0}
  local function bump() R.rev=R.rev+1 end
  function R.GetMasterTrack() return master end
  function R.CountTracks() return #tracks end
  function R.GetTrack(_,i) return tracks[i+1] end
  function R.GetTrackGUID(t) return t.id end
  function R.ValidatePtr() return true end
  function R.ValidatePtr2(_,t) return not t.deleted end
  function R.EnumProjects() return R.current end
  function R.GetProjectStateChangeCount() return R.rev end
  function R.GetTrackNumSends() return 0 end
  function R.CountTrackMediaItems() return 0 end
  function R.TrackFX_GetNumParams() return 0 end
  function R.CountTrackEnvelopes() return 0 end
  function R.GetParentTrack() end
  function R.GetSetRepeat() return 0 end
  function R.Master_GetPlayRate() return 1 end
  function R.GetGlobalAutomationOverride() return -1 end
  function R.GetPlayState() return R.playing or 0 end
  function R.GetMediaTrackInfo_Value(_,name)
    return ({I_NCHAN=2,B_MAINSEND=1,D_WIDTH=1,I_FXEN=1,D_VOL=1})[name] or 0
  end
  function R.TrackFX_GetCount(t) return #t.fx end
  function R.TrackFX_AddByName(t,name)
    R.serial=R.serial+1
    t.fx[#t.fx+1]={guid=tostring(R.serial),name=name,enabled=true,params={}}
    bump()
    return R.bad_add and -1 or #t.fx-1
  end
  function R.TrackFX_GetFXGUID(t,i) return t.fx[i+1].guid end
  function R.TrackFX_SetParam(t,i,k,v)
    if R.bad_param then return false end
    t.fx[i+1].params[k]=v; bump(); return true
  end
  function R.TrackFX_GetParam(t,i,k) return t.fx[i+1].params[k] end
  function R.TrackFX_Show() end
  function R.TrackFX_Delete(t,i)
    if R.fail_delete then return false end
    table.remove(t.fx,i+1); bump(); return true
  end
  function R.TrackFX_GetEnabled(t,i) return t.fx[i+1].enabled end
  function R.TrackFX_SetEnabled(t,i,value) t.fx[i+1].enabled=value; bump() end
  function R.TrackFX_GetOffline() return false end
  function R.UpdateArrange() end
  function R.Undo_BeginBlock2() R.undo=R.undo+1 end
  function R.Undo_EndBlock2() R.undo=R.undo-1 end
  function R.gmem_attach() end
  function R.gmem_write(i,v) R.mem[i]=v end
  function R.gmem_read(i) return R.mem[i] or 0 end
  local selected={}
  for _,t in ipairs(tracks) do selected[#selected+1]={ptr=t,id=t.id} end
  local c=test.new(R,core,receiver,project,selected,{lead=true,keys=true},17,0,3)
  local function clean()
    for _,t in ipairs({lead,pad,keys,master}) do
      assert(#t.fx==1 and t.fx[1].guid=="foreign-"..t.id,t.id)
    end
  end
  return c,R,clean,lead,pad,keys,master
end

local function feed(c,R,scale)
  for window=0,29 do
    for _,slot in ipairs({0,1,2,32}) do
      local base=receiver.address(slot,window)
      local power=(slot==1 and .25*scale or .04)
      for k,v in ipairs({17,17,window,power,.4,scale*.1}) do R.mem[base+k-1]=v end
      for k=1,8 do R.mem[base+5+k]=k==3 and power or 0 end
    end
  end
  assert(c:poll(3.2))
end

local function preview_fixture()
  local c,R,clean,lead,pad,keys,master=fixture()
  assert(c:prepare())
  feed(c,R,1); assert(select(2,c:finish(verify.compare))=="measure")
  feed(c,R,.88); assert(select(2,c:finish(verify.compare))=="measure")
  feed(c,R,.75); assert(select(2,c:finish(verify.compare))=="measure")
  feed(c,R,.77); assert(select(2,c:finish(verify.compare))=="preview")
  assert(c.best.plan[1].gain_db< c.initial[1].gain_db)
  assert(#lead.fx==1 and #keys.fx==1 and #pad.fx==2 and #master.fx==2)
  assert(c:ab(false)); assert(not pad.fx[2].enabled and master.fx[2].params[3]<0)
  assert(c:ab(true)); assert(pad.fx[2].enabled and master.fx[2].params[3]==0)
  return c,R,clean,lead,pad,keys,master
end

local c,R,clean=fixture()
R.bad_param=true; assert(not c:prepare()); clean()
c,R,clean=fixture()
R.bad_add=true; assert(not c:prepare()); clean()
c,R,clean=fixture()
local lead
c,R,clean,lead=fixture()
assert(c:prepare()); R.rev=R.rev+1; assert(c:poll(1))
lead.fx[1].enabled=false; R.rev=R.rev+1; assert(not c:poll(1)); clean()
c,R,clean=fixture()
assert(c:prepare()); R.current={}; assert(not c:poll(1)); clean()
c,R,clean=fixture()
assert(c:prepare()); R.fail_delete=true; assert(not c:rollback()); R.fail_delete=false; assert(c:rollback()); clean()
c,R,clean=preview_fixture()
assert(c:rollback()); clean()
local pad,master
c,R,clean,_,pad,_,master=preview_fixture()
assert(c:ab(false)); assert(c:commit()); assert(c.phase=="committed")
assert(#pad.fx==2 and pad.fx[2].enabled and #master.fx==1 and R.undo==0)
assert(c:rollback() and #pad.fx==2)
c,R,clean=preview_fixture()
R.bad_param=true; assert(not c:commit()); assert(R.undo==0); clean()
print("controller: failed FX creation, guard, rollback, protection, passes, A/B and commit passed")
