-- Composition proposals and scoped Revolt / universal VST setup. No external apply command.
return function(R, workflow, decode, translate, plan, programForName, engine)
  local dir=debug.getinfo(1,"S").source:match("^@(.*/)")
  local revolt=dofile((dir or "").."Codex Revolt.lua")(R,workflow,decode,programForName)
  local arrangement=dofile((dir or "").."Codex Arrangement.lua")(R,workflow,decode)
  local midi=dofile((dir or "").."Codex MIDI.lua")(R,workflow,decode)
  local instruments=dofile((dir or "").."Codex Instruments.lua")(R,workflow,decode,dir or "")
  local root=R.GetResourcePath().."/CompositionStudioBridge/"
  R.RecursiveCreateDirectory(root.."results",0)
  R.RecursiveCreateDirectory(root.."snapshots",0)
  local vst=dofile((dir or "").."Codex VST.lua")(R,workflow,decode,root)
  workflow.instruments=instruments
  workflow.labels.instrument_setup="Instrumenteneinrichtung"
  workflow.vst=vst
  workflow.labels.vst_edit="VST-Änderung"
  workflow.midi=midi
  workflow.labels.midi_edit="MIDI-Bearbeitung"
  workflow.arrangement=arrangement
  workflow.labels.arrangement="Arrangement"
  workflow.states.discarded="Verworfen"
  local session=R.genGuid("")
  local nextPoll,nextState,lastProject,lastStatus,lastError=0,0
  local published={}
  local VST_READ={"list_plugins","list_parameters","snapshot_plugin","diff_snapshots","list_presets","resolve_rvps_bindings"}
  local VST_WRITE={"propose_param_changes","propose_restore_snapshot","propose_preset_change"}
  local VST_ALL={"list_plugins","list_parameters","snapshot_plugin","diff_snapshots","list_presets","propose_param_changes","propose_restore_snapshot","propose_preset_change","resolve_rvps_bindings","rebind_rvps"}
  local function in_list(tbl,val)
    for _,v in ipairs(tbl) do if v==val then return true end end
    return false
  end
  local function publish(path,value)
    local data=workflow.encode(value)
    local tmp=root..path..".tmp"
    local f=assert(io.open(tmp,"wb"))
    local ok,err=f:write(data)
    assert(f:close())
    assert(ok,err)
    assert(os.rename(tmp,root..path))
  end
  local mix
  if engine then
    R.RecursiveCreateDirectory(root.."mix",0)
    mix=dofile(dir.."Codex Mix.lua")(R,engine,revolt,decode,root,dir,publish)
    workflow.mix=mix
    R.atexit(mix.close)
  end
  local function result(id,project,status,detail,proposal,arranged,edited,instrumentSetup,vstResult)
    publish("results/"..id..".json",{protocol=1,requestId=id,projectId=project,
      status=status,arrangement=arranged,midi=edited,instrumentSetup=instrumentSetup,vst=vstResult,detail=detail,proposalId=proposal,time=os.time()})
  end
  local function sync(project)
    for _,r in ipairs(workflow.records) do
      local id=r.codexId
      if id and id:match("^[a-f0-9]+$") and #id==32 and r.codexProject==project then
        if published[id]~=r.state then
          result(id,project,r.state,r.codexSummary,r.id,r.arrangementResult,r.midiResult,r.instrumentResult,r.vstResult)
          published[id]=r.state
        end
      end
    end
  end
  local function accept(q,project,status)
    assert(q.protocol==1 and (q.command=="submit_composition" or q.command=="submit_arrangement" or q.command=="edit_midi" or q.command=="edit_cc" or q.command=="propose_instrument_setup" or in_list(VST_WRITE,q.command)),"Unbekanntes Protokoll oder Kommando")
    assert(q.mode=="proposal","Nur Vorschläge erlaubt")
    assert(q.session==session and q.projectId==project,"Sitzung oder Projekt gewechselt")
    assert(status=="idle","Studio nicht bereit: "..status)
    assert(q.tempoPolicy==nil or q.tempoPolicy=="preserve","Nur preserve unterstützt")
    if q.command=="edit_midi" or q.command=="edit_cc" then
      assert(type(q.expires)=="number" and q.expires>=os.time() and q.expires<=os.time()+60,"Auftrag abgelaufen")
      return midi.offer(q,project)
    end
    if q.command=="propose_instrument_setup" then
      assert(type(q.expires)=="number" and q.expires>=os.time() and q.expires<=os.time()+60,"Auftrag abgelaufen")
      return instruments.offer(q,project)
    end
    if in_list(VST_WRITE,q.command) then
      assert(type(q.expires)=="number" and q.expires>=os.time() and q.expires<=os.time()+60,"Auftrag abgelaufen")
      if q.command=="propose_param_changes" then return vst.offer_param_changes(q,project) end
      if q.command=="propose_restore_snapshot" then return vst.offer_restore_snapshot(q,project) end
      return vst.offer_preset_change(q,project)
    end
    if q.command=="submit_arrangement" then return arrangement.offer(q,project) end
    local score=q.composition
    assert(type(score)=="table" and not score.score and type(score.tracks)=="table"
      and #score.tracks>=1 and #score.tracks<=128,"1 bis 128 Spuren erwartet")
    local count=0
    for _,t in ipairs(score.tracks) do
      assert(type(t)=="table" and type(t.notes)=="table" and #t.notes>0,"Leere Spur")
      assert(not t.instrument and not t.trackGuid,"Phase 1 unterstützt nur neue MIDI-Spuren")
      count=count+#t.notes
    end
    assert(count<=20000,"Maximal 20000 Noten")
    local raw=workflow.encode(score)
    local cs,why=translate(raw)
    assert(cs,why)
    local jobs,reason=plan(cs,{},{},false)
    assert(jobs,reason)
    assert(#jobs==#score.tracks,"Spurnamen müssen eindeutig sein")
    local title=type(score.title)=="string" and score.title:gsub("%c"," ") or "Komposition"
    if #title>240 or not utf8.len(title) then title="Komposition" end
    local summary=("%s · Spuren %d · Noten %d · Projekttempo bleibt erhalten"):format(title,#jobs,count)
    workflow.offer("engine_json",raw,{request=summary,workflow_provider="codex",workflow_model="extern",
      codexId=q.requestId,codexProject=project,codexSummary=summary})
  end
  local function receive(project,status)
    local path=root.."processing.json"
    local f=io.open(path,"rb")
    if not f then
      if not R.file_exists(root.."request.json") then return end
      assert(os.rename(root.."request.json",path))
      f=assert(io.open(path,"rb"))
    end
    local limit=1024*1024
    local raw=f:read(limit+1) or ""
    f:close()
    local ok,q=false,nil
    if #raw<=limit then ok,q=pcall(decode,raw) end
    local id=ok and type(q)=="table" and q.requestId
    if type(id)~="string" or #id~=32 or not id:match("^[a-f0-9]+$") then
      publish("error.json",{time=os.time(),status="rejected",detail="JSON, Größe oder requestId ungültig"})
    elseif not R.file_exists(root.."results/"..id..".json") then
      if q.command=="read_midi" or q.command=="list_instruments" or in_list(VST_READ,q.command) then
        local valid,data=pcall(function()
          assert(q.protocol==1 and q.mode=="read" and q.session==session and q.projectId==project,"Ungültige Leseanfrage")
          assert(status=="idle" or status=="pending","Studio belegt")
          assert(type(q.expires)=="number" and q.expires>=os.time() and q.expires<=os.time()+60,"Auftrag abgelaufen")
          if q.command=="list_instruments" then return instruments.inventory(q) end
          if q.command=="list_plugins" then return vst.list_plugins(q) end
          if q.command=="list_parameters" then return vst.list_parameters(q) end
          if q.command=="snapshot_plugin" then return vst.snapshot_plugin(q) end
          if q.command=="diff_snapshots" then return vst.diff_snapshots(q) end
          if q.command=="list_presets" then return vst.list_presets(q) end
          if q.command=="resolve_rvps_bindings" then return {bindings=revolt.resolve_bindings(q.live)} end
          return midi.read(q)
        end)
        result(id,project,valid and "read" or "rejected",valid and data or tostring(data))
      elseif q.command=="analyze_mix" or q.command=="optimize_mix" or q.command=="propose_eq" or q.command=="optimize_eq" or q.command=="optimize_eq_selective" then
        local ok,err=pcall(function()
          assert(mix and q.protocol==1 and q.session==session and q.projectId==project and status=="idle","Mix nicht verfügbar, Sitzung geändert oder Studio belegt")
          assert(type(q.expires)=="number" and q.expires>=os.time() and q.expires<=os.time()+60,"Auftrag abgelaufen")
          mix.start(q,project)
        end)
        if not ok then result(id,project,"rejected",tostring(err)) end
      elseif q.command=="ensure_instrument" or q.command=="bind_instance" or q.command=="rebind_rvps" then
        local success,statusCode,info=pcall(function()
          assert(q.protocol==1 and q.session==session and q.projectId==project and status=="idle","Projekt oder Status geändert")
          assert(type(q.expires)=="number" and q.expires>=os.time() and q.expires<=os.time()+60,"Auftrag abgelaufen")
          return revolt.run(q,session)
        end)
        if success then result(id,project,statusCode,info,q.proposalId)
        else result(id,project,"rejected",tostring(statusCode)) end
      else
      local before=#workflow.records
      local accepted,why=pcall(accept,q,project,status)
      if accepted then sync(project)
      elseif #workflow.records>before then
        -- A failed save may have reached disk. Reconcile from the actual history.
        workflow.load()
        sync(project)
        if not published[id] then result(id,project,"rejected",tostring(why)) end
      else result(id,project,"rejected",tostring(why)) end
      end
    end
    assert(os.remove(path))
    nextState=0
  end
  local function tick(now,busy)
    local _,project=R.GetProjExtState(0,"CompositionStudio","WorkflowProjectIdV1")
    if not project or project=="" then return end
    local status=mix and mix.status() or workflow.history_error and "error" or busy and "busy"
      or workflow.pending and workflow.pending.state=="ready" and "pending" or "idle"
    if lastProject~=project then published={} end
    sync(project)
    if now>=nextState or lastProject~=project or lastStatus~=status then
      local rows=revolt.snapshot()
      local regions=arrangement.inventory(rows)
      publish("state.json",{protocol=1,session=session,projectId=project,time=os.time(),
        phase=11,bridgeVersion="11.0.0-test.3",
        vstCommands=VST_ALL,
        instrumentCommands={"list_instruments","propose_instrument_setup"},
        midiCommands={"read_midi","edit_midi","edit_cc"},
        mixCommands=mix and {"analyze_mix","optimize_mix","propose_eq","optimize_eq","optimize_eq_selective"},
        arrangementCommand="submit_arrangement",regions=regions,trackList=rows,status=status,
        tracks=R.CountTracks(0),bpm=R.Master_GetTempo(),command="submit_composition"})
      nextState,lastProject,lastStatus=now+2,project,status
    end
    receive(project,status)
  end
  return function(busy)
    if mix then mix.poll() end
    local now=R.time_precise()
    if now<nextPoll then return end
    nextPoll=now+0.5
    local ok,why=pcall(tick,now,busy)
    if not ok and why~=lastError then R.ShowConsoleMsg("Codex Bridge: "..tostring(why).."\n") end
    lastError=why
  end
end
