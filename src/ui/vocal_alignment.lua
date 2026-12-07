local vocal_view = (function()
 local view = {open=false,version="0.1.10-dev"}
 local project, group, chosen
 local groups, voices = {}, {}
 local status, count = "", 1

 local function capture()
  project = reaper.EnumProjects(-1,"")
  local items = selected_items(true,"items")
  local tracks = selected_tracks()
  if #tracks>0 then items=track_context_items(tracks) end
  groups = vocal_sources.capture(items)
  group, chosen, voices = 1, 1, {}
  status = #groups>0 and "" or "Keine vollständigen MIDI-Noten in der Auswahl."
 end

 local function report(voice,field)
  return function(result,err)
   local detail = type(err)=="table" and err[1] and err[1].message or err
   status = result and "" or tostring(detail or "Keine Zuordnung erhalten.")
   if result then voice[field]=result; voice.edits=nil end
  end
 end

 function view.draw()
  local current = reaper.EnumProjects(-1,"")
  if current~=project then
   groups, voices, chosen, project = {}, {}, 1, current
   status = "MIDI-Spuren oder MIDI-Items in REAPER auswählen."
  end
  if reaper.ImGui_Button(ctx,"REAPER-Auswahl einlesen") and not busy then capture() end
  if #groups>0 then
   for i, entry in ipairs(groups) do
    if reaper.ImGui_RadioButton(ctx,entry.name.."##vsource"..i,group==i) and not busy and group~=i then
     group, chosen, voices = i, 1, entry.voices or {}
    end
   end
   local changed, value = reaper.ImGui_InputInt(ctx,"Stimmen pro MIDI-Kanal",count)
   if changed and not busy then count=math.max(1,math.min(4,value)) end
   if reaper.ImGui_Button(ctx,"Stimmen auftrennen") and not busy then
    local result, extra = vocal_sources.split(groups[group],count)
    if result then
     groups[group].voices = result
     voices, chosen = result, 1
     status = extra>0 and ("Zusätzliche Unisono-Ereignisse: "..extra) or ""
    else status=tostring(extra) end
   end
  end
  for i, voice in ipairs(voices) do
   if reaper.ImGui_RadioButton(ctx,voice.name.." · "..#voice.notes.." Noten##vvoice"..i,chosen==i) then chosen=i end
  end
  local voice = voices[chosen]
  if voice then
   reaper.ImGui_TextWrapped(ctx,"Vollständiger Liedtext in Gesangsreihenfolge")
   local changed,text = reaper.ImGui_InputTextMultiline(ctx,"##vlyrics"..chosen,voice.text or "",-1,96)
   if reaper.ImGui_IsItemActive(ctx) and reaper.ImGui_SetNextFrameWantCaptureKeyboard then
    reaper.ImGui_SetNextFrameWantCaptureKeyboard(ctx,true)
   end
   if changed and not busy then voice.text,voice.prepared,voice.result=text,nil,nil end
   if reaper.ImGui_Button(ctx,"Text und Phrasen analysieren") and not busy then
    local ok,err=vocal_alignment.start(voice.notes,voice.text or "","auto",report(voice,"prepared"))
    if ok then voice.prepared,voice.result=nil,nil else status=err end
   end
   if voice.prepared then
    for i, anchor in ipairs(voice.prepared.anchors) do
     local first,last=voice.notes[anchor.first_note],voice.notes[anchor.last_note]
     local text={}
     for n=anchor.first_syllable,anchor.last_syllable do text[#text+1]=voice.prepared.request.syllables[n].text end
     reaper.ImGui_TextWrapped(ctx,("Phrase %d · Takt %d–%d · %s%s"):format(i,first.bar,last.bar,table.concat(text," "),anchor.uncertain and " · prüfen" or ""))
    end
    if reaper.ImGui_Button(ctx,"Phrasen bestätigen und Silben zuordnen") and not busy then
     local ok,err=vocal_alignment.confirm(voice.prepared,report(voice,"result"))
     if not ok then status=err end
    end
   end
   if voice.result then
    for i, anchor in ipairs(voice.prepared.anchors) do
     local cells={}
     for n=anchor.first_note,anchor.last_note do
      local a=voice.result.candidate[i][n]
      cells[#cells+1]=n.." "..(a.kind=="melisma" and "+" or voice.prepared.request.syllables[a.syllable].text)
     end
     local review=voice.result.review[i]
     reaper.ImGui_TextWrapped(ctx,table.concat(cells,"   "))
     if review.uncertain then reaper.ImGui_TextWrapped(ctx,"Prüfen · "..review.reason) end
     voice.edits=voice.edits or {}
     local id=chosen.."_"..i
     local changed,value=reaper.ImGui_InputText(ctx,"Silbeneinsätze (Notennummern)##"..id,voice.edits[i] or "")
     if changed then voice.edits[i]=value end
     if reaper.ImGui_Button(ctx,"Phrase korrigieren##"..id) and not busy then
      local corrected,err=vocal_alignment.correct(voice.prepared,voice.result,i,voice.edits[i] or "")
      if corrected then
       voice.result.candidate=corrected
       voice.result.review[i]={uncertain=false,reason=""}
       voice.edits[i]=nil
       status=""
      else status=type(err)=="string" and err or "Die Zuordnung wäre ungültig." end
     end
    end
   end
  end
  local exportVoices={}
  for _, entry in ipairs(groups) do
   for _, line in ipairs(entry.voices or {}) do
    if line.result then exportVoices[#exportVoices+1]=line end
   end
  end
  if #exportVoices>0 and reaper.ImGui_Button(ctx,"MIDI mit Liedtext speichern …") and not busy then
   local timing,err=vocal_export.timing()
   local bytes
   if timing then bytes,err=vocal_export.encode(exportVoices,timing) end
   if bytes then
    status=""
    begin_save_panel("vocal_midi","MIDI mit Liedtext speichern","Vocal Alignment.mid","mid",bytes)
   else status=type(err)=="string" and err or "Die Zuordnung ist für den Export ungültig." end
  end
  if update_status~="" then reaper.ImGui_TextWrapped(ctx,update_status) end
  if busy then reaper.ImGui_TextWrapped(ctx,"KI arbeitet …") end
  if status~="" then reaper.ImGui_TextWrapped(ctx,status) end
  reaper.ImGui_TextWrapped(ctx,"Auftrag: "..costs.amount(costs.order))
 end
 return view
end)()
