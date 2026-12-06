-- Vocal Composition probe 0.1.1 (REAPER)
local r=reaper
if r.CountTracks(0)~=0 or r.CountMediaItems(0)~=0 or r.CountTempoTimeSigMarkers(0)~=0 then
  r.ShowMessageBox("Use a new empty REAPER project without tempo markers.","Vocal Probe",0); return
end
if r.ShowMessageBox("Create eight bars of piano MIDI at 100 BPM, 4/4 in this empty project?","Vocal Probe",1)~=1 then return end
local chords={{48,55,60,64},{50,57,62,65},{48,55,60,64},{48,55,60,64},{53,60,65,69},{48,55,60,64},{55,59,62,67},{48,55,60,64}}
r.Undo_BeginBlock2(0)
local ok,err=pcall(function()
  assert(r.SetTempoTimeSigMarker(0,-1,0,-1,-1,100,4,4,false),"Tempo marker failed")
  r.InsertTrackAtIndex(0,true)
  local t=assert(r.GetTrack(0,0),"Track creation failed")
  assert(r.GetSetMediaTrackInfo_String(t,"P_NAME","Vocal Probe - Piano",true),"Track naming failed")
  local item=assert(r.CreateNewMIDIItemInProj(t,0,32,true),"MIDI item creation failed")
  local take=assert(r.GetActiveTake(item),"MIDI take creation failed")
  for i,ch in ipairs(chords) do
    for beat=0,3 do
      local pitches=beat%2==0 and {ch[1],ch[2]} or {ch[3],ch[4]}
      for _,pitch in ipairs(pitches) do
        local q=(i-1)*4+beat
        assert(r.MIDI_InsertNote(take,false,false,r.MIDI_GetPPQPosFromProjQN(take,q),r.MIDI_GetPPQPosFromProjQN(take,q+0.85),0,pitch,beat==0 and 80 or 65,true),"MIDI note insertion failed")
      end
    end
  end
  r.MIDI_Sort(take)
  local counted,n=r.MIDI_CountEvts(take)
  assert(counted and n==64,"Expected 64 MIDI notes")
end)
r.Undo_EndBlock2(0,"Vocal Probe 0.1.1",-1)
if not ok then
  if r.Undo_CanUndo2(0)=="Vocal Probe 0.1.1" then r.Undo_DoUndo2(0) end
  r.ShowMessageBox("FAIL: "..tostring(err),"Vocal Probe",0); return
end
r.UpdateArrange()
r.ShowMessageBox("PASS: 64 piano notes. Assign Pianoteq. Add Synthesizer V instrument on a second track and run the matching SynthV probe inside it.","Vocal Probe",0)
