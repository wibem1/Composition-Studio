-- Structure existing MIDI in place. Only the Studio approval path calls apply.
return function(R,W,decode)
  local A={}
  local epsilon=1e-7
  local function qn(t) return R.TimeMap2_timeToQN(0,t) end
  local function time(q) return R.TimeMap2_QNToTime(0,q) end
  local function guid(item)
    local ok,id=R.GetSetMediaItemInfo_String(item,"GUID","",false)
    assert(ok and id~="","Item-GUID fehlt")
    return id
  end
  local function bounds(item)
    local a=R.GetMediaItemInfo_Value(item,"D_POSITION")
    return qn(a),qn(a+R.GetMediaItemInfo_Value(item,"D_LENGTH"))
  end
  local function regions()
    local result={}
    local i=0
    while true do
      local ok,isRegion,a,b,name,id=R.EnumProjectMarkers3(0,i)
      if ok==0 then break end
      if isRegion then result[#result+1]={id=id,name=name,startQN=qn(a),endQN=qn(b)} end
      i=i+1
    end
    return result
  end
  function A.inventory(rows)
    for i,row in ipairs(rows) do
      local tr=R.GetTrack(0,i-1)
      row.midiItems={}
      for j=0,R.CountTrackMediaItems(tr)-1 do
        local item=R.GetTrackMediaItem(tr,j)
        local take=R.GetActiveTake(item)
        if take and R.TakeIsMIDI(take) then
          local a,b=bounds(item)
          local _,n=R.MIDI_CountEvts(take)
          table.insert(row.midiItems,{itemGuid=guid(item),name=R.GetTakeName(take),startQN=a,endQN=b,notes=n})
        end
      end
    end
    return regions()
  end
  local function array(a,max,label)
    assert(type(a)=="table" and #a>0 and #a<=max,label.." fehlt oder zu groß")
    for k in pairs(a) do assert(type(k)=="number" and k>=1 and k<=#a,label.." muss eine Liste sein") end
  end
  local function name(v)
    assert(type(v)=="string" and v:match("%S") and not v:find("%c") and #v<=120 and utf8.len(v),"Ungültiger Abschnittsname")
    return v
  end
  local function cuts(take,points)
    local _,n=R.MIDI_CountEvts(take)
    for i=0,n-1 do
      local ok,_,_,a,b=R.MIDI_GetNote(take,i)
      assert(ok,"MIDI-Note nicht lesbar")
      for _,point in ipairs(points) do
        assert(a>=point.ppq-.001 or b<=point.ppq+.001,
          "Gehaltene Note an Grenze "..point.section.name.." – Grenze verschieben")
      end
    end
  end
  function A.plan(data)
    local sections=data.sections
    array(sections,64,"Abschnitte")
    array(data.targets,128,"Ziele")
    local previous
    local labels={}
    for _,s in ipairs(sections) do
      name(s.name)
      assert(type(s.startQN)=="number" and type(s.endQN)=="number" and s.startQN>=0 and
        s.endQN<=1000000 and s.endQN-s.startQN>=1/64,"Ungültige Abschnittsgrenzen")
      assert(not previous or previous==s.startQN,"Abschnitte müssen lückenlos und sortiert sein")
      previous=s.endQN
      labels[#labels+1]=("%s [%g–%g QN]"):format(s.name,s.startQN,s.endQN)
    end
    local start,finish=sections[1].startQN,sections[#sections].endQN
    local existing=regions()
    for _,reg in ipairs(existing) do
      assert(reg.endQN<=start+epsilon or reg.startQN>=finish-epsilon,"Überlappende Region: "..reg.name)
    end
    local tracks,seen,jobs,names={},{},{},{}
    for i=0,R.CountTracks(0)-1 do
      local t=R.GetTrack(0,i)
      local id=R.GetTrackGUID(t)
      assert(not tracks[id],"Doppelte Spur-GUID")
      tracks[id]=t
    end
    local count=0
    for _,target in ipairs(data.targets) do
      local tr=assert(tracks[target.trackGuid],"Zielspur fehlt")
      assert(type(target.itemGuid)=="string" and not seen[target.itemGuid],"Item fehlt oder doppelt")
      seen[target.itemGuid]=true
      local item
      for j=0,R.CountTrackMediaItems(tr)-1 do
        local candidate=R.GetTrackMediaItem(tr,j)
        if guid(candidate)==target.itemGuid then assert(not item,"Mehrdeutige Item-GUID");item=candidate end
      end
      assert(item,"Item fehlt auf Zielspur")
      local take=R.GetActiveTake(item)
      assert(take and R.TakeIsMIDI(take) and R.CountTakes(item)==1,"Ein einzelner MIDI-Take erforderlich")
      assert(R.GetMediaItemInfo_Value(item,"C_LOCK")==0,"Gesperrtes Item")
      local a,b=bounds(item)
      assert(a>=start-epsilon and b<=finish+epsilon and b>a,"Abschnitte müssen das gesamte Item abdecken")
      local _,trackName=R.GetTrackName(tr,"")
      local job={item=item,trackGuid=target.trackGuid,source=target.itemGuid,name=trackName,points={}}
      for _,s in ipairs(sections) do
        if s.startQN<=a+epsilon then job.first=s
        elseif s.startQN<b-epsilon then
          job.points[#job.points+1]={section=s,ppq=R.MIDI_GetPPQPosFromProjTime(take,time(s.startQN))}
        end
      end
      if #job.points>0 then
        local endPPQ=R.MIDI_GetPPQPosFromProjTime(take,time(b))
        if R.GetMediaItemInfo_Value(item,"B_LOOPSRC")~=0 then
          -- Project time is continuous, MIDI source length is rounded to the nearest tick.
          local len,isQN=R.GetMediaSourceLength(R.GetMediaItemTake_Source(take))
          assert(isQN and len>0 and endPPQ<=R.MIDI_GetPPQPosFromProjQN(take,a+len)+.50001 and
            math.abs(R.GetMediaItemTakeInfo_Value(take,"D_STARTOFFS"))<epsilon,"Wiederholte MIDI-Quelle")
        end
        cuts(take,job.points)
      end
      count=count+1+#job.points
      assert(count<=512,"Zu viele Ziel-Items")
      jobs[#jobs+1]=job
      if not names[target.trackGuid] then labels[#labels+1]=trackName;names[target.trackGuid]=true end
    end
    return jobs,("%d MIDI-Items · %d Regionen · %s"):format(count,#sections,table.concat(labels," · "))
  end
  function A.offer(q,project)
    local raw=W.encode({sections=q.sections,targets=q.targets})
    local _,summary=A.plan(decode(raw))
    W.offer("arrangement",raw,{request=summary,workflow_provider="codex",workflow_model="extern",
      codexId=q.requestId,codexProject=project,codexSummary=summary})
  end
  function A.apply(r)
    local _,project=R.GetProjExtState(0,"CompositionStudio","WorkflowProjectIdV1")
    assert(r.state=="ready" and r.codexProject==project and R.GetPlayState()==0,"Projekt prüfen und Wiedergabe stoppen")
    local data=decode(r.payload)
    local jobs=A.plan(data)
    local out={items={},regions={}}
    local title="Composition Studio – Arrangement "..r.codexId:sub(1,8)
    local changed=false
    R.Undo_BeginBlock2(0)
    R.PreventUIRefresh(1)
    local ok,why=xpcall(function()
      for _,s in ipairs(data.sections) do
        local id=R.AddProjectMarker2(0,true,time(s.startQN),time(s.endQN),s.name,-1,0)
        assert(id and id>=0,"Region konnte nicht erstellt werden")
        changed=true
        table.insert(out.regions,{id=id,name=s.name,startQN=s.startQN,endQN=s.endQN})
      end
      for _,j in ipairs(jobs) do
        local function label(item,s)
          local take=assert(R.GetActiveTake(item))
          local title=s.name.." · "..j.name
          assert(R.GetSetMediaItemTakeInfo_String(take,"P_NAME",title,true),"Itemname nicht gesetzt")
          local a,b=bounds(item)
          table.insert(out.items,{trackGuid=j.trackGuid,sourceGuid=j.source,itemGuid=guid(item),name=title,startQN=a,endQN=b})
        end
        local left=j.item
        local section=j.first
        for _,pt in ipairs(j.points) do
          local right=assert(R.SplitMediaItem(left,time(pt.section.startQN)),"MIDI-Teilung fehlgeschlagen")
          label(left,section)
          left,section=right,pt.section
        end
        label(left,section)
        assert(guid(j.item)==j.source,"Quell-GUID verändert")
      end
    end,debug.traceback)
    R.PreventUIRefresh(-1)
    R.Undo_EndBlock2(0,title,-1)
    if not ok and changed then
      assert(R.Undo_CanUndo2(0)==title and R.Undo_DoUndo2(0)~=0,"Rücknahme prüfen: "..tostring(why))
    end
    R.UpdateArrange()
    assert(ok,why)
    -- Retain all pieces for export, including any untouched sibling tracks.
    local _,last=R.GetProjExtState(0,"CompositionStudio","LastMadeGUIDs")
    local ids,extra={},{}
    for _,m in ipairs(out.items) do
      if m.sourceGuid~=m.itemGuid then
        extra[m.sourceGuid]=extra[m.sourceGuid] or {}
        table.insert(extra[m.sourceGuid],m.itemGuid)
      end
    end
    for id in (last or ""):gmatch("[^\r\n]+") do
      ids[#ids+1]=id
      for _,piece in ipairs(extra[id] or {}) do ids[#ids+1]=piece end
    end
    if #ids>0 then R.SetProjExtState(0,"CompositionStudio","LastMadeGUIDs",table.concat(ids,"\n")) end
    r.arrangementResult=out
    return true
  end
  return A
end
