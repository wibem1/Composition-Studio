local M={version="0.2.0-test5", master_id="@master"}
local JS="JS: Mix Intelligence/0.2.0-test5/"
local GMEM="CompositionStudio_MixIntelligence_020"

function M.new(R,core,receiver,project,tracks,protected,token,first,last)
  local self={owned={},phase="new"}
  local measured,by_id={},{}
  local master={ptr=R.GetMasterTrack(project),id=M.master_id,slot=32}
  local function check(ok,msg) if not ok then error(msg,2) end end
  local function get(t,k) return R.GetMediaTrackInfo_Value(t.ptr,k) end
  local function valid(t)
    return R.ValidatePtr2(project,t.ptr,"MediaTrack*") and (t==master or R.GetTrackGUID(t.ptr)==t.id)
  end
  local function find(ptr,guid)
    for i=0,R.TrackFX_GetCount(ptr)-1 do
      if R.TrackFX_GetFXGUID(ptr,i)==guid then return i end
    end
  end
  local function locate(x)
    if not valid(x.track) then return nil end
    return find(x.track.ptr,x.guid)
  end
  local function find_owned(x)
    local idx=locate(x)
    if idx then return x.track.ptr,idx end
    if not R.ValidatePtr(project,"ReaProject*") then return nil end
    for i=-1,R.CountTracks(project)-1 do
      local ptr=i==-1 and master.ptr or R.GetTrack(project,i)
      local found=find(ptr,x.guid)
      if found then return ptr,found end
    end
  end
  local function remember()
    self.revision=R.GetProjectStateChangeCount(project)
  end
  local function remove(kind)
    local failed=false
    for i=#self.owned,1,-1 do
      local x=self.owned[i]
      if not kind or x.kind==kind then
        local ptr,idx=find_owned(x)
        if not ptr or R.TrackFX_Delete(ptr,idx) then table.remove(self.owned,i)
        else failed=true end
      end
    end
    return not failed
  end
  function self:rollback()
    if self.phase=="committed" then return true end
    local ok=remove()
    self.phase=ok and "cancelled" or "rollback_failed"
    R.UpdateArrange()
    return ok
  end
  local function mix_state()
    local state,own={},{}
    local function append(...)
      for i=1,select("#",...) do state[#state+1]=tostring(select(i,...)) end
    end
    for _,x in ipairs(self.owned) do own[x.guid]=true end
    append(R.Master_GetPlayRate(project),R.CountTracks(project))
    for i=-1,R.CountTracks(project)-1 do
      local ptr=i==-1 and master.ptr or R.GetTrack(project,i)
      append(R.GetTrackGUID(ptr))
      for _,key in ipairs({"I_NCHAN","I_FOLDERDEPTH","I_SOLO","I_FXEN","I_AUTOMODE",
        "B_MUTE","B_PHASE","B_MAINSEND","D_VOL","D_PAN","D_WIDTH","D_DUALPANL","D_DUALPANR","I_PANMODE"}) do
        append(R.GetMediaTrackInfo_Value(ptr,key))
      end
      for _,category in ipairs({0,1}) do
        local count=R.GetTrackNumSends(ptr,category)
        append(count)
        for send=0,count-1 do
          for _,key in ipairs({"P_DESTTRACK","B_MUTE","B_PHASE","D_VOL","D_PAN","I_SENDMODE",
            "I_SRCCHAN","I_DSTCHAN","I_MIDIFLAGS"}) do
            append(R.GetTrackSendInfo_Value(ptr,category,send,key))
          end
        end
      end
      for index=0,R.TrackFX_GetCount(ptr)-1 do
        local guid=R.TrackFX_GetFXGUID(ptr,index)
        if not own[guid] then
          append(guid,R.TrackFX_GetEnabled(ptr,index),R.TrackFX_GetOffline(ptr,index))
          for param=0,R.TrackFX_GetNumParams(ptr,index)-1 do append((R.TrackFX_GetParam(ptr,index,param))) end
        end
      end
      for index=0,R.CountTrackEnvelopes(ptr)-1 do
        local env=R.GetTrackEnvelope(ptr,index)
        local ok,chunk=R.GetEnvelopeStateChunk(env,"",false)
        check(ok,"Automationszustand konnte nicht gelesen werden.")
        append((chunk:gsub("[\r\n]VIS [^\r\n]+",""):gsub("[\r\n]LANEHEIGHT [^\r\n]+","")))
      end
      if i>=0 then
        for index=0,R.CountTrackMediaItems(ptr)-1 do
          local item=R.GetTrackMediaItem(ptr,index)
          local pos=R.GetMediaItemInfo_Value(item,"D_POSITION")
          if pos<last+0.3 and pos+R.GetMediaItemInfo_Value(item,"D_LENGTH")>first-0.4 then
            local ok,chunk=R.GetItemStateChunk(item,"",false)
            check(ok,"Item-Zustand konnte nicht gelesen werden.")
            append((chunk:gsub("[\r\n]SEL [^\r\n]+","")))
          end
        end
      end
    end
    return table.concat(state,"\0")
  end
  local function check_automation(t)
    local mode=get(t,"I_AUTOMODE")
    check(mode==0 or mode==1,"Schreibenden Automationsmodus ausschalten: "..t.id)
    for i=0,R.CountTrackEnvelopes(t.ptr)-1 do
      local env=R.GetTrackEnvelope(t.ptr,i)
      local ok,chunk=R.GetEnvelopeStateChunk(env,"",false)
      local header=ok and chunk:match("^<([^%s]+)")
      local inactive=ok and chunk:match("[\r\n]ACT%s+0[%s\r\n]")
      check(header and (inactive or (t==master and header=="TEMPOENVEX")),
        "Aktive Automation wird nicht unterstützt: "..t.id.." ("..tostring(header)..").")
    end
  end
  local function guard()
    check(R.EnumProjects(-1,"")==project,"Das REAPER-Projekt wurde gewechselt.")
    if self.revision and R.GetProjectStateChangeCount(project)~=self.revision then
      check(mix_state()==self.original,"Der Mix oder das Audiomaterial wurde während der Sitzung geändert.")
      remember()
    end
    check(R.GetGlobalAutomationOverride()==-1,"Globalen Automationsmodus deaktivieren.")
    check(R.GetSetRepeat(-1)==0 and R.Master_GetPlayRate(project)==1,"Wiederholung ausschalten und Abspielrate auf 1 setzen.")
    for i=0,R.CountTracks(project)-1 do
      local ptr=R.GetTrack(project,i)
      check(R.GetMediaTrackInfo_Value(ptr,"I_SOLO")==0,"Solo aufheben.")
      check(R.GetTrackNumSends(ptr,1)==0,"Direkte Hardware-Ausgänge auf Spuren werden nicht unterstützt.")
    end
    for _,t in ipairs(measured) do
      check(valid(t),"Eine Messspur wurde verändert.")
      check(get(t,"I_NCHAN")==2 and get(t,"B_MUTE")==0,"Messspuren und Master müssen aktiv und stereo sein.")
      check_automation(t)
      check(get(t,"B_PHASE")==0 and get(t,"D_PAN")==0 and get(t,"D_WIDTH")==1,"Panorama, Phase und Stereobreite müssen neutral sein.")
      check(get(t,"I_FXEN")~=0 and get(t,"D_VOL")==t.gain,"FX-Kette umgangen oder Spurpegel geändert: "..t.id)
      if t~=master then
        check(get(t,"B_MAINSEND")==1 and get(t,"I_FOLDERDEPTH")==0 and not R.GetParentTrack(t.ptr),"Messspuren müssen direkt zum Master führen.")
        check(R.GetTrackNumSends(t.ptr,0)==0 and R.GetTrackNumSends(t.ptr,-1)==0,"Sends und Returns an Messspuren werden nicht unterstützt.")
        check(get(t,"I_RECARM")==0,"Aufnahmebereitschaft an den Messspuren deaktivieren.")
      end
    end
    for _,x in ipairs(self.owned) do
      local idx=locate(x)
      check(idx==x.index and R.TrackFX_GetEnabled(x.track.ptr,idx)==x.enabled
        and not R.TrackFX_GetOffline(x.track.ptr,idx),"Ein Mix-Intelligence-Effekt wurde verändert.")
      if x.kind=="meter" then
        check(idx==R.TrackFX_GetCount(x.track.ptr)-1,"Der Mess-Effekt muss am Ende der FX-Kette stehen.")
      end
    end
  end
  local function param(x,k,v)
    local idx=locate(x)
    check(idx~=nil and R.TrackFX_SetParam(x.track.ptr,idx,k-1,v),"Effektparameter konnte nicht gesetzt werden.")
    local actual=R.TrackFX_GetParam(x.track.ptr,idx,k-1)
    check(type(actual)=="number" and math.abs(actual-v)<0.02,"Effektparameter konnte nicht bestätigt werden.")
  end
  local function add(t,file,kind,params)
    local n=R.TrackFX_GetCount(t.ptr)
    local idx=R.TrackFX_AddByName(t.ptr,JS..file,false,-1)
    local count=R.TrackFX_GetCount(t.ptr)
    if count==n+1 then
      local appended=idx==n and idx or n
      local guid=R.TrackFX_GetFXGUID(t.ptr,appended)
      if type(guid)~="string" or guid=="" then
        check(R.TrackFX_Delete(t.ptr,appended),"Neuer Effekt ohne GUID konnte nicht entfernt werden.")
        error("Der neue Effekt hat keine GUID.")
      end
      self.owned[#self.owned+1]={track=t,guid=guid,index=appended,kind=kind,enabled=true}
    end
    check(idx==n and count==n+1,"Effekt konnte nicht geladen werden: "..file)
    local x=self.owned[#self.owned]
    for k,v in ipairs(params) do param(x,k,v) end
    R.TrackFX_Show(t.ptr,idx,2)
    return x
  end
  local function safe(fn)
    local ok,result=xpcall(fn,debug.traceback)
    if not ok then
      local clean=self:rollback()
      return nil,result..(clean and "" or "\nRücknahme unvollständig. Mix-Intelligence-Effekte im Projekt prüfen.")
    end
    return true,result
  end
  local function stopped()
    check(R.GetPlayState()==0,"Wiedergabe stoppen.")
  end
  local function meters()
    for _,t in ipairs(measured) do
      for window=0,31 do R.gmem_write(receiver.address(t.slot,window),0) end
      add(t,"MI Meter.jsfx","meter",{token,t.slot})
    end
    self.collector=receiver.new(R.gmem_read,token,measured,first,last)
    self.phase="measuring"
    remember()
  end
  function self:prepare()
    return safe(function()
      stopped()
      check(self.phase=="new" and #tracks>=2 and #tracks<=32 and token>0 and token<=1048575 and token%1==0,"Ungültige Sitzung.")
      check(first>=0 and last-first>=3 and last-first<=60,"Einen Zeitbereich von 3 bis 60 Sekunden wählen.")
      check(next(protected)~=nil,"Mindestens eine Spur schützen.")
      local target=false
      for i,t in ipairs(tracks) do
        check(t.id~=master.id and not by_id[t.id] and valid(t),"Ungültige oder doppelte Spurauswahl.")
        by_id[t.id]=t; t.slot=i-1; t.gain=get(t,"D_VOL")
        target=target or not protected[t.id]
        measured[#measured+1]=t
      end
      for id in pairs(protected) do check(by_id[id],"Geschützte Spur fehlt.") end
      check(target,"Mindestens eine Spur zum Korrigieren freigeben.")
      master.gain=get(master,"D_VOL")
      measured[#measured+1]=master
      guard()
      self.original=mix_state()
      R.gmem_attach(GMEM)
      meters()
    end)
  end
  function self:poll(playhead)
    return safe(function()
      check(self.phase=="measuring","Keine Messung aktiv.")
      guard()
      self.collector:poll(playhead)
    end)
  end
  local function install_plan(plan)
    for _,p in ipairs(plan) do
      check(by_id[p.id] and not protected[p.id] and p.gain_db>=-3 and p.gain_db<=0
        and p.trim_db>=-1.5 and p.trim_db<=0,"Unsichere Korrektur.")
      add(by_id[p.id],"MI Cut.jsfx","cut",{p.hz,p.gain_db,p.q,p.trim_db})
    end
  end
  local function revise(plan,attempt)
    local result={}
    for i,p in ipairs(plan) do
      result[i]={id=p.id,hz=p.hz,q=p.q,
        gain_db=math.max(-3,p.gain_db-(attempt-1)*0.45),
        trim_db=math.max(-1.5,p.trim_db-(attempt-1)*0.18)}
    end
    return result
  end
  local function preview()
    if not self.best then self.phase="rejected"; return "rejected" end
    install_plan(self.best.plan)
    self.ab_trim=add(master,"MI Cut.jsfx","preview",{1000,0,1,math.min(0,self.best.match)})
    self.phase="preview"
    remember()
    return "preview"
  end
  function self:finish(compare)
    return safe(function()
      stopped()
      check(self.phase=="measuring","Keine Messung aktiv.")
      guard()
      check(remove("meter"),"Mess-Effekte konnten nicht entfernt werden.")
      local complete=self.collector:complete()
      if not self.baseline then
        check(complete,"Zu wenige synchrone Messfenster im Original.")
        self.baseline=self.collector.frames
        local ids={}; for _,t in ipairs(tracks) do ids[#ids+1]=t.id end
        local plan,reason=core.plan(self.baseline,protected,ids)
        check(plan,reason)
        if #plan==0 then self.phase="rejected"; return "rejected" end
        self.initial=plan
        self.attempt=1
      else
        local result,reason
        if complete then
          result,reason=compare(self.baseline,self.collector.frames,protected,self.plan,core.centers,master.id)
        else
          reason="Zu wenige synchrone Messfenster in der Kontrollmessung."
        end
        check(remove("cut"),"Korrektur-Effekte konnten nicht entfernt werden.")
        self.reason=reason
        local better=result and (not self.best or result.score>=self.best.score+0.05)
        if better then result.plan=self.plan; self.best=result end
        if self.attempt>=3 or not complete or (self.best and not better) then return preview() end
        self.attempt=self.attempt+1
      end
      self.plan=revise(self.initial,self.attempt)
      install_plan(self.plan)
      meters()
      return "measure"
    end)
  end
  function self:ab(corrected)
    return safe(function()
      check(self.phase=="preview","Keine geprüfte Korrektur vorhanden.")
      guard()
      for _,x in ipairs(self.owned) do
        if x.kind=="cut" then
          local idx=locate(x)
          R.TrackFX_SetEnabled(x.track.ptr,idx,corrected)
          check(R.TrackFX_GetEnabled(x.track.ptr,idx)==corrected,"A/B-Umschaltung fehlgeschlagen.")
          x.enabled=corrected
        end
      end
      local match=self.best.match
      param(self.ab_trim,4,corrected and math.min(0,match) or math.min(0,-match))
      remember()
    end)
  end
  function self:commit()
    return safe(function()
      stopped()
      check(self.phase=="preview","Keine geprüfte Korrektur vorhanden.")
      guard()
      check(remove(),"Vorschau konnte nicht entfernt werden.")
      R.Undo_BeginBlock2(project)
      local ok,err=xpcall(function() install_plan(self.best.plan) end,debug.traceback)
      if not ok then self:rollback() end
      R.Undo_EndBlock2(project,"Mix Intelligence – Korrektur übernehmen",2)
      check(ok,err)
      self.phase="committed"
      R.UpdateArrange()
    end)
  end
  function self:validate()
    return safe(guard)
  end
  return self
end
return M
