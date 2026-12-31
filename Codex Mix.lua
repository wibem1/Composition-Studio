-- Share the Studio meter, conflict engine and A/B verifier. No permanent meter FX.
return function(R,engine,revolt,decode,root,dir,publish)
 local M={}
 local here=debug.getinfo(1,"S").source:match("^@(.*/)")
 local adaptive=dofile((here or "").."Codex Adaptive EQ.lua")
 local lock="MixIntelligencePrototype"
 local job,last,retry
 local now=R.time_precise
 local function path(j,key) return "mix/"..j.id.."."..key end
 local function signal(j,key,value) publish(path(j,key),value or {time=os.time()}) end
 local function read(j,key)
  local f=io.open(root..path(j,key),"rb")
  if not f then return end
  local s=f:read("*a");f:close()
  return decode(s)
 end
 local function state(j,stage,reason)
  j.phase=stage;j.since=now()
  j.report.status=stage;j.report.time=os.time();j.report.reason=reason
  publish("results/"..j.id..".json",j.report)
 end
 -- The controller has a per-pass guard. This reference additionally spans
 -- preview, MCP handoff and both passes. Never rebase an active comparison.
 local function masterState(project)
  local ptr=assert(R.GetMasterTrack(project),"Master fehlt")
  local gain=R.GetMediaTrackInfo_Value(ptr,"D_VOL")
  local fx=R.GetMediaTrackInfo_Value(ptr,"I_FXEN")
  assert(gain>=0 and gain<math.huge and (fx==0 or fx==1),"Ungültige Masterwerte")
  return {gain=gain,fx=fx,db=gain==0 and "stumm" or ("%.6f dB"):format(20*math.log(gain,10)),
    exact=("%.17g"):format(gain)}
 end
 local function guardMaster(j)
  local ref=j.report.masterReference
  local cur=masterState(j.project)
  if cur.fx==ref.fx and cur.gain==ref.gain then return end
  local code=cur.fx~=ref.fx and "master_fx" or "master_gain"
  j.report.interruption={code=code,phase=j.phase,time=os.time(),actual=cur,
    positionQN=R.TimeMap2_timeToQN(j.project,R.GetPlayPositionEx(j.project))}
  if code=="master_fx" then error("Master-FX deaktiviert. Vergleich gestoppt.",0) end
  error(("Masterpegel geändert (%s → %s). Neue Originalmessung erforderlich."):format(ref.db,cur.db),0)
 end
 local function stopTransport(j)
  if j.play and R.ValidatePtr(j.project,"ReaProject*") then R.OnStopButtonEx(j.project) end
  j.play=false
  if j.cursor and R.EnumProjects(-1,"")==j.project then
   R.SetEditCurPos2(j.project,j.cursor,false,false)
  end
 end
 local function stop(j)
  stopTransport(j)
  if j.c then
   local ok=j.c:rollback()
   assert(ok,"Mess-Effekte prüfen – Rücknahme unvollständig")
   j.c=nil
  end
 end
 local labels={measuring="Originalmessung",preparing="Revolt wird geprüft",ready="Klangvorschlag",
  optimizing="Klangtest",verifying="Kontrollmessung",confirming="Übernahme",restoring="Rücknahme",
  analyzed="Analyse abgeschlossen",restored="Ausgangsklang wiederhergestellt",unchanged="Keine Änderung",
  discarded="Verworfen",applied="Optimierung übernommen",failed="Fehler",restore_failed="Rücknahme prüfen"}
 local function finish(j,status,reason)
  local clean,err=pcall(stop,j)
  if not clean then status,reason="restore_failed",tostring(err) end
  if j.eq then
   if not clean and j.c then
    j.report.remainingFX={}
    for _,x in ipairs(j.c.owned) do
     table.insert(j.report.remainingFX,{id=x.track.id,guid=x.guid,kind=x.kind})
    end
   end
   j.report.rollback=not clean and "failed" or j.committed and "kept" or j.testing and "restored" or "not_needed"
  end
  if R.GetExtState(lock,"lock")==tostring(j.token) then R.DeleteExtState(lock,"lock",false) end
  job=nil
  if clean and not j.cleanupError and j.report.interruption and j.report.interruption.code=="master_gain"
    and (status=="restored" or status=="discarded" or (status=="failed" and not j.worker)) then
   retry={project=j.project,id=j.report.projectId,request=j.request,previous=j.id}
  end
  last="Mix Intelligence · "..(labels[status] or status)..(reason and reason~="" and (" · "..reason) or "")
  if j.adaptive and j.report.variants then
   if j.committed then
    last=last..(" · Variante %d bestätigt (%.3f Punkte)"):format(j.report.bestIndex,j.report.eqCheck.score)
   end
   for _,v in ipairs(j.report.variants) do
    local points=v.check.score and ("%.3f Punkte"):format(v.check.score) or "keine Wertung"
    last=last..("\nVariante %d · %s%s"):format(v.index,points,v.eligible and "" or " · verworfen")
   end
  end
  if j.report.before then
   local data=status=="applied" and j.report.after or j.report.before
   last=last..(" · Masterspitze %.1f dBFS"):format(data.master.peakDb)
   for _,t in ipairs(j.tracks) do
    local row=data.tracks[t.id]
    last=last..("\n%s · RMS %.1f dBFS"):format(row.instance,row.rmsDb)
   end
  end
  state(j,status,reason)
 end
 local function abort(j,why)
  if j.eq then
   return finish(j,j.testing and "restored" or j.phase=="ready" and "discarded" or "failed",why)
  end
  local ok,err=pcall(stop,j)
  if not ok then j.cleanupError=true;why=tostring(err) end
  if j.worker then
   signal(j,"abort")
   j.why=why
   state(j,"restoring",why)
  else finish(j,"failed",why) end
 end
 local function validate(j)
  assert(R.EnumProjects(-1,"")==j.project and R.GetExtState(lock,"lock")==tostring(j.token),"Projekt oder Messsitzung gewechselt")
  local _,id=R.GetProjExtState(0,"CompositionStudio","WorkflowProjectIdV1")
  assert(id==j.report.projectId,"Projekt geändert")
  guardMaster(j)
  local _,refs=revolt.snapshot()
  for _,t in ipairs(j.tracks) do
   local ref=refs[t.id]
   assert(ref and ref.t==t.ptr and ref.row.fxGuid==t.fxGuid and ref.row.instanceId==t.instanceId and
      ref.row.instance==t.instance,"Revolt-Zuordnung geändert")
   local enabled=false
   for k=0,R.TrackFX_GetCount(t.ptr)-1 do
    if R.TrackFX_GetFXGUID(t.ptr,k)==t.fxGuid then
     enabled=R.TrackFX_GetEnabled(t.ptr,k) and not R.TrackFX_GetOffline(t.ptr,k)
    end
   end
   assert(enabled,"Instrument deaktiviert: "..t.instance)
  end
 end
 local function begin(j,phase)
  validate(j)
  assert(R.GetPlayState()==0,"Transport zuerst stoppen")
  engine.ensure()
  if j.eq and phase=="verifying" then
   if j.adaptive then
    adaptive.nextPlan(j.report)
    if j.selective then
     -- Do not mutate the controller's original protected set across trials.
     j.references={}
     for _,id in ipairs(j.ids) do j.references[id]=true end
     for _,cut in ipairs(j.report.plan) do
      assert(j.references[cut.id] and not j.protected[cut.id],"Unzulässiges Filterziel")
      j.references[cut.id]=nil
     end
    end
    j.report.after=nil;j.report.eqCheck=nil;j.report.comparison=nil
   end
   j.testing=true
   assert(j.c:testEQ(j.report.plan))
  else
   j.c=engine.controller.new(R,engine.core,engine.receiver,j.project,j.tracks,j.protected,j.token,j.a,j.b)
   assert(j.c:prepare())
  end
  guardMaster(j)
  state(j,phase)
  j.position=nil
  R.SetEditCurPos2(j.project,math.max(0,j.a-.35),false,false)
  R.OnPlayButtonEx(j.project);j.play=true
 end
 local function db(power) return 10*math.log(math.max(1e-14,power),10) end
 local function summary(j,frames)
  local report={windows=#frames,tracks={},centersHz=engine.core.centers}
  local conflicts=assert(engine.core.conflicts(frames,j.ids))
  local function level(id)
   local power,peak,bands=0,0,{}
   for _,f in ipairs(frames) do
    power=power+f.power[id];peak=math.max(peak,f.peaks[id])
    for k,x in ipairs(f[id]) do bands[k]=(bands[k] or 0)+x end
   end
   for k,x in ipairs(bands) do bands[k]=db(x/#frames) end
   return {rmsDb=db(power/#frames),peakDb=db(peak^2),bandsDb=bands,conflicts=conflicts[id]}
  end
  report.master=level(engine.controller.master_id);report.master.bandsDb=nil
  for _,t in ipairs(j.tracks) do
   local s=level(t.id)
   s.name=t.name;s.fxGuid=t.fxGuid;s.instance=t.instance;s.instanceId=t.instanceId
   s.protected=j.protected[t.id] or false
   report.tracks[t.id]=s
  end
  report.cuts=assert(engine.core.plan(frames,j.protected,j.ids))
  return report
 end
 local function sameBandGain(j,cut)
  local total=0
  for _,t in ipairs(j.tracks) do
   if t.id==cut.id then
    for i=0,R.TrackFX_GetCount(t.ptr)-1 do
     local ok,name=R.TrackFX_GetFXName(t.ptr,i,"")
     if ok and name:find("Mix Intelligence Cut",1,true) and R.TrackFX_GetEnabled(t.ptr,i)
       and not R.TrackFX_GetOffline(t.ptr,i) and math.abs(R.TrackFX_GetParam(t.ptr,i,0)-cut.hz)<.01 then
      total=total+math.min(0,R.TrackFX_GetParam(t.ptr,i,1))
     end
    end
   end
  end
  return total
 end
 local function measured(j)
  local collector=j.c.collector
  assert(collector:complete(),"Zu wenige synchrone Messfenster")
  local frames=collector.frames
  if j.eq then
   stopTransport(j)
   validate(j)
   assert(j.c:pauseEQ())
  else stop(j) end
  guardMaster(j)
  local data=summary(j,frames)
  if not j.original then
   j.original=frames;j.report.before=data
   if j.command=="analyze_mix" then return finish(j,"analyzed") end
   if #data.cuts==0 then return finish(j,"unchanged","Keine relevante Überdeckung") end
   assert(data.master.peakDb>-90,"Master ohne Signal")
   j.revision=R.GetProjectStateChangeCount(j.project)
   if j.eq then
    local plan,changed={},{}
    for _,cut in ipairs(data.cuts) do
     local t=assert(data.tracks[cut.id])
     assert(not t.protected and not changed[cut.id] and t.rmsDb>-65,"Ungültiges oder zu leises EQ-Ziel")
     changed[cut.id]=true
     plan[#plan+1]={id=cut.id,instance=t.instance,name=t.name,hz=cut.hz,q=cut.q,
      gain_db=-math.floor(-cut.gain_db*100+.5)/100,trim_db=0}
    end
    for _,id in ipairs(j.ids) do if not changed[id] then j.protected[id]=true end end
    j.report.plan=plan
    if j.selective then
     for _,cut in ipairs(plan) do
      cut.existingGainDb=sameBandGain(j,cut)
      if cut.existingGainDb<0 then
       cut.gain_db=-math.floor(-cut.gain_db*75+.5)/100
      end
     end
     adaptive.initSelective(j.report)
    elseif j.adaptive then adaptive.init(j.report) end
    j.report.expiresAt=os.time()+600
    return state(j,"ready")
   end
   signal(j,"input",data)
   local cmd='"/usr/bin/python3" -B "'..dir..'Codex Mix.py" "'..root..'mix/'..j.id..'"'
   assert(not (dir..root):find('["\r\n]'),"Ungültiger Installationspfad")
   assert(R.ExecProcess(cmd,-2)~=nil,"MCP-Start fehlgeschlagen")
   j.worker=true
   state(j,"preparing")
  else
   j.report.after=data
   if j.eq then j.report.eqCheck={bands={}} end
   local result,why,kind=engine.verify.compare(j.original,frames,j.references or j.protected,j.report.plan,engine.core,engine.controller.master_id,j.ids,j.report.eqCheck)
   j.report.comparison=result
   if j.adaptive then
    local action,reason=adaptive.record(j.report,result,why,kind)
    if action=="restore" then return abort(j,reason) end
    if action=="next" then
     validate(j)
     assert(j.c:resetEQ())
     return begin(j,"verifying")
    end
   end
   if not result then return abort(j,why or "Keine Verbesserung") end
   validate(j)
   if j.eq then
    assert(j.c:commitEQ())
    j.committed=true
    return finish(j,"applied")
   end
   signal(j,"keep")
   state(j,"confirming")
  end
 end
 function M.start(q,project,previous)
  assert(engine and not job and R.GetExtState(lock,"lock")=="","Mix Intelligence nicht verfügbar oder belegt")
  assert(R.GetPlayState()==0 and R.GetSetRepeat(-1)==0,"Wiedergabe stoppen und Repeat ausschalten")
  assert(q.command=="analyze_mix" or q.mode=="proposal","Optimierung erfordert Freigabe")
  assert(type(q.startQN)=="number" and type(q.endQN)=="number" and q.startQN>=0 and q.endQN<=1000000 and q.endQN>q.startQN,"Ungültiger Zeitbereich")
  local a,b=R.TimeMap2_QNToTime(0,q.startQN),R.TimeMap2_QNToTime(0,q.endQN)
  assert(b-a>=3 and b-a<=60,"Messdauer 3 bis 60 Sekunden")
  assert(type(q.targets)=="table" and #q.targets>=2 and #q.targets<=16,"2 bis 16 gebundene Spuren erforderlich")
  local _,refs=revolt.snapshot()
  local j={project=R.EnumProjects(-1,""),token=math.floor(now()*1000)%1048575+1,command=q.command,
    id=q.requestId,a=a,b=b,tracks={},protected={},ids={},report={protocol=1,requestId=q.requestId,
    projectId=project,command=q.command,startQN=q.startQN,endQN=q.endQN}}
  j.selective=q.command=="optimize_eq_selective"
  j.adaptive=j.selective or q.command=="optimize_eq"
  j.eq=j.adaptive or q.command=="propose_eq"
  local seen={}
  for _,v in ipairs(q.targets) do
   local ref=assert(refs[v.trackGuid],"Spur fehlt")
   local t=ref.row
   assert(t.binding=="stored" and t.fxGuid==v.fxGuid and t.instanceId==v.instanceId and
     t.instance==v.instance and not seen[t.instanceId] and not seen[t.instance],"MCP-Bindung fehlt, geändert oder doppelt")
   seen[t.instanceId]=true;seen[t.instance]=true
   j.ids[#j.ids+1]=v.trackGuid
   j.tracks[#j.tracks+1]={id=v.trackGuid,ptr=ref.t,name=t.name,fxGuid=t.fxGuid,instance=t.instance,instanceId=t.instanceId}
   if v.protected then j.protected[v.trackGuid]=true end
  end
  if j.eq then
   for _,id in ipairs(j.ids) do if not j.protected[id] then j.hasTarget=true end end
   assert(j.hasTarget,"Alle EQ-Ziele sind geschützt")
  end
  for _,key in ipairs({"input","plan","done","approve","keep","changed","abort"}) do
   assert(not R.file_exists(root..path(j,key)),"Mix-ID bereits verwendet")
  end
  j.request=q
  j.report.retryOf=previous
  j.report.masterReference=masterState(j.project)
  assert(j.report.masterReference.fx==1,"Master-FX deaktiviert")
  job=j;last=nil;retry=nil
  R.SetExtState(lock,"lock",tostring(j.token),false)
  j.cursor=R.GetCursorPositionEx(j.project)
  local ok,why=pcall(begin,j,"measuring")
  if not ok then finish(j,"failed",tostring(why)) end
 end
 local function step(j)
  local elapsed=now()-j.since
  if j.worker and not j.c then
   local done=read(j,"done")
   if done then
    j.report.failures=done.failures
    return finish(j,done.status,j.why or done.reason)
   end
  end
  if j.phase=="restoring" or j.phase=="confirming" then
   if elapsed>45 then finish(j,"unconfirmed","MCP-Abschluss nicht bestätigt – Parameter prüfen") end
   return
  end
  assert(R.EnumProjects(-1,"")==j.project and R.GetExtState(lock,"lock")==tostring(j.token),"Sitzungswechsel")
  guardMaster(j)
  if j.c and j.phase~="ready" then
   assert(elapsed<j.b-j.a+6,"Messung abgelaufen")
   local pos=R.GetPlayPositionEx(j.project)
   if R.GetPlayState()~=1 then
    if elapsed<1 and not j.position then return end
    assert(j.position and j.position>=j.b-.15,"Wiedergabe unterbrochen")
    return measured(j)
   end
   assert(not j.position or (pos>=j.position-.03 and pos<=j.position+.65),"Wiedergabeposition gesprungen")
   j.position=pos
   assert(j.c:poll(pos))
   if pos>=j.b+.25 then measured(j) end
  elseif j.phase=="preparing" then
   assert(elapsed<45,"MCP-Startzeit überschritten")
   local plan=read(j,"plan")
   if plan then
    assert(#plan>0,"Leerer Klangplan")
    for _,v in ipairs(plan) do
     assert(j.report.before.tracks[v.id] and not j.protected[v.id],"Geschütztes oder unbekanntes Ziel")
    end
    j.report.plan=plan
    state(j,"ready")
   end
  elseif j.phase=="ready" then
   assert(elapsed<(j.eq and 600 or 165),"Vorschau abgelaufen")
   if j.approved then
    validate(j)
    assert(R.GetPlayState()==0 and R.GetProjectStateChangeCount(j.project)==j.revision,"Projekt seit Messung verändert")
    if j.eq then return begin(j,"verifying") end
    signal(j,"approve");state(j,"optimizing")
   end
  elseif j.phase=="optimizing" then
   assert(elapsed<45,"MCP-Änderung abgelaufen")
   if read(j,"changed") then
    local changed={}
    for _,row in ipairs(j.report.plan) do changed[row.id]=true end
    for _,id in ipairs(j.ids) do if not changed[id] then j.protected[id]=true end end
    begin(j,"verifying")
   end
  end
 end
 function M.poll()
  if not job then return end
  local ok,err=pcall(step,job)
  if not ok and job then abort(job,tostring(err)) end
 end
 function M.status() return job and job.phase end
 function M.draw(ctx,blocked)
  local j=job
  if not j then
   if last then
    R.ImGui_TextWrapped(ctx,last)
    if retry and not blocked and R.EnumProjects(-1,"")==retry.project and R.GetPlayState()==0 then
     local _,id=R.GetProjExtState(0,"CompositionStudio","WorkflowProjectIdV1")
     if id==retry.id then
      local m=masterState(retry.project)
      if m.fx~=1 or m.gain~=retry.gain then retry.gain=m.gain;retry.since=now() end
      if m.fx==1 and now()-retry.since>=2 and R.ImGui_Button(ctx,"Mit aktuellem Masterpegel neu messen") then
       local q=retry.request
       q.requestId=R.genGuid(""):gsub("[^%x]",""):lower()
       local ok,why=pcall(M.start,q,id,retry.previous)
       if not ok then last=tostring(why) end
       return
      end
     end
    elseif retry then retry.gain=nil end
    if R.ImGui_Button(ctx,"Mixmeldung schließen") then last=nil;retry=nil end
   end
   return
  end
  R.ImGui_TextWrapped(ctx,"Mix Intelligence · "..(labels[j.phase] or j.phase))
  R.ImGui_TextWrapped(ctx,"Master "..j.report.masterReference.db.." · Fader und FX bis zum Abschluss unverändert lassen.")
  if j.phase=="ready" then
   if j.selective then
    local r=j.report
    R.ImGui_TextWrapped(ctx,("Selektiver EQ-Test · %d Einzeltests (50 und 100 %% der angezeigten Grenzen), bis zu zwei Kombinationen (Q 1 oder 1,5) und eine Bestätigung. Maximal %d Durchläufe zu je %.1f s. Nur bestätigte Verbesserungen bleiben."):format(r.singleCount,r.maxPasses,j.b-j.a))
   elseif j.adaptive then
    R.ImGui_TextWrapped(ctx,"Adaptive EQ-Optimierung · Die Liste zeigt die maximalen Absenkungen. Nach Freigabe folgen drei Tests (50 %, 100 %, je Band 25 oder 75 % mit Q 1 oder 1,5) und ggf. eine Bestätigungsmessung. Nur der bestätigte Gesamtsieger bleibt. Kein Ausgangstrim.")
   elseif j.eq then
    R.ImGui_TextWrapped(ctx,("Gemeinsamer EQ-Test · %d zusätzliche Glockenfilter, kein Ausgangstrim. Alle gemeinsam übernehmen oder zurücknehmen."):format(#j.report.plan))
   end
   if R.ImGui_BeginChild(ctx,"##mixplan",0,100) then
    for _,v in ipairs(j.report.plan) do
     if j.eq then
      local info=("%s · %d Hz · %.2f dB · Q %.2f"):format(v.name,v.hz,v.gain_db,v.q)
      if j.selective and v.existingGainDb<0 then info=info..(" · bereits %.2f dB"):format(v.existingGainDb) end
      R.ImGui_TextWrapped(ctx,info)
     else
      local s=v.track.instance.." · "..v.hz.." Hz"
      local names={volume="Pegel (dB)",rvbMix="Hall (%)",flt1freq="Filter (Hz)"}
      for k,x in pairs(v.after) do s=s.." · "..(names[k] or k).." "..v.before[k].." → "..x end
      R.ImGui_TextWrapped(ctx,s)
     end
    end
    R.ImGui_EndChild(ctx)
   end
   if R.ImGui_Button(ctx,j.adaptive and "Testen und nur bestätigten Sieger übernehmen" or "Testen und bei Verbesserung übernehmen") then j.approved=true end
  elseif j.adaptive and j.phase=="verifying" then
   local r=j.report
   if j.selective then
    local stages={single="Einzeltest",combined="Kombination",refined="Feinabstimmung",confirmation="Bestätigung"}
    R.ImGui_TextWrapped(ctx,("%s · Variante %d"):format(stages[r.stage],r.confirmingIndex or #r.variants+1))
    for _,cut in ipairs(r.plan) do
     R.ImGui_TextWrapped(ctx,("%s · %d Hz · %.2f dB · Q %.2f"):format(cut.name,cut.hz,cut.gain_db,cut.q))
    end
   else
    R.ImGui_TextWrapped(ctx,r.confirmingIndex and ("Bestätigung · Variante "..r.confirmingIndex)
     or ("Variante %d von 3"):format(#r.variants+1))
   end
  end
  if j.phase~="confirming" and j.phase~="restoring" and R.ImGui_Button(ctx,"Mixauftrag abbrechen") then abort(j,"Abgebrochen") end
 end
 function M.close()
  if job then
   if job.worker and job.phase~="confirming" then pcall(signal,job,"abort") end
   if job.eq then abort(job,"Studio geschlossen.")
   else finish(job,"interrupted","Studio geschlossen. MCP-Abschluss im Mixprotokoll prüfen.") end
  end
 end
 return M
end
