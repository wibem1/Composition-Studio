-- Composition Studio SynthV Performance bridge 0.1.0-dev
-- Synthesizer V Studio 2 Pro Lua script. Reads only the explicit plan on the clipboard.
function getClientInfo()
 return {name="Composition Studio – Vocal Performance",category="Composition Studio",
  author="Klangwerke",versionNumber=101,minEditorVersion=131329}
end
local allowed={pitchDelta={-50,50},vibratoEnv={0,2},loudness={-6,6},
 tension={-1,1},breathiness={-1,1},voicing={0,1},gender={-1,1}}
local function parse(text)
 local rows={}
 for line in (text.."\n"):gmatch("(.-)\n") do
  if line~="" then
   local f={} for field in (line.."|"):gmatch("(.-)|") do f[#f+1]=field end
   rows[#rows+1]=f
  end
 end
 if not rows[1] or rows[1][1]~="CSVA1" then return nil,"Clipboard does not contain a Composition Studio Vocal Performance plan." end
 local plan={notes={},durations={},curves={}}
 for _,r in ipairs(rows) do
  if r[1]=="N" then
   local id,at,pitch=tonumber(r[2]),tonumber(r[3]),tonumber(r[4])
   if not id or not at or not pitch or id%1~=0 or pitch%1~=0 then return nil,"Invalid note reference in plan." end
   plan.notes[id]={at=at,pitch=pitch}
  elseif r[1]=="D" then
   local id,dur=tonumber(r[2]),tonumber(r[3])
   if not id or not dur or id%1~=0 or dur<=0 then return nil,"Invalid duration in plan." end
   plan.durations[id]=dur
  elseif r[1]=="A" then
   local name,id,phase,value=r[2],tonumber(r[3]),tonumber(r[4]),tonumber(r[5])
   local bounds=allowed[name]
   if not bounds and name and name:match("^vocalMode_[%w_]+$") then bounds={0,150} end
   if not bounds or not id or id%1~=0 or not phase or phase<0 or phase>1
    or not value or value<bounds[1] or value>bounds[2] then return nil,"Unsupported or invalid parameter point: "..tostring(name) end
   plan.curves[#plan.curves+1]={name=name,id=id,phase=phase,value=value}
  end
 end
 if not next(plan.notes) then return nil,"No note references found in plan." end
 return plan
end
function main()
 local plan,err=parse(SV:getHostClipboard() or "")
 if not plan then SV:showMessageBox("Composition Studio",err); SV:finish(); return end
 local editor=SV:getMainEditor()
 local ref=editor and editor:getCurrentGroup()
 local group=ref and ref:getTarget()
 if not group or group:getNumNotes()~=#plan.notes then
  SV:showMessageBox("Composition Studio","Open the matching imported vocal group in the piano roll first. Its note count must match the plan.")
  SV:finish(); return
 end
 local count=group:getNumNotes()
 local firstAt=SV:blick2Quarter(group:getNote(0):getOnset())
 local expectedFirst=plan.notes[1].at
 for id=1,count do
  local note=group:getNote(id-1)
  local key=plan.notes[id]
  local at=SV:blick2Quarter(note:getOnset())
  if not key or note:getPitch()~=key.pitch or math.abs((at-firstAt)-(key.at-expectedFirst))>0.01 then
   SV:showMessageBox("Composition Studio","The open group does not match the plan: note "..id.." has a different pitch. Nothing was changed.")
   SV:finish(); return
  end
 end
 if not SV:showOkCancelBox("Composition Studio","Apply the checked vocal performance plan to the current Synthesizer V group? The note onsets and pitches stay fixed. Undo remains available.") then SV:finish(); return end
 local project=SV:getProject()
 if project and project.newUndoRecord then project:newUndoRecord() end
 local changed=0
 for id,duration in pairs(plan.durations) do
  local note=group:getNote(id-1)
  note:setDuration(SV:quarter2Blick(duration))
  changed=changed+1
 end
 local voice=ref:getVoice() or {}
 local modes=voice.vocalModeParams or {}
 local touched={}
 for _,point in ipairs(plan.curves) do
  local name=point.name
  if name:match("^vocalMode_") then
   local mode=name:sub(11)
   if modes[mode]~=nil then
    local param=group:getParameter(name)
    local note=group:getNote(point.id-1)
    param:add(note:getOnset()+note:getDuration()*point.phase,point.value)
    touched[name]=true
   end
  else
   local param=group:getParameter(name)
   local note=group:getNote(point.id-1)
   param:add(note:getOnset()+note:getDuration()*point.phase,point.value)
   touched[name]=true
  end
 end
 local names={} for name in pairs(touched) do names[#names+1]=name end
 table.sort(names)
 SV:showMessageBox("Composition Studio",("Applied %d duration edits and %d supported parameter curves%s. Unsupported voice-specific modes were skipped."):format(changed,#names,#names>0 and (": "..table.concat(names,", ")) or ""))
 SV:finish()
end
