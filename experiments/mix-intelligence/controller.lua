-- Experimental controller. Start with transport stopped and a project copy.
local M={version="0.1.4-dev"}
function M.new(R,core,receiver,project,tracks,reference,token)
  local self={owned={},tracks=tracks,phase="new",project=project}
  local function check(ok,msg) if not ok then error(msg,2) end end
  local function get(t,k) return R.GetMediaTrackInfo_Value(t.ptr,k) end
  local function locate(t,g)
    if not R.ValidatePtr2(project,t.ptr,"MediaTrack*") then return nil end
    for i=0,R.TrackFX_GetCount(t.ptr)-1 do
      if R.TrackFX_GetFXGUID(t.ptr,i)==g then return i end
    end
  end
  local function remove(kind)
    local failed=false
    for i=#self.owned,1,-1 do
      local x=self.owned[i]
      if not kind or x.kind==kind then
        local idx=locate(x.track,x.guid)
        if idx==nil or R.TrackFX_Delete(x.track.ptr,idx) then table.remove(self.owned,i)
        else failed=true end
      end
    end
    return not failed
  end
  function self:rollback()
    local ok=remove()
    self.phase=ok and "cancelled" or "rollback_failed"
    R.UpdateArrange()
    return ok
  end
  local function guard()
    check(R.EnumProjects(-1,"")==project,"project changed")
    check(R.GetGlobalAutomationOverride()==-1,"global automation override")
    for i=0,R.CountTracks(project)-1 do
      local t=R.GetTrack(project,i)
      check(R.GetMediaTrackInfo_Value(t,"I_SOLO")==0,"solo unsupported")
    end
    for _,t in ipairs(tracks) do
      check(R.ValidatePtr2(project,t.ptr,"MediaTrack*") and R.GetTrackGUID(t.ptr)==t.id,"track changed")
      check(get(t,"I_NCHAN")==2 and get(t,"B_MUTE")==0 and get(t,"B_MAINSEND")==1,"unsupported channel/mute/routing")
      check(get(t,"I_FOLDERDEPTH")==0 and not R.GetParentTrack(t.ptr),"folder unsupported")
      check(R.GetTrackNumSends(t.ptr,0)==0 and R.GetTrackNumSends(t.ptr,-1)==0 and R.GetTrackNumSends(t.ptr,1)==0,"send/receive unsupported")
      check(R.CountTrackEnvelopes(t.ptr)==0 and get(t,"I_AUTOMODE")==0,"automation unsupported")
      check(get(t,"B_PHASE")==0 and get(t,"D_PAN")==0 and get(t,"D_WIDTH")==1,"pan/phase/width unsupported")
      check(get(t,"I_RECARM")==0,"armed track unsupported")
      check(get(t,"B_FXEN")==1 and get(t,"D_VOL")==t.gain,"FX or fader changed")
    end
  end
  local function add(t,name,kind,params)
    local n=R.TrackFX_GetCount(t.ptr)
    local i=R.TrackFX_AddByName(t.ptr,name,false,-1)
    check(i==n and R.TrackFX_GetCount(t.ptr)==n+1,"cannot append "..name)
    local g=R.TrackFX_GetFXGUID(t.ptr,i)
    check(type(g)=="string" and #g>0,"FX identity missing")
    self.owned[#self.owned+1]={track=t,guid=g,kind=kind}
    for k,v in ipairs(params) do
      check(R.TrackFX_SetParam(t.ptr,i,k-1,v),"parameter write failed")
      local actual=R.TrackFX_GetParam(t.ptr,i,k-1)
      check(math.abs(actual-v)<0.02,"parameter readback failed")
    end
    R.TrackFX_Show(t.ptr,i,2)
  end
  local function safe(fn)
    local ok,result=xpcall(fn,debug.traceback)
    if not ok then
      local clean=self:rollback()
      return nil,result..(clean and "" or "\nRollback incomplete; inspect own FX.")
    end
    return true,result
  end
  function self:prepare()
    return safe(function()
      check(self.phase=="new" and R.GetPlayState()==0,"stop transport first")
      check(#tracks>=2 and #tracks<=32 and token>0 and token<=1048575 and token%1==0,"invalid session")
      local seen,found={},false
      for i,t in ipairs(tracks) do
        check(not seen[t.id],"duplicate track")
        seen[t.id]=true; found=found or t.id==reference
        t.slot=i-1; t.gain=get(t,"D_VOL")
      end
      check(found,"protected reference missing")
      guard()
      R.gmem_attach("MIPrototype")
      for _,t in ipairs(tracks) do R.gmem_write(t.slot*32,0); add(t,"JS: Mix Intelligence/MI Meter.jsfx","meter",{token,t.slot}) end
      self.collector=receiver.new(R.gmem_read,token,tracks)
      self.phase="prepared"
    end)
  end
  function self:poll()
    return safe(function()
      check(self.phase=="prepared" or self.phase=="verifying","not measuring")
      guard()
      for _,x in ipairs(self.owned) do
        local idx=locate(x.track,x.guid)
        check(idx~=nil and R.TrackFX_GetEnabled(x.track.ptr,idx) and not R.TrackFX_GetOffline(x.track.ptr,idx),"own FX missing or disabled")
        if x.kind=="meter" then check(idx==R.TrackFX_GetCount(x.track.ptr)-1,"meter moved") end
      end
      if R.GetPlayState()==1 then return self.collector:poll() end
      return false
    end)
  end
  function self:apply()
    return safe(function()
      check(self.phase=="prepared" and R.GetPlayState()==0,"stop before applying")
      guard()
      local ids={}; for _,t in ipairs(tracks) do ids[#ids+1]=t.id end
      local plan,err=core.plan(self.collector.frames,reference,ids)
      check(plan~=nil,err or "invalid plan")
      check(remove("meter"),"meter cleanup failed")
      for _,p in ipairs(plan) do
        check(p.id~=reference and p.gain_db>=-3 and p.gain_db<=0,"unsafe correction")
        for _,t in ipairs(tracks) do
          if t.id==p.id then add(t,"JS: Mix Intelligence/MI Cut.jsfx","cut",{p.hz,p.gain_db,p.q}) end
        end
      end
      self.baseline=self.collector.frames; self.plan=plan
      self.phase="candidate"; R.UpdateArrange()
      return plan
    end)
  end
  function self:verify_start()
    return safe(function()
      check(self.phase=="candidate" and R.GetPlayState()==0,"stop before verification")
      guard()
      for _,t in ipairs(tracks) do
        R.gmem_write(t.slot*32,0)
        add(t,"JS: Mix Intelligence/MI Meter.jsfx","meter",{token,t.slot})
      end
      self.collector=receiver.new(R.gmem_read,token,tracks)
      self.phase="verifying"
    end)
  end
  function self:verify_finish(compare)
    return safe(function()
      check(self.phase=="verifying" and R.GetPlayState()==0,"stop before comparison")
      guard()
      local accepted,report=compare(self.baseline,self.collector.frames,reference,self.plan)
      check(remove("meter"),"meter cleanup failed")
      if not accepted then
        check(remove("cut"),"correction cleanup failed")
        self.phase="rejected"
      else self.phase="preview" end
      return {accepted=accepted,report=report}
    end)
  end
  function self:ab(enabled)
    return safe(function()
      check(self.phase=="preview","no verified candidate")
      guard()
      for _,x in ipairs(self.owned) do
        local idx=locate(x.track,x.guid); check(idx~=nil,"candidate missing")
        R.TrackFX_SetEnabled(x.track.ptr,idx,enabled)
        check(R.TrackFX_GetEnabled(x.track.ptr,idx)==enabled,"bypass failed")
      end
    end)
  end
  function self:commit()
    return safe(function()
      check(self.phase=="preview" and R.GetPlayState()==0,"stop before accepting")
      guard()
      for _,x in ipairs(self.owned) do
        local idx=locate(x.track,x.guid); check(idx~=nil,"candidate missing")
        R.TrackFX_SetEnabled(x.track.ptr,idx,true)
        check(R.TrackFX_GetEnabled(x.track.ptr,idx),"enable failed")
      end
      self.phase="committed"
    end)
  end
  return self
end
return M
