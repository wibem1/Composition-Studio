-- Vocal Composition probe 0.1.0 (Synthesizer V Studio Pro)
function getClientInfo()
  return {name="Composition Studio Vocal Probe 0.1.0",author="Composition Studio",versionNumber=1,minEditorVersion=65536}
end
local notes = {
  {0,1,60,"Sing"},
  {1,1,62,"with"},
  {2,2,64,"me"},
  {4,1,65,"Hear"},
  {5,1,64,"the"},
  {6,2,62,"light"},
  {8,1,64,"Let"},
  {9,1,65,"it"},
  {10,2,67,"shine"},
  {12,1,67,"Through"},
  {13,1,65,"the"},
  {14,2,64,"night"},
  {16,1,69,"Now"},
  {17,1,67,"we"},
  {18,2,65,"rise"},
  {20,1,64,"See"},
  {21,1,62,"the"},
  {22,2,64,"sky"},
  {24,1,65,"Come"},
  {25,1,64,"back"},
  {26,2,62,"home"},
  {28,1,62,"Rest"},
  {29,1,64,"with"},
  {30,2,60,"me"},
}
function main()
  local ok,err=pcall(function()
    local p=SV:getProject()
    assert(p:getNumTracks()==1,"Use a separate empty SynthV test project with exactly one vocal track.")
    local t=p:getTrack(1)
    assert(t:getNumGroups()==1,"Test track must contain only its main group.")
    local g=t:getGroupReference(1):getTarget()
    assert(g:getNumNotes()==0,"Test track must be empty.")
    local staged={}
    for i,n in ipairs(notes) do
      local x=SV:create("Note")
      x:setOnset(n[1]*SV.QUARTER)
      x:setDuration(n[2]*SV.QUARTER)
      x:setPitch(n[3]); x:setLyrics(n[4])
      staged[i]=x
    end
    local inserted,why=pcall(function()
      for _,x in ipairs(staged) do g:addNote(x) end
      assert(g:getNumNotes()==#notes,"Note count mismatch")
      for i,n in ipairs(notes) do
        local x=g:getNote(i)
        assert(x:getPitch()==n[3] and x:getLyrics()==n[4] and x:getOnset()==n[1]*SV.QUARTER and x:getDuration()==n[2]*SV.QUARTER,"Readback mismatch "..i)
      end
    end)
    if not inserted then
      for i=g:getNumNotes(),1,-1 do g:removeNote(i) end
      error(why)
    end
    SV:showMessageBox("Vocal Probe 0.1.0","PASS: 24 notes and lyrics read back. Host: "..tostring(SV:getHostInfo().hostVersion)..". Select an English voice and test REAPER playback at 100 BPM.")
  end)
  if not ok then SV:showMessageBox("Vocal Probe 0.1.0","FAIL: "..tostring(err)) end
  SV:finish()
end
