local vocal_view = (function()
 local view = {open=false,version="0.1.16-dev"}
 local project, group, chosen
 local groups, voices = {}, {}
 local status, count = "", 1
 local sourceLabel = ""
 local lyricsHeight, dragY, dragHeight = 96, nil, nil

 local function capture()
  project = reaper.EnumProjects(-1,"")
  local items = selected_items(true,"items")
  local tracks = selected_tracks()
  sourceLabel = "Markierte MIDI-Items"
  if #items==0 and #tracks>0 then
   items=track_context_items(tracks)
   sourceLabel = "Alle MIDI-Items der markierten Spuren"
  end
  sourceLabel=sourceLabel.." · "..#items.." MIDI-Item(s)"
  groups = vocal_sources.capture(items)
  group, chosen, voices, count = 1, 1, {}, 1
  status = #groups>0 and "" or "Keine vollständigen MIDI-Noten in der Auswahl."
 end

 local function report(voice,field)
  return function(result,err,diagnosis)
   voice.diagnosis=diagnosis
   local detail = type(err)=="table" and err[1] and err[1].message or err
   status = result and "" or tostring(detail or "Keine Zuordnung erhalten.")
   if result then voice[field]=result; voice.edits=nil; voice.phrase=nil end
  end
 end

 -- Pitch and duration are drawn on a common time axis; the labels share note onsets.
 local function preview(voice, phrase)
  local anchor=voice.prepared.anchors[phrase]
  local assignments=voice.result.candidate[phrase]
  local notes=voice.notes
  local first,last=anchor.first_note,anchor.last_note
  local key=chosen.."_"..phrase
  local low,high,scale=notes[first].pitch,notes[first].pitch,100
  for n=first,last do
   low,high=math.min(low,notes[n].pitch),math.max(high,notes[n].pitch)
   if n<last then
    local lyric=voice.prepared.request.syllables[assignments[n].syllable].text
    local labelWidth=reaper.ImGui_CalcTextSize(ctx,lyric)
    scale=math.max(scale,(labelWidth+14)/(notes[n+1].start-notes[n].start))
   end
  end
  voice.edits=voice.edits or {}
  local edit=voice.edits[phrase]
  if not edit then
   edit={}
   for n=first,last do edit[n]=assignments[n].kind=="syllable" end
   voice.edits[phrase]=edit
  end
  reaper.ImGui_TextWrapped(ctx,"Zum Korrigieren einen Notenbalken anklicken. Ein gefüllter Balken beginnt eine Silbe.")
  local flags=reaper.ImGui_WindowFlags_HorizontalScrollbar()
  if reaper.ImGui_BeginChild(ctx,"##vocal_preview"..key,0,190,0,flags) then
   local x,y=reaper.ImGui_GetCursorScreenPos(ctx)
   local draw=reaper.ImGui_GetWindowDrawList(ctx)
   local width=(notes[last].stop-notes[first].start)*scale+100
   reaper.ImGui_InvisibleButton(ctx,"##vocal_notes"..key,width,160)
   local clicked=reaper.ImGui_IsItemClicked(ctx,0) and not busy
   local mx,my=reaper.ImGui_GetMousePos(ctx)
   local bar
   for n=first,last do
    local note=notes[n]
    local left=x+8+(note.start-notes[first].start)*scale
    local right=left+math.max(3,(note.stop-note.start)*scale)
    local top=y+30+(high-note.pitch)*86/math.max(1,high-low)
    if note.bar~=bar then
     bar=note.bar
     reaper.ImGui_DrawList_AddLine(draw,left,y+21,left,y+131,0x8995A2FF)
     reaper.ImGui_DrawList_AddText(draw,left,y+2,0x293746FF,"Takt "..bar)
    end
    if clicked and n~=first and mx>=left and mx<right and my>=top-3 and my<top+13 then
     edit[n]=not edit[n]
    end
    if edit[n] then
     reaper.ImGui_DrawList_AddRectFilled(draw,left,top,right,top+10,0x29659CFF)
    else
     reaper.ImGui_DrawList_AddRect(draw,left,top,right,top+10,0x29659CFF)
    end
   end
   local syllable=anchor.first_syllable
   for n=first,last do
    local left=x+8+(notes[n].start-notes[first].start)*scale
    if edit[n] then
     local entry=voice.prepared.request.syllables[syllable]
     local label=syllable<=anchor.last_syllable and entry and entry.text or "?"
     reaper.ImGui_DrawList_AddText(draw,left,y+139,0x223447FF,label)
     syllable=syllable+1
    else
     reaper.ImGui_DrawList_AddText(draw,left,y+139,0x52667CFF,"–")
    end
   end
   reaper.ImGui_EndChild(ctx)
  end
  if reaper.ImGui_Button(ctx,"Korrektur übernehmen##"..key) and not busy then
   local starts={}
   for n=first,last do if edit[n] then starts[#starts+1]=tostring(n) end end
   local corrected,err=vocal_alignment.correct(voice.prepared,voice.result,phrase,table.concat(starts," "))
   if corrected then
    voice.result.candidate=corrected
    voice.performance_request,voice.performance=nil,nil
    voice.result.review[phrase]={uncertain=false,reason=""}
    status=""
   else status=type(err)=="string" and err or "Die Zuordnung wäre ungültig." end
  end
  reaper.ImGui_SameLine(ctx)
  if reaper.ImGui_Button(ctx,"Auswahl zurücksetzen##"..key) then voice.edits[phrase]=nil end
 end

 function view.draw()
  local current = reaper.EnumProjects(-1,"")
  if current~=project then
   groups, voices, chosen, project = {}, {}, 1, current
   status = "MIDI-Spuren oder MIDI-Items in REAPER auswählen."
  end
  if reaper.ImGui_Button(ctx,"REAPER-Auswahl einlesen") and not busy then capture() end
  if #groups>0 then
   reaper.ImGui_TextWrapped(ctx,sourceLabel)
   for i, entry in ipairs(groups) do
    if reaper.ImGui_RadioButton(ctx,entry.name.."##vsource"..i,group==i) and not busy and group~=i then
     group, chosen, count = i, 1, entry.requested_count or 1
     voices = entry.ready and entry.voices or {}
    end
   end
   local changed, value = reaper.ImGui_InputInt(ctx,"Stimmen pro MIDI-Kanal",count)
   local selectedGroup=groups[group]
   if changed and not busy then
    local nextCount=math.max(1,math.min(4,value))
    if nextCount~=count then
     count=nextCount
     selectedGroup.requested_count=count
     selectedGroup.ready=false
     selectedGroup.splitMessage="Stimmen mit der neuen Anzahl erneut auftrennen."
     voices,chosen={},1
    end
   end
   if reaper.ImGui_Button(ctx,"Stimmen auftrennen") and not busy then
    local result, extra = vocal_sources.split(groups[group],count)
    if result then
     selectedGroup.voices = result
     selectedGroup.ready=true
     voices, chosen = result, 1
     selectedGroup.splitMessage = extra>0 and ("Zusätzliche Unisono-Ereignisse: "..extra) or ""
    else
     selectedGroup.ready=false
     selectedGroup.splitMessage=tostring(extra)
     voices,chosen={},1
    end
   end
   if selectedGroup.splitMessage and selectedGroup.splitMessage~="" then
    reaper.ImGui_TextWrapped(ctx,selectedGroup.splitMessage)
   end
  end
  for i, voice in ipairs(voices) do
   if reaper.ImGui_RadioButton(ctx,voice.name.." · "..#voice.notes.." Noten##vvoice"..i,chosen==i) then chosen=i end
  end
  local voice = voices[chosen]
  if voice then
   reaper.ImGui_TextWrapped(ctx,"Vollständiger Liedtext in Gesangsreihenfolge")
   local changed,text = reaper.ImGui_InputTextMultiline(ctx,"##vlyrics"..chosen,voice.text or "",-1,lyricsHeight)
   if reaper.ImGui_IsItemActive(ctx) and reaper.ImGui_SetNextFrameWantCaptureKeyboard then
    reaper.ImGui_SetNextFrameWantCaptureKeyboard(ctx,true)
   end
   if changed and not busy then voice.text,voice.prepared,voice.result,voice.performance_request,voice.performance,voice.diagnosis=text,nil,nil,nil,nil,nil end
   reaper.ImGui_Button(ctx,"↕ Textfeldhöhe ziehen",-1)
   if reaper.ImGui_IsItemActive(ctx) then
    local _, mouseY=reaper.ImGui_GetMousePos(ctx)
    if not dragY then dragY,dragHeight=mouseY,lyricsHeight end
    lyricsHeight=math.floor(math.max(72,math.min(1200,dragHeight+mouseY-dragY)))
   else
    dragY=nil
   end
   if reaper.ImGui_Button(ctx,"Text und Phrasen analysieren") and not busy then
    local ok,err=vocal_alignment.start(voice.notes,voice.text or "","auto",report(voice,"prepared"))
    if ok then voice.prepared,voice.result,voice.performance_request,voice.performance=nil,nil,nil,nil else status=err end
   end
   if voice.diagnosis then
    reaper.ImGui_TextWrapped(ctx,voice.diagnosis)
    if reaper.ImGui_Button(ctx,"Diagnose kopieren") then
     reaper.ImGui_SetClipboardText(ctx,voice.diagnosis)
    end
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
    voice.phrase=voice.phrase or 1
    for i,anchor in ipairs(voice.prepared.anchors) do
     local first,last=voice.notes[anchor.first_note],voice.notes[anchor.last_note]
     local label=("Phrase %d · Takt %d–%d"):format(i,first.bar,last.bar)
     if reaper.ImGui_RadioButton(ctx,label.."##preview"..i,voice.phrase==i) then voice.phrase=i end
    end
    local anchor=voice.prepared.anchors[voice.phrase]
    local phraseText={}
    for i=anchor.first_syllable,anchor.last_syllable do
     phraseText[#phraseText+1]=voice.prepared.request.syllables[i].text
    end
    reaper.ImGui_TextWrapped(ctx,table.concat(phraseText," "))
    local review=voice.result.review[voice.phrase]
    if review.uncertain then reaper.ImGui_TextWrapped(ctx,"Prüfen · "..review.reason) end
    preview(voice,voice.phrase)
    if reaper.ImGui_Button(ctx,"KI-Gesangsperformance planen##"..chosen) and not busy then
     voice.performance=nil
     local req,err=vocal_alignment.performance(voice.notes,voice.prepared.request.syllables,voice.prepared.anchors,voice.result,"auto",report(voice,"performance"))
     if req then voice.performance_request=req; status="" else status=err end
    end
    if voice.performance then
     reaper.ImGui_TextWrapped(ctx,"Synth V-Plan: "..(voice.performance.summary~="" and voice.performance.summary or (voice.performance.note_duration_count.." Notenlängen, "..#voice.performance.curves.." Ausdruckskurven")))
     if reaper.ImGui_Button(ctx,"Synth-V-Plan kopieren##"..chosen) then
      reaper.ImGui_SetClipboardText(ctx,vocal_performance.clipboard(voice.performance_request,voice.performance))
      status="Plan kopiert. In Synthesizer V die passende importierte Gesangsgruppe öffnen und das Skript Composition Studio – Vocal Performance ausführen."
     end
    end
   end
  end
  local exportVoices={}
  for _, entry in ipairs(groups) do
   for _, line in ipairs(entry.ready and entry.voices or {}) do
    if line.result then exportVoices[#exportVoices+1]=line end
   end
  end
  if #exportVoices>0 then
   reaper.ImGui_TextWrapped(ctx,"Kurze Lücken innerhalb eines Wortes und in Melismen werden im Export verkleinert. Phrasenenden, Notenanfänge, Tonhöhen und REAPER-Originale bleiben erhalten.")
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
