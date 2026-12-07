local vocal_sources = (function()
 local split = (function()
-- MIDI Voice Separation 0.1.1-dev. Read-only partition proposal.
local V={version="0.1.1-dev"}
local function finite(x)return type(x)=="number" and x==x and math.abs(x)<math.huge end
-- Single source track/channel; explicit voice count, high-to-low initial order.
-- Beam search retains alternative voice-leading paths, including crossings.
function V.split(notes,k)
 if type(k)~="number" or k%1~=0 or k<1 or k>4 then return nil,"voice count must be 1..4" end
 if #notes==0 then return nil,"empty source" end
 local sorted={}
 for i,n in ipairs(notes) do
  if not finite(n.start) or not finite(n.stop) or n.stop<=n.start or not finite(n.pitch) or n.pitch%1~=0 or n.pitch<0 or n.pitch>127 then return nil,"invalid note "..i end
  sorted[i]={index=i,n=n}
 end
 table.sort(sorted,function(a,b) if a.n.start~=b.n.start then return a.n.start<b.n.start end;if a.n.pitch~=b.n.pitch then return a.n.pitch>b.n.pitch end;return a.index<b.index end)
 local beam={{cost=0,last={},path=nil,serial=0}}
 local serial=0
 for _,row in ipairs(sorted) do
  local n=row.n;local nexts={}
  for _,s in ipairs(beam) do
   for v=1,k do
    local prev=s.last[v]
    if not prev or prev.stop<=n.start then
     local cost=s.cost
     if prev then cost=cost+math.abs(n.pitch-prev.pitch)+math.min((n.start-prev.stop)*0.4,4)
     else cost=cost+3+v*0.01 end
     for w=1,k do
      local other=s.last[w]
      if w~=v and other and other.stop>n.start then
       if (v<w and n.pitch<other.pitch) or (v>w and n.pitch>other.pitch) then cost=cost+4 end
      end
     end
     local last={};for w=1,k do last[w]=s.last[w] end;last[v]=n
     serial=serial+1
     nexts[#nexts+1]={cost=cost,last=last,path={prev=s.path,index=row.index,voice=v},serial=serial}
    end
   end
  end
  if #nexts==0 then return nil,"overlap exceeds voice count near note "..row.index,row.index end
  table.sort(nexts,function(a,b)if a.cost~=b.cost then return a.cost<b.cost end;return a.serial<b.serial end)
  beam={};for i=1,math.min(64,#nexts) do beam[i]=nexts[i] end
 end
 local best=beam[1];local voices={};for v=1,k do voices[v]={} end
 local path=best.path
 while path do local v=voices[path.voice];v[#v+1]=path.index;path=path.prev end
 for _,v in ipairs(voices) do table.sort(v,function(a,b)return notes[a].start<notes[b].start end) end
 return {voices=voices,cost=best.cost,requires_review=true}
end
-- Explicit opt-in for over-capacity exact-unison events. Keep all source IDs.
-- Never silently discard an event or change its timing.
function V.split_with_unisons(notes,k)
 local result,err,conflict=V.split(notes,k)
 if result then result.excess_unisons={};return result end
 if not err:match("^overlap exceeds") then return nil,err end
 local order={}
 for i=1,#notes do order[i]=i end
 table.sort(order,function(i,j)
  local a,b=notes[i],notes[j]
  if a.start~=b.start then return a.start<b.start end
  if a.pitch~=b.pitch then return a.pitch>b.pitch end
  if a.stop~=b.stop then return a.stop<b.stop end
  return i<j
 end)
 local kept,ids,extra,active={},{},{},{}
 for _,i in ipairs(order) do
  local n=notes[i];local live={};local duplicate
  for _,j in ipairs(active) do
   local a=notes[j]
   if a.stop>n.start then
    live[#live+1]=j
    if a.start==n.start and a.stop==n.stop and a.pitch==n.pitch then duplicate=j end
   end
  end
  active=live
  if #active>=k and duplicate then
   extra[#extra+1]={index=i,matching_index=duplicate}
  else
   kept[#kept+1]=n;ids[#ids+1]=i;active[#active+1]=i
  end
 end
 if #extra==0 then return nil,err,conflict end
 result,err,conflict=V.split(kept,k)
 if not result then return nil,err,ids[conflict] end
 for _,voice in ipairs(result.voices) do
  for i,j in ipairs(voice) do voice[i]=ids[j] end
 end
 result.excess_unisons=extra
 return result
end
return V
 end)()
 local sources = {}

 function sources.capture(items)
  local groups, by_id = {}, {}
  for _, item in ipairs(items) do
   for _, note in ipairs(item.notes) do
    local id = item.track_guid .. ":" .. note.channel
    local stop = note.start_qn + note.duration_qn
    if note.start_qn >= item.start_qn-1e-8 and stop <= item.end_qn+1e-8 then
     if not by_id[id] then
      local group = {name=item.track_name.." · MIDI "..(note.channel+1), notes={}}
      by_id[id] = group
      groups[#groups+1] = group
     end
     local group = by_id[id]
     local beat, bar = reaper.TimeMap2_timeToBeats(0,reaper.TimeMap2_QNToTime(0,note.start_qn))
     group.notes[#group.notes+1] = {
      start=note.start_qn,stop=stop,bar=bar+1,beat=beat+1,pitch=note.pitch,
      velocity=note.velocity,channel=note.channel
     }
    end
   end
  end
  return groups
 end

 function sources.split(group,count)
  local result,err,index = split.split_with_unisons(group.notes,count)
  if not result then
   local note=index and group.notes[index]
   if note then
    return nil,("Mehr als %d überlappende Noten in Takt %d, Zählzeit %.2f (MIDI-Ton %d)."):format(
     count,note.bar,note.beat,note.pitch)
   end
   return nil,err
  end
  local voices = {}
  for index, ids in ipairs(result.voices) do
   if #ids>0 then
    local voice = {name=group.name.." · Stimme "..index,notes={}}
    for _, id in ipairs(ids) do voice.notes[#voice.notes+1]=group.notes[id] end
    voices[#voices+1]=voice
   end
  end
  return voices,#result.excess_unisons
 end
 return sources
end)()
