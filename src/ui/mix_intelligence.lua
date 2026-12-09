-- Embedded Mix Intelligence 0.3.0-test2. No independent gfx or defer loop.
local mix_intelligence_view=(function()
local R=reaper
local core=(function()
local M={centers={63,125,250,500,1000,2000,4000,8000}}
local floor=1e-8
local function finite(x) return type(x)=="number" and x==x and x>=0 and x<math.huge end

-- For each track and band, measure excess over another track whose signal
-- has substantial energy in that band. Each window contributes at most once.
function M.conflicts(frames,ids)
  if type(frames)~="table" or #frames<8 then return nil,"Zu wenige Messfenster." end
  local sums,counts,scores={},{},{}
  for _,id in ipairs(ids) do sums[id]={}; counts[id]={}; scores[id]={} end
  for _,frame in ipairs(frames) do
    local peaks={}
    for _,id in ipairs(ids) do
      if not frame[id] then return nil,"Messspur fehlt." end
      local peak=0
      for k=1,#M.centers do
        local x=frame[id][k]
        if not finite(x) then return nil,"Ungültige Audioenergie." end
        peak=math.max(peak,x)
      end
      peaks[id]=peak
    end
    for _,id in ipairs(ids) do
      for k=1,#M.centers do
        local x=frame[id][k]
        local excess=0
        if x>floor and x>=peaks[id]*0.12 then
          for _,other in ipairs(ids) do
            local y=frame[other][k]
            if other~=id and y>floor and y>=peaks[other]*0.40 and x>y*2 then
              excess=math.max(excess,math.min(12,10*math.log(x/y,10))-3)
            end
          end
        end
        if excess>0 then
          sums[id][k]=(sums[id][k] or 0)+excess
          counts[id][k]=(counts[id][k] or 0)+1
        end
      end
    end
  end
  for _,id in ipairs(ids) do
    for k=1,#M.centers do
      local recurrent=(counts[id][k] or 0)>=math.max(4,math.ceil(#frames*0.15))
      scores[id][k]=recurrent and sums[id][k]/#frames or 0
    end
  end
  return scores
end

function M.plan(frames,protected,ids)
  local scores,err=M.conflicts(frames,ids)
  if not scores then return nil,err end
  local result={}
  for _,id in ipairs(ids) do
    if not protected[id] then
      local best,best_score=nil,0
      for k,score in ipairs(scores[id]) do
        if score>best_score then best,best_score=k,score end
      end
      if best_score>=0.65 then
        local trim=-math.min(1,math.max(0,(best_score-2)*0.20))
        result[#result+1]={id=id,hz=M.centers[best],
          gain_db=-math.min(3,0.65+best_score*0.28),q=1,trim_db=trim}
      end
    end
  end
  return result
end
return M

end)()
local receiver=(function()
local M={}
function M.valid(v)
  return type(v)=="number" and v==v and v>=0 and v<math.huge
end
function M.address(slot,window)
  return (slot*32+window%32)*32
end
function M.read(read,slot,token,window)
  local base=M.address(slot,window)
  if read(base)~=token or read(base+1)~=token or read(base+2)~=window then return nil end
  local power,peak,weighted=read(base+3),read(base+4),read(base+5)
  if not (M.valid(power) and M.valid(peak) and M.valid(weighted)) then return nil end
  local bands={}
  for k=1,8 do
    local v=read(base+5+k)
    if not M.valid(v) then return nil end
    bands[k]=v
  end
  if read(base)~=token or read(base+2)~=window then return nil end
  return {power=power,peak=peak,weighted=weighted,bands=bands}
end
function M.new(read,token,tracks,start,finish)
  local first,last=math.ceil(start*10-1e-8),math.floor(finish*10+1e-8)-1
  local self={frames={},next=first,expected=last-first+1}
  function self:poll(playhead)
    local limit=math.min(last,math.floor(playhead*10+1e-8)-1)
    while self.next<=limit do
      local window=self.next
      local frame={window=window, power={}, peaks={}}
      local complete=true
      for _,t in ipairs(tracks) do
        local x=M.read(read,t.slot,token,window)
        if not x then complete=false; break end
        local gain=t.gain
        frame[t.id]=x.bands
        for k,v in ipairs(x.bands) do frame[t.id][k]=v*gain^2 end
        frame.power[t.id]=x.power*gain^2
        frame.peaks[t.id]=x.peak*gain
        if t.slot==32 then frame.weighted=x.weighted*gain^2 end
      end
      if complete then
        self.frames[#self.frames+1]=frame
      elseif limit-window<5 then
        break
      end
      self.next=window+1
    end
  end
  function self:complete()
    return #self.frames>=8 and #self.frames>=math.ceil(self.expected*0.85)
  end
  return self
end
return M

end)()
local controller=(function()
local M={version="0.3.0-test2", master_id="@master"}
local JS="JS: Mix Intelligence/0.3.0-test2/"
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
      local gain=math.max(-3,p.gain_db-(attempt-1)*0.45)
      local trim=math.max(-1.5,p.trim_db-(attempt-1)*0.18,-3.3-gain)
      result[i]={id=p.id,hz=p.hz,q=p.q,gain_db=gain,trim_db=trim}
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
        self.ids=ids
        local plan,reason=core.plan(self.baseline,protected,ids)
        check(plan,reason)
        if #plan==0 then self.phase="rejected"; return "rejected" end
        self.initial=plan
        self.attempt=1
      else
        local result,reason
        if complete then
          result,reason=compare(self.baseline,self.collector.frames,protected,self.plan,core,master.id,self.ids)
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

end)()
local verify=(function()
local M={}
local function db(a,b) return 10*math.log((a+1e-12)/(b+1e-12),10) end

-- Gated K-weighted program level, using the synchronized 100 ms windows.
-- This is an A/B estimate, not the standardized overlapping 400 ms LUFS-I meter.
local function loudness(values)
  local sum,n=0,0
  for _,v in ipairs(values) do if v>1.17e-7 then sum=sum+v; n=n+1 end end
  if n==0 then return nil end
  local gate=math.max(1.17e-7,sum/n*0.1)
  sum,n=0,0
  for _,v in ipairs(values) do if v>=gate then sum=sum+v; n=n+1 end end
  return sum/n
end

function M.compare(before,after,protected,plan,core,master,ids)
  local centers=core.centers
  local rows,paired={},{}
  for _,b in ipairs(after) do rows[b.window]=b end
  for _,a in ipairs(before) do
    if rows[a.window] then paired[#paired+1]={a,rows[a.window]} end
  end
  if #paired<8 or #paired<0.85*math.max(#before,#after) then
    return nil,"Zu wenige übereinstimmende Messfenster."
  end

  local original,modified={},{}
  local peak_before,peak_after=0,0
  for _,p in ipairs(paired) do
    local a,b=p[1],p[2]
    original[#original+1]=a.weighted
    modified[#modified+1]=b.weighted
    peak_before=math.max(peak_before,a.peaks[master])
    peak_after=math.max(peak_after,b.peaks[master])
  end
  local la,lb=loudness(original),loudness(modified)
  if not la or not lb then return nil,"Zu wenig Signal am Master." end
  local match=db(la,lb)
  if math.abs(match)>4 or peak_after>math.max(0.99,peak_before*1.005) then
    return nil,"Pegelabweichung oder Spitzenpegel am Master zu hoch."
  end
  for id in pairs(protected) do
    for band=0,#centers do
      local x,y=0,0
      for _,p in ipairs(paired) do
        x=x+(band==0 and p[1].power[id] or p[1][id][band])
        y=y+(band==0 and p[2].power[id] or p[2][id][band])
      end
      if math.max(x,y)>1e-7 and math.abs(db(y,x))>0.8 then
        return nil,"Geschützte Spur ist zwischen den Messungen zu stark abgewichen."
      end
    end
  end
  local originals,candidates={},{}
  for i,p in ipairs(paired) do originals[i],candidates[i]=p[1],p[2] end
  local a_conf=core.conflicts(originals,ids)
  local b_conf=core.conflicts(candidates,ids)
  if not a_conf or not b_conf then return nil,"Konfliktmessung unvollständig." end
  local score=0
  for _,id in ipairs(ids) do
    for k,a in ipairs(a_conf[id]) do
      local b=b_conf[id][k]
      if b-a>0.45 then return nil,"Neue spektrale Überdeckung im Mix." end
      score=score+(a-b)
    end
  end
  for _,cut in ipairs(plan) do
    local k; for i,hz in ipairs(centers) do if hz==cut.hz then k=i end end
    if not k or protected[cut.id] then return nil,"Ungültige Korrektur." end
    local a,b,pa,pb,n=0,0,0,0,0
    for _,p in ipairs(paired) do
      local x,y=p[1],p[2]
      if x[cut.id][k]>1e-8 then
        a=a+x[cut.id][k]; b=b+y[cut.id][k]
        pa=pa+x.power[cut.id]; pb=pb+y.power[cut.id]; n=n+1
      end
    end
    local reduction=-db(b,a)
    local loss=-db(pb,pa)
    if n<4 or reduction<0.2 or loss>3.5 or loss< -0.5 then
      return nil,("Band %d Hz: %.2f dB Absenkung, %.2f dB Spurverlust (%d Fenster)."):format(cut.hz,reduction,loss,n)
    end
    score=score-math.max(0,loss)*0.30
  end
  if #plan==0 or score<=0 then return nil,"Keine geeignete Korrektur." end
  return {score=score,match=match}
end
return M

end)()

local effects={
["MI Meter.jsfx"]=[====[desc:Mix Intelligence Meter (0.3.0-test2)
options:gmem=CompositionStudio_MixIntelligence_020
in_pin:left
in_pin:right
out_pin:left
out_pin:right
slider1:0<0,1048575,1>Session token
slider2:0<0,32,1>Track slot
@init
ext_noinit=1;
cent=0; coeff=16; lpL=32; lpR=48; acc=64;
cent[0]=63; cent[1]=125; cent[2]=250; cent[3]=500;
cent[4]=1000; cent[5]=2000; cent[6]=4000; cent[7]=8000;
lasttoken=-1; lastslot=-1; oldsr=0;
function reset_window() (
  memset(acc,0,8); n=0; total=0; peak=0; weighted=0;
);
function kfilter(x) instance(s1,s2,h1,h2) local(y) (
  y=sb0*x+s1; s1=sb1*x-sa1*y+s2; s2=sb2*x-sa2*y;
  x=y; y=x+h1; h1=-2*x-ha1*y+h2; h2=x-ha2*y;
  y;
);
function coefficients() local(k,vh,vb,d,q,i) (
  i=0;
  loop(8, coeff[i]=1-exp(-2*$pi*min(cent[i]*1.414,srate*0.45)/srate); i+=1;);
  // BS.1770 K-weighting filter stages, adjusted to the host sample rate.
  k=tan($pi*1681.974450955533/srate); q=0.7071752369554196;
  vh=10^(3.999843853973347/20); vb=vh^0.4996667741545416;
  d=1+k/q+k*k;
  sb0=(vh+vb*k/q+k*k)/d; sb1=2*(k*k-vh)/d; sb2=(vh-vb*k/q+k*k)/d;
  sa1=2*(k*k-1)/d; sa2=(1-k/q+k*k)/d;
  k=tan($pi*38.13547087602444/srate); q=0.5003270373238773;
  d=1+k/q+k*k; ha1=2*(k*k-1)/d; ha2=(1-k/q+k*k)/d;
);
@block
playing=play_state==1;
token=slider1;
slot=slider2;
oldsr!=srate ? coefficients();
(!playing || token!=lasttoken || slot!=lastslot || abs(play_position-expected)>0.015 || oldsr!=srate) ? (
  reset_window(); window=-1000000000;
  memset(lpL,0,8); memset(lpR,0,8);
  left.s1=left.s2=left.h1=left.h2=0;
  right.s1=right.s2=right.h1=right.h2=0;
);
lasttoken=token; lastslot=slot; oldsr=srate;
expected=play_position+samplesblock/srate;
samplepos=floor(play_position*srate+0.5);
@sample
playing && token>0 ? (
  w=floor(samplepos*10/srate+0.0000001);
  w!=window ? (
    // Publish only complete, project-time-aligned windows.
    n>=floor(srate*0.1)-2 && n<=ceil(srate*0.1)+2 && w==window+1 ? (
      base=(slot*32+(window%32+32)%32)*32;
      gmem[base]=0;
      gmem[base+1]=token; gmem[base+2]=window;
      gmem[base+3]=total/n; gmem[base+4]=peak;
      gmem[base+5]=weighted/n;
      i=0; loop(8,gmem[base+6+i]=acc[i]/n; i+=1;);
      gmem[base]=token;
    );
    reset_window(); window=w;
  );
  slot==32 ? (
    l=left.kfilter(spl0); r=right.kfilter(spl1);
    weighted+=l*l+r*r;
  ) : (
    i=0; prevL=0; prevR=0;
    loop(8,
      lpL[i]+=coeff[i]*(spl0-lpL[i]);
      lpR[i]+=coeff[i]*(spl1-lpR[i]);
      l=lpL[i]-prevL; r=lpR[i]-prevR;
      acc[i]+=(l*l+r*r)*0.5;
      prevL=lpL[i]; prevR=lpR[i]; i+=1;
    );
  );
  total+=(spl0*spl0+spl1*spl1)*0.5;
  peak=max(peak,max(abs(spl0),abs(spl1)));
  n+=1;
);
samplepos+=1;
]====],
["MI Cut.jsfx"]=[====[desc:Mix Intelligence Cut (0.3.0-test2)
slider1:250<63,8000,1>Frequency (Hz)
slider2:0<-3,0,0.01>Gain (dB)
slider3:1<0.7,2,0.01>Q
slider4:0<-6,0,0.01>Output trim (dB)
@init
z1l=z2l=z1r=z2r=0;
oldsr=0;
function coefficients() local(w,c,alpha,A,a0) (
  w=2*$pi*min(slider1,srate*0.45)/srate;
  c=cos(w); alpha=sin(w)/(2*slider3);
  A=10^(slider2/40);
  a0=1+alpha/A;
  b0=(1+alpha*A)/a0; b1=-2*c/a0; b2=(1-alpha*A)/a0;
  a1=-2*c/a0; a2=(1-alpha/A)/a0;
  gain=10^(slider4/20);
  oldsr=srate;
);
@slider
coefficients();
@block
oldsr!=srate ? coefficients();
@sample
// Transposed direct form II, independently for L and R.
l=spl0; r=spl1;
yl=b0*l+z1l; z1l=b1*l-a1*yl+z2l; z2l=b2*l-a2*yl;
yr=b0*r+z1r; z1r=b1*r-a1*yr+z2r; z2r=b2*r-a2*yr;
spl0=yl*gain; spl1=yr*gain;
]====],
}

local NS="MixIntelligencePrototype"
local TITLE="Mix Intelligence "..controller.version

local function message(s) R.ShowMessageBox(s,TITLE,0) end

local project
local token

local c,cursor,first,last
local phase="setup"
local tracks,protected={},{}
local owned_play,closed=false,true
local start_time,last_position,playing_since,pending_play,ending_since
local audition=true
local function active() return R.EnumProjects(-1,"")==project end
local function stop()
  pending_play=nil
  if owned_play and R.ValidatePtr(project,"ReaProject*") then R.OnStopButtonEx(project) end
  owned_play=false
end
local function cleanup()
  if closed then return end
  closed=true
  stop()
  if c and c.phase~="committed" and not c:rollback() then
    message("Rücknahme unvollständig. Mix-Intelligence-Effekte im Projekt prüfen.")
  end
  if cursor and active() then R.SetEditCurPos2(project,cursor,false,false) end
  if R.GetExtState(NS,"lock")==tostring(token) then R.DeleteExtState(NS,"lock",false) end
end

local function must(ok,value)
  if not ok then error(value or "Mix Intelligence wurde angehalten.",0) end
  return value
end
local function begin(position)
  pending_play={position=position,when=R.time_precise()+0.12}
  last_position,playing_since,ending_since=nil,nil,nil
end
local function start_pending()
  if not pending_play or R.time_precise()<pending_play.when then return end
  if R.GetPlayState()~=0 then error("Wiedergabe vor dem Start unterbrochen.",0) end
  R.SetEditCurPos2(project,pending_play.position,false,false)
  R.OnPlayButtonEx(project)
  owned_play=true
  start_time=R.time_precise()
  pending_play=nil
end
local function start()
  if R.GetPlayState()~=0 or R.GetSetRepeat(-1)~=0 then
    message("Wiedergabe stoppen und Wiederholung ausschalten."); return
  end
  first,last=R.GetSet_LoopTimeRange2(project,false,false,0,0,false)
  if last<=first then
    local playable_end=R.GetProjectLength(project)-0.4
    local duration=math.min(12,playable_end)
    first=math.max(0,math.min(R.GetCursorPositionEx(project),playable_end-duration))
    last=first+duration
  end
  if first<0 or last-first<3 or last-first>60 then
    message("Einen spielbaren Zeitbereich zwischen 3 und 60 Sekunden wählen."); return
  end
  local n=0
  for _ in pairs(protected) do n=n+1 end
  if #tracks<2 or n>=#tracks or #tracks>32 then
    message("2 bis 32 Spuren auswählen und mindestens eine zur Korrektur freigeben."); return
  end
  if R.CountSelectedTracks(project)~=#tracks then
    message("Die Spurauswahl hat sich geändert. Mix Intelligence neu öffnen."); return
  end
  for i,t in ipairs(tracks) do
    if R.GetSelectedTrack(project,i-1)~=t.ptr then
      message("Die Spurauswahl hat sich geändert. Mix Intelligence neu öffnen."); return
    end
  end
  cursor=R.GetCursorPositionEx(project)
  c=controller.new(R,core,receiver,project,tracks,protected,token,first,last)
  must(c:prepare())
  phase="measure"
  begin(math.max(0,first-0.35))
end


local function measure()
  if pending_play then return end
  local now=R.time_precise()
  if ending_since then
    if now-ending_since<0.12 then return end
    local next_phase=must(c:finish(verify.compare))
    if next_phase=="measure" then begin(math.max(0,first-0.35))
    elseif next_phase=="preview" then phase="preview"
    else message(c.reason or "Keine geeignete Korrektur berechnet."); cleanup() end
    return
  end
  local elapsed=now-start_time
  local state=R.GetPlayState()
  local position=R.GetPlayPositionEx(project)
  if state~=1 then
    if playing_since or elapsed>1.5 then error("Wiedergabe unterbrochen.",0) end
    return
  end
  playing_since=true
  if last_position and (position<last_position-0.03 or position-last_position>0.6) then
    error("Wiedergabeposition gesprungen.",0)
  end
  last_position=position
  if elapsed>last-first+5 then error("Zeitlimit bei der Messung überschritten.",0) end
  must(c:poll(position))
  if position<last+0.25 then return end
  stop()
  ending_since=now
end

local function ensure_effects()
 local dir=R.GetResourcePath().."/Effects/Mix Intelligence/"..controller.version
 R.RecursiveCreateDirectory(dir,0)
 for name,data in pairs(effects) do
  local path=dir.."/"..name
  local file,err,code=io.open(path,"rb")
  if file then local old=file:read("*a"); file:close(); assert(old==data,"Bestehende Effektdatei weicht ab: "..name)
  else
   assert(code==2,err)
   local tmp=path..".composition-pending"
   local prior=io.open(tmp,"rb")
   if prior then prior:close(); error("Unvollständige Installation: "..tmp) end
   local w=assert(io.open(tmp,"wb"))
   local ok,e=w:write(data); local done,ce=w:close()
   if not ok or not done then os.remove(tmp); error(e or ce) end
   if not os.rename(tmp,path) then os.remove(tmp); error("Effekt konnte nicht installiert werden: "..name) end
  end
 end
end
local function reset()
 assert(closed,"Mix-Sitzung läuft bereits.")
 assert(R.GetExtState(NS,"lock")=="","Mix Intelligence läuft bereits separat.")
 ensure_effects()
 project=R.EnumProjects(-1,"")
 token=math.floor(R.time_precise()*1000)%1048575+1
 R.SetExtState(NS,"lock",tostring(token),false)
 closed=false; c=nil; cursor=nil; first=nil; last=nil; phase="setup"; tracks={}; protected={}; audition=true
 pending_play=nil; owned_play=false
 for i=0,R.CountSelectedTracks(project)-1 do
  local ptr=R.GetSelectedTrack(project,i)
  local _,name=R.GetTrackName(ptr)
  tracks[#tracks+1]={ptr=ptr,id=R.GetTrackGUID(ptr),name=name}
 end
end
local function safe(fn)
 local ok,err=xpcall(fn,debug.traceback)
 if not ok then cleanup(); message(err:match("^[^\n]+") or err) end
end
local function poll()
 if closed then return end
 safe(function()
  assert(active(),"REAPER-Projekt gewechselt.")
  assert(R.GetExtState(NS,"lock")==tostring(token),"Mix-Sitzung verloren.")
  start_pending()
  if phase=="measure" then measure()
  elseif phase=="preview" then
   must(c:validate())
   if owned_play and (R.GetPlayPositionEx(project)>=last or (R.GetPlayState()~=1 and R.time_precise()-start_time>0.5)) then stop() end
  end
 end)
end
local function draw(ctx)
 R.ImGui_TextWrapped(ctx,TITLE.." · Gesamtmix analysieren")
 if closed then
  R.ImGui_TextWrapped(ctx,"2 bis 32 Spuren auswählen. Optional Zeitbereich markieren.")
  if R.ImGui_Button(ctx,"Spurauswahl einlesen") then safe(reset) end
  return
 end
 if phase=="setup" then
  R.ImGui_TextWrapped(ctx,"Spurschutz optional. Ohne Schutz wird der Gesamtmix optimiert.")
  for i,t in ipairs(tracks) do
   local changed,value=R.ImGui_Checkbox(ctx,t.name.." schützen##mix"..i,protected[t.id]==true)
   if changed then protected[t.id]=value and true or nil end
  end
  if R.ImGui_Button(ctx,"Mix analysieren") then safe(start) end
 elseif phase=="measure" then
  R.ImGui_TextWrapped(ctx,c.attempt and ("Kontrollmessung "..c.attempt.." von maximal 3") or "Original wird gemessen")
 elseif phase=="preview" then
  R.ImGui_TextWrapped(ctx,("A/B-Vergleich · Pegelunterschied vor Abgleich: %.1f dB"):format(math.abs(c.best.match)))
  local function listen(corrected)
   if R.GetPlayState()~=0 and not owned_play then message("Wiedergabe stoppen."); return end
   stop(); must(c:ab(corrected)); audition=corrected; begin(first)
  end
  if R.ImGui_Button(ctx,"A · Original") then safe(function() listen(false) end) end
  R.ImGui_SameLine(ctx)
  if R.ImGui_Button(ctx,"B · Korrektur") then safe(function() listen(true) end) end
  if R.ImGui_Button(ctx,"Wiedergabe stoppen") then safe(stop) end
  if R.ImGui_Button(ctx,"Übernehmen") then safe(function() stop(); must(c:commit()); cleanup() end) end
 end
 if not closed and R.ImGui_Button(ctx,"Abbrechen / Verwerfen") then safe(cleanup) end
end
R.atexit(cleanup)
return {draw=draw,poll=poll,close=cleanup,active=function() return not closed end}
end)()
