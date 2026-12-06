-- Vocal Composition probe 0.1.0 (REAPER)
local r=reaper
if r.CountTracks(0)~=0 or r.CountMediaItems(0)~=0 or r.CountTempoTimeSigMarkers(0)~=0 then
  r.ShowMessageBox("Use a new empty REAPER project without tempo markers.","Vocal Probe",0); return
end
if r.ShowMessageBox("Create eight bars of piano MIDI at 100 BPM, 4/4 in this empty project?","Vocal Probe",1)~=1 then return end
local chords={{48,55,60,64},{50,57,62,65},{48,55,60,64},{48,55,60,64},{53,60,65,69},{48,55,60,64},{55,59,62,67},{48,55,60,64}}
r.Undo_BeginBlock2(0)
r.SetCurrentBPM(0,100,false)
r.SetTempoTimeSigMarker(0,-1,0,-1,-1,100,4,4,false)
r.InsertTrackAtIndex(0,true)
local t=r.GetTrack(0,0)
r.GetSetMediaTrackInfo_String(t,"P_NAME","Vocal Probe - Piano",true)
local item=r.CreateNewMIDIItemInProj(t,0,32,true)
local take=item and r.GetActiveTake(item)
if not take then r.Undo_EndBlock2(0,"Vocal Probe failed",-1); r.Undo_DoUndo2(0); return end
for i,ch in ipairs(chords) do
  for beat=0,3 do
    local pitches=beat%2==0 and {ch[1],ch[2]} or {ch[3],ch[4]}
    for _,pitch in ipairs(pitches) do
      local q=(i-1)*4+beat
      r.MIDI_InsertNote(take,false,false,r.MIDI_GetPPQPosFromProjQN(take,q),r.MIDI_GetPPQPosFromProjQN(take,q+0.85),0,pitch,beat==0 and 80 or 65,true)
    end
  end
end
r.MIDI_Sort(take)
r.Undo_EndBlock2(0,"Vocal Probe 0.1.0",-1)
r.UpdateArrange()
r.ShowMessageBox("Assign Pianoteq to the piano track. Add Synthesizer V instrument on a second track and run the matching SynthV probe inside it.","Vocal Probe",0)
