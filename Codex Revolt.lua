-- Only items from applied Codex proposals qualify. No targeting by track number.
return function(R,W,decode,programForName)
  local NS="CompositionStudio"
  local function get(k)
    local _,v=R.GetProjExtState(0,NS,k)
    return v or ""
  end
  local sources=setmetatable({},{__mode="k"})
  local function snapshot()
    local rows,refs,seen={},{},{}
    local last=get("LastMadeGUIDs")
    local known={}
    local project=get("WorkflowProjectIdV1")
    for _,r in ipairs(W.records) do
      if r.stage~="arrangement" and r.stage~="midi_edit" and r.stage~="instrument_setup" and r.codexId and r.state=="applied" and r.codexProject==project then
        local tracks=sources[r]
        if not tracks then
          tracks={}
          for i,t in ipairs(decode(r.payload).tracks) do
            tracks[i]={name=t.name,count=#t.notes,channel=t.channel,program=programForName(t.name or "",t.program)}
          end
          sources[r]=tracks
        end
        local ids=r.codexItems or {}
        if not r.codexItems then
          ids={}
          for id in last:gmatch("[^\r\n]+") do ids[#ids+1]=id end
        end
        if #ids==#tracks then
          for i,id in ipairs(ids) do known[id]={track=tracks[i],proposal=r.id} end
        end
      end
    end
    for i=0,R.CountTracks(0)-1 do
      local t=R.GetTrack(0,i)
      local _,name=R.GetTrackName(t,"")
      local tg=R.GetTrackGUID(t)
      local row={name=name,trackGuid=tg,number=i+1,fxCount=R.TrackFX_GetCount(t),eligible=false}
      rows[#rows+1]=row
      local item=R.CountTrackMediaItems(t)>0 and R.GetTrackMediaItem(t,0)
      local take=item and R.GetActiveTake(item)
      if take and R.TakeIsMIDI(take) then
        local _,id=R.GetSetMediaItemInfo_String(item,"GUID","",false)
        local _,n=R.MIDI_CountEvts(take)
        row.itemGuid,row.notes=id,n
        local source=known[id]
        local mapping=get("RVPS1:"..tg)
        local m=mapping~="" and decode(mapping) or nil
        local bound=m and m.trackGuid==tg and m.itemGuid==id
        if bound or (source and name==source.track.name and R.GetTakeName(take)==name and n==source.track.count) then
          row.proposalId=bound and m.proposalId or source.proposal
          row.eligible=R.CountTrackMediaItems(t)==1 and R.CountTakes(item)==1 and row.fxCount==0 and not m
          if bound then
            for j=0,row.fxCount-1 do
              if R.TrackFX_GetFXGUID(t,j)==m.fxGuid then
                row.fxGuid=m.fxGuid
                row.instance=m.instance
                row.instanceId=m.instanceId
                row.binding=m.instance and "stored" or "awaiting_mcp"
                row.bindingSession=m.session
              end
            end
          end
          refs[tg]={t=t,take=take,row=row,m=m,source=source}
        end
      end
      if seen[tg] then refs[tg]=nil end
      seen[tg]=true
    end
    return rows,refs
  end
  local function store(m)
    local key="RVPS1:"..m.trackGuid
    local raw=W.encode(m)
    R.SetProjExtState(0,NS,key,raw)
    assert(get(key)==raw,"Zuordnung nicht gespeichert")
  end
  local function ids(list)
    assert(type(list)=="table","MCP-Inventar fehlt")
    local set={}
    for _,id in ipairs(list) do
      assert(type(id)=="string" and #id>0 and not set[id],"MCP-ID ungültig oder doppelt")
      set[id]=true
    end
    return set
  end
  local function run(q,session)
    local rows,refs=snapshot()
    local a=assert(refs[q.trackGuid],"Spur fehlt oder ist nicht eindeutig")
    local row=a.row
    assert(row.itemGuid==q.itemGuid and row.proposalId==q.proposalId,"Quelle geändert")
    assert(R.GetPlayState()==0,"Transport zuerst stoppen")
    local m=a.m
    if q.command=="ensure_instrument" then
      assert(row.eligible and not m,"Spur enthält bereits FX oder weitere Items")
      local before=ids(q.before)
      for _,other in ipairs(rows) do
        assert(other.binding~="awaiting_mcp","Zuerst offene Instanz zuordnen")
        assert(not other.instanceId or before[other.instanceId],"Bekannte Instanz fehlt")
      end
      -- Only mute the three original bank/program events on the generated take.
      local _,_,cc=R.MIDI_CountEvts(a.take)
      assert(cc==3,"Geänderte Controllerdaten")
      local channel=a.source.track.channel
      local found={}
      for i=0,2 do
        local ok,_,muted,pos,msg,ch,x,y=R.MIDI_GetCC(a.take,i)
        local k=msg==192 and x==a.source.track.program and "pc" or
          msg==176 and (x==0 or x==32) and y==0 and tostring(x)
        assert(ok and not muted and math.abs(pos)<1 and ch==channel and k and not found[k],"GM-Initialisierung verändert")
        found[k]=true
      end
      R.Undo_BeginBlock2(0)
      local fx,muted=nil,0
      local ok,err=pcall(function()
        fx=R.TrackFX_AddByName(a.t,"VST3i: Revolt Patchable Synth (Warsaw Wave)",false,-1)
        assert(fx==0,"Revolt VST3i nicht geladen")
        local _,ident=R.TrackFX_GetNamedConfigParm(a.t,fx,"fx_ident")
        assert(ident and ident:lower():find("revoltpatchablesynth.vst3",1,true)
          and R.TrackFX_GetInstrument(a.t)==fx,"Falsches Instrument")
        local guid=assert(R.TrackFX_GetFXGUID(a.t,fx))
        assert(guid~="","FX-GUID fehlt")
        for i=0,2 do
          assert(R.MIDI_SetCC(a.take,i,nil,true,nil,nil,nil,nil,nil,true))
          muted=i+1
        end
        m={trackGuid=row.trackGuid,itemGuid=row.itemGuid,proposalId=row.proposalId,
          fxGuid=guid,before=q.before,session=session}
        store(m)
      end)
      if not ok then
        for i=0,muted-1 do R.MIDI_SetCC(a.take,i,nil,false,nil,nil,nil,nil,nil,true) end
        if fx and fx>=0 then R.TrackFX_Delete(a.t,fx) end
      end
      R.Undo_EndBlock2(0,"Composition Studio – Revolt · "..row.name,-1)
      R.UpdateArrange()
      assert(ok,err)
      return "awaiting_mcp",m
    end
    assert(m and m.session==session and row.fxGuid and row.fxGuid==q.fxGuid and not m.instance,"FX fehlt oder schon gebunden")
    local before,after=ids(m.before),ids(q.after)
    for id in pairs(before) do assert(after[id],"MCP-Instanz verschwunden") end
    local new
    for id in pairs(after) do if not before[id] then assert(not new,"Mehrere neue Instanzen");new=id end end
    assert(new and new==q.instanceId and type(q.instance)=="string" and q.instance:match("%S"),"Keine eindeutige neue Instanz")
    for _,other in ipairs(rows) do
      assert(other.instance~=q.instance and other.instanceId~=new,"MCP-Instanz bereits vergeben")
    end
    m.instance,m.instanceId,m.before,m.session=q.instance,new,nil,session
    store(m)
    return "bound",m
  end
  return {snapshot=snapshot,run=run}
end
