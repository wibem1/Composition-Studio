-- Indexed source notes and Control Changes. Only apply() writes, after the Studio workflow guard.
return function(R,W,decode)
 local M={}
 local function number(x,a,b,integer)
  assert(type(x)=="number" and x>=a and x<=b and (not integer or x%1==0),"Ungültiger MIDI-Wert")
  return x
 end
 local function list(t,limit)
  assert(type(t)=="table" and #t>0 and #t<=limit,"Ungültige Anzahl von MIDI-Zielen oder Änderungen")
  for k in pairs(t) do number(k,1,#t,true) end
 end
 local function locate(t)
  local item
  for i=0,R.CountTracks(0)-1 do
   local track=R.GetTrack(0,i)
   if R.GetTrackGUID(track)==t.trackGuid then
    for j=0,R.CountTrackMediaItems(track)-1 do
     local current=R.GetTrackMediaItem(track,j)
     local ok,id=R.GetSetMediaItemInfo_String(current,"GUID","",false)
     if ok and id==t.itemGuid then assert(not item,"Mehrdeutige Item-ID");item=current end
    end
   end
  end
  assert(item,"MIDI-Item fehlt auf der Zielspur")
  local take=R.GetActiveTake(item)
  assert(take and R.TakeIsMIDI(take),"Aktiver MIDI-Take fehlt")
  local ok,guid=R.GetSetMediaItemTakeInfo_String(take,"GUID","",false)
  assert(ok and guid~="","Take-ID fehlt")
  local valid,hash=R.MIDI_GetHash(take,false)
  assert(valid and hash~="","MIDI-Stand nicht lesbar")
  local a=R.GetMediaItemInfo_Value(item,"D_POSITION")
  local b=a+R.GetMediaItemInfo_Value(item,"D_LENGTH")
  local start,finish=R.TimeMap2_timeToQN(0,a),R.TimeMap2_timeToQN(0,b)
  local lo,hi=R.MIDI_GetPPQPosFromProjQN(take,start),R.MIDI_GetPPQPosFromProjQN(take,finish)
  local rev=("%s:%s:%.17g:%.17g:%.17g:%.17g"):format(guid,hash,start,finish,lo,hi)
  local _,n,cc,txt=R.MIDI_CountEvts(take)
  local info={trackGuid=t.trackGuid,itemGuid=t.itemGuid,takeGuid=guid,revision=rev,name=R.GetTakeName(take),
    startQN=start,endQN=finish,noteCount=n,controllerCount=cc,textSysexCount=txt}
  return {take=take,item=item,info=info,lo=lo,hi=hi}
 end
 local function note(take,i)
  local ok,sel,mut,a,b,ch,p,v=R.MIDI_GetNote(take,i)
  assert(ok,"Note nicht lesbar")
  local start=R.MIDI_GetProjQNFromPPQPos(take,a)
  return {index=i,selected=sel,muted=mut,startQN=start,durationQN=R.MIDI_GetProjQNFromPPQPos(take,b)-start,
    channel=ch,pitch=p,velocity=v},a,b
 end
 function M.read(q)
  local x=locate(q)
  local data=x.info
  local offset=number(q.offset or 0,0,10000000,true)
  local limit=number(q.limit or 128,1,512,true)
  assert(not q.revision or data.revision==q.revision,"MIDI-Stand geändert – neu einlesen")
  data.offset=offset;data.notes={};data.controllers={}
  for i=offset,math.min(data.noteCount,offset+limit)-1 do
   data.notes[#data.notes+1]=note(x.take,i)
  end
  for i=offset,math.min(data.controllerCount,offset+limit)-1 do
   local ok,sel,mut,pos,msg,ch,a,b=R.MIDI_GetCC(x.take,i)
   assert(ok,"Controller nicht lesbar")
   table.insert(data.controllers,{index=i,selected=sel,muted=mut,atQN=R.MIDI_GetProjQNFromPPQPos(x.take,pos),
     status=msg,channel=ch,data1=a,data2=b})
  end
  if offset+limit<math.max(data.controllerCount,data.noteCount) then data.nextOffset=offset+limit end
  return data
 end
 local function pools()
  local seen={}
  for i=0,R.CountMediaItems(0)-1 do
   local it=R.GetMediaItem(0,i)
   local ok,chunk=R.GetItemStateChunk(it,"",false)
   assert(ok,"MIDI-Pool nicht prüfbar")
   for id in chunk:gmatch("POOLEDEVTS%s+({[^}]+})") do seen[id]=(seen[id] or 0)+1 end
  end
  return seen
 end
 local function writable(x,seen)
  assert(R.CountTakes(x.item)==1 and R.GetMediaItemInfo_Value(x.item,"C_LOCK")==0,"Gesperrtes Item oder mehrere Takes")
  local ok,chunk=R.GetItemStateChunk(x.item,"",false)
  local pool=ok and chunk:match("POOLEDEVTS%s+({[^}]+})")
  assert(pool and seen[pool]==1,"Nur eigenständige, eingebettete MIDI-Quellen bearbeitbar")
  assert(math.abs(x.lo)<.0001 and R.GetMediaItemTakeInfo_Value(x.take,"D_PLAYRATE")==1,
    "Versetzte oder gestreckte Quelle")
  local length,unit=R.GetMediaSourceLength(R.GetMediaItemTake_Source(x.take))
  assert(unit and math.abs(x.hi-R.MIDI_GetPPQPosFromProjQN(x.take,x.info.startQN+length))<=.50001,
    "Gekürzte oder wiederholte MIDI-Quelle")
 end
 -- Preserve event payloads, flags, release velocities, CC shapes and the source end.
 local function events(raw,ccEdit)
  local all,open,notes={}, {}, {}
  local pos,ppq=1,0
  while pos<=#raw do
   local delta,flags,msg
   delta,flags,msg,pos=string.unpack("i4Bs4",raw,pos)
   assert(delta>=0,"Unsortierte MIDI-Quelle")
   ppq=ppq+delta
   local e={pos=ppq,flags=flags,msg=msg,order=#all+1}
   all[#all+1]=e
   local status,pitch,vel=msg:byte(1,3)
   if status and status>=128 and status<160 then
    assert(#msg==3,"Ungültiges Notenereignis")
    local key=(status%16)*128+pitch
    if status>=144 and vel~=0 then
     assert(not open[key],"Überlappende Noten gleicher Tonhöhe und gleichen Kanals")
     open[key]={on=e}
     notes[ppq..":"..key]=open[key]
    else
     assert(open[key],"Ungepaartes Notenende")
     open[key].off=e;open[key]=nil
    end
   elseif msg:sub(1,2)=="\255\015" then
    local parent=all[#all-1]
    assert(ccEdit and msg:sub(1,7)=="\255\015CCBZ " and parent and parent.pos==ppq
      and (parent.msg:byte(1) or 0)>=160 and parent.msg:byte(1)<240,
      "Notationsdaten oder nicht zuordenbare Kurvendaten")
    parent.shape=e
   end
  end
  assert(not next(open) and #all>0,"Unvollständige MIDI-Quelle")
  return all,notes,ppq
 end
 local function fmt(n)
  return ("QN %.6g +%.6g · Ton %d · Vel %d · Kanal %d%s"):format(n.startQN,n.durationQN,n.pitch,n.velocity,n.channel+1,n.muted and " · stumm" or "")
 end
 local function editCC(x,changes,lines,all,tail)
  -- REAPER's CC indices include other channel messages. Resolve each
  -- requested index against the original stream before changing any bytes.
  local slots,used,occupied={}, {}, {}
  local function key(pos,ch,cc) return ("%.0f:%d:%d"):format(pos,ch,cc) end
  for i,e in ipairs(all) do
   local status,cc=e.msg:byte(1,2)
   if status and status>=176 and status<=191 and cc and cc<120 then
    local k=key(e.pos,status-176,cc)
    occupied[k]=(occupied[k] or 0)+1
    slots[k]=e
   end
  end
  local function describe(n)
   return ("QN %.10g · CC %d · Wert %d · Kanal %d%s"):format(n.atQN,n.controller,n.value,n.channel+1,n.muted and " · stumm" or "")
  end
  local count=x.info.controllerCount
  local pending={}
  for _,op in ipairs(changes) do
   local old,e
   if op.op=="insert" then
    assert(op.index==nil,"Einfügen ohne Index")
    e={order=#all+1,flags=0,priority=-1}
    all[#all+1]=e
    count=count+1
   else
    assert(op.op=="update" or op.op=="delete","Unbekannte CC-Operation")
    local i=number(op.index,0,x.info.controllerCount-1,true)
    assert(not used[i],"Doppelter Controllerindex");used[i]=true
    local ok,sel,mut,pos,msg,ch,cc,v=R.MIDI_GetCC(x.take,i)
    assert(ok and msg==176 and cc<120,"Nur Control Change 0–119 bearbeitbar")
    local k=key(pos,ch,cc)
    e=slots[k]
    assert(e and occupied[k]==1 and e.msg==string.char(176+ch,cc,v)
     and (e.flags&2~=0)==mut and (e.flags&1~=0)==sel,"Controller nicht eindeutig zuordenbar")
    occupied[k]=0
    old={atQN=R.MIDI_GetProjQNFromPPQPos(x.take,pos),controller=cc,value=v,channel=ch,muted=mut}
   end
   if op.op=="delete" then
    for k in pairs(op) do assert(k=="index" or k=="op","Löschen nur per Index") end
    e.delete=true
    if e.shape then e.shape.delete=true end
    count=count-1
    lines[#lines+1]=("Löschen #%d · "):format(op.index)..describe(old)
   else
    local function field(k)
     if op[k]~=nil then return op[k] end
     if old then return old[k] end
    end
    local n={atQN=number(field("atQN"),0,1000000),channel=number(field("channel"),0,15,true),
     controller=number(field("controller"),0,119,true),value=number(field("value"),0,127,true),muted=field("muted")}
    if n.muted==nil then n.muted=false end
    assert(type(n.muted)=="boolean","Ungültige Stummschaltung")
    local pos=math.floor(R.MIDI_GetPPQPosFromProjQN(x.take,n.atQN)+.5)
    assert(pos>=0 and pos<tail,"Controller außerhalb des Items")
    n.atQN=R.MIDI_GetProjQNFromPPQPos(x.take,pos)
    local msg=string.char(176+n.channel,n.controller,n.value)
    assert(not old or pos~=e.pos or msg~=e.msg or n.muted~=old.muted,"Unveränderter Controller")
    if pos~=e.pos then
     e.priority=-1
     if e.shape then e.shape.pos=pos;e.shape.priority=-1 end
    end
    e.pos=pos;e.msg=msg;e.flags=(e.flags & (~2)) | (n.muted and 2 or 0)
    pending[#pending+1]=key(pos,n.channel,n.controller)
    lines[#lines+1]=(old and ("#%d · %s → "):format(op.index,describe(old)) or "Einfügen · ")..describe(n)
   end
  end
  for _,k in ipairs(pending) do
   assert((occupied[k] or 0)==0,"Gleicher Controller auf demselben Kanal und Tick")
   occupied[k]=1
  end
  x.controllerCount=count
  return x.info.noteCount
 end
 local function editNotes(x,changes,lines,all,tail,byKey)
  local original,used,lanes={},{},{}
  for i=0,x.info.noteCount-1 do
   local n,a,b=note(x.take,i)
   local pair=byKey[("%.0f:%d"):format(a,n.channel*128+n.pitch)]
   assert(pair and pair.off.pos==b and pair.on.msg:byte(3)==n.velocity,"Notenzuordnung nicht eindeutig")
   original[i]={n=n,pair=pair}
  end
  local function occupy(n,a,b)
   local key=n.channel*128+n.pitch
   lanes[key]=lanes[key] or {}
   table.insert(lanes[key],{a,b})
  end
  local function tick(q) return math.floor(R.MIDI_GetPPQPosFromProjQN(x.take,q)+.5) end
  local function update(e,t,n,on)
   local prior=e.msg and e.msg:sub(1,2)
   local velocity=on and n.velocity or e.msg:byte(3)
   local status=on and 144 or (e.msg:byte(1)&240)
   e.msg=string.char(status+n.channel,n.pitch,velocity)
   e.flags=(e.flags & (~2)) | (n.muted and 2 or 0)
   if e.pos~=t or e.msg:sub(1,2)~=prior then e.priority=on and 1 or -1 end
   e.pos=t
  end
  local count=x.info.noteCount
  for _,op in ipairs(changes) do
   local add=op.op=="insert"
   assert(add or op.op=="update" or op.op=="delete","Unbekannte Notenoperation")
   local old,pair
   if add then
    assert(op.index==nil,"Neue Note darf keinen Index haben")
    pair={on={flags=0,order=#all+1},off={flags=0,order=#all+2,msg=string.char(128,0,0)}}
    table.insert(all,pair.on);table.insert(all,pair.off);count=count+1
   else
    local i=number(op.index,0,x.info.noteCount-1,true)
    assert(not used[i],"Notenindex doppelt");used[i]=true
    old,pair=original[i].n,original[i].pair
   end
   if op.op=="delete" then
    pair.on.delete=true;pair.off.delete=true;count=count-1
    lines[#lines+1]=("Löschen #%d · "):format(op.index)..fmt(old)
   else
    local function field(key)
     if op[key]~=nil then return op[key] end
     if old then return old[key] end
    end
    local n={pitch=number(field("pitch"),0,127,true),velocity=number(field("velocity"),1,127,true),
     channel=number(field("channel") or 0,0,15,true),startQN=number(field("startQN"),0,1000000),
     durationQN=number(field("durationQN"),1e-10,1000000),muted=field("muted")}
    if n.muted==nil then n.muted=false end
    assert(type(n.muted)=="boolean","Ungültige Stummschaltung")
    local a,b=tick(n.startQN),tick(n.startQN+n.durationQN)
    assert(a>=0 and b>a and b<=tail,"Note außerhalb des Items oder kürzer als ein Tick")
    if old then
     assert(a~=pair.on.pos or b~=pair.off.pos or n.pitch~=old.pitch or n.channel~=old.channel
      or n.velocity~=old.velocity or n.muted~=old.muted,"Unveränderte Note")
    end
    occupy(n,a,b)
    update(pair.on,a,n,true);update(pair.off,b,n,false)
    lines[#lines+1]=(add and "Einfügen · " or ("#%d · %s → "):format(op.index,fmt(old)))..fmt(n)
   end
  end
  for i,v in pairs(original) do
   if not used[i] then occupy(v.n,v.pair.on.pos,v.pair.off.pos) end
  end
  for _,lane in pairs(lanes) do
   table.sort(lane,function(a,b)return a[1]<b[1]end)
   for i=2,#lane do assert(lane[i][1]>=lane[i-1][2],"Notenkollision auf demselben Kanal") end
  end
  return count
 end
 local function build(x,changes,lines,cc)
  local ok,raw=R.MIDI_GetAllEvts(x.take)
  assert(ok,"MIDI-Daten nicht lesbar")
  local all,byKey,tail=events(raw,cc)
  assert(math.abs(x.hi-tail)<=.50001,"MIDI-Ende nicht eindeutig")
  local count=(cc and editCC or editNotes)(x,changes,lines,all,tail,byKey)
  -- Keep simultaneous events in their original order except where a moved
  -- note-off must precede a new attack. Keep the final source marker last.
  for _,e in ipairs(all) do
   if e.pos==tail and e.msg:byte(1)==176 and e.msg:byte(2)==123 then e.priority=2 end
  end
  table.sort(all,function(a,b)
   if a.pos~=b.pos then return a.pos<b.pos end
   if (a.priority or 0)~=(b.priority or 0) then return (a.priority or 0)<(b.priority or 0) end
   return a.order<b.order
  end)
  local out,prev={},0
  for _,e in ipairs(all) do
   if not e.delete then
    out[#out+1]=string.pack("i4Bs4",e.pos-prev,e.flags,e.msg)
    prev=e.pos
   end
  end
  assert(prev==tail,"Quelllänge würde verändert")
  x.before=raw;x.after=table.concat(out);x.count=count
 end
 function M.plan(data)
  list(data.targets,32)
  local jobs,lines,seen,used,total={},{},pools(),{},0
  for _,target in ipairs(data.targets) do
   list(target.changes,1024)
   total=total+#target.changes
   assert(total<=1024 and not used[target.itemGuid],"Zu viele Änderungen oder doppeltes Item")
   used[target.itemGuid]=true
   local x=locate(target)
   assert(x.info.revision==target.revision,"Quelle seit cs_read_midi verändert – neu einlesen")
   writable(x,seen)
   lines[#lines+1]=x.info.name.." · "..target.itemGuid
   build(x,target.changes,lines,data.cc)
   jobs[#jobs+1]=x
  end
  return jobs,("%d Änderungen in %d MIDI-Items · Indizes ab 0, Kanäle ab 1\n"):format(total,#jobs)..table.concat(lines,"\n")
 end
 function M.offer(q,project)
  local raw=W.encode({targets=q.targets,cc=q.command=="edit_cc"})
  local _,summary=M.plan(decode(raw))
  W.offer("midi_edit",raw,{request=summary,workflow_provider="codex",workflow_model="extern",
    codexId=q.requestId,codexProject=project,codexSummary=summary})
 end
 function M.apply(r)
  local _,project=R.GetProjExtState(0,"CompositionStudio","WorkflowProjectIdV1")
  assert(r.state=="ready" and r.codexProject==project and R.GetPlayState()==0,"Projekt prüfen und Wiedergabe stoppen")
  local jobs=M.plan(decode(r.payload))
  local result,attempted={},0
  R.Undo_BeginBlock2(0)
  local ok,err=xpcall(function()
   for i,x in ipairs(jobs) do
    attempted=i
    assert(R.MIDI_SetAllEvts(x.take,x.after),"MIDI-Schreibfehler")
    local valid,actual=R.MIDI_GetAllEvts(x.take)
    assert(valid and actual==x.after,"MIDI-Rücklesung abweichend")
    table.insert(result,{trackGuid=x.info.trackGuid,itemGuid=x.info.itemGuid,noteCount=x.count,controllerCount=x.controllerCount})
   end
  end,debug.traceback)
  local clean=true
  if not ok then
   for i=attempted,1,-1 do
    local x=jobs[i]
    local restored=pcall(function()
     assert(R.MIDI_SetAllEvts(x.take,x.before))
     local valid,actual=R.MIDI_GetAllEvts(x.take)
     assert(valid and actual==x.before)
    end)
    if not restored then clean=false end
   end
  end
  R.Undo_EndBlock2(0,ok and "Composition Studio – MIDI bearbeiten" or "Composition Studio – MIDI abgebrochen",-1)
  R.UpdateArrange()
  assert(clean,"Rücknahme unvollständig – betroffene MIDI-Items prüfen")
  assert(ok,err)
  r.midiResult=result
  return true
 end
 return M
end
