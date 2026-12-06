local dir=(arg and arg[1]) or 'experiments/vocal-probe/'
local function svtest(mode)
 local list, msg, done={},nil,false
 if mode=='occupied' then list[1]={} end
 local g={getNumNotes=function() return #list end,getNote=function(_,i)return list[i] end,removeNote=function(_,i)table.remove(list,i)end,addNote=function(_,n)if mode=='fail' and #list==5 then error('injected')end; list[#list+1]=n end}
 local t={getNumGroups=function()return 1 end,getGroupReference=function()return {getTarget=function()return g end}end}
 SV={QUARTER=705600000,getProject=function()return {getNumTracks=function()return 1 end,getTrack=function()return t end}end,create=function()local n={} for _,key in ipairs({'Pitch','Lyrics','Onset','Duration'}) do n['set'..key]=function(self,v)self[key]=v end;n['get'..key]=function(self)return self[key]end end;return n end,getHostInfo=function()return {hostVersion='mock'}end,showMessageBox=function(_,_,m)msg=m end,finish=function()done=true end}
 dofile(dir..'SynthV-Vocal-Probe.lua'); main(); assert(done)
 if mode=='pass' then assert(#list==24 and msg:match('PASS') and list[13].Lyrics=='Now' and list[24].Onset+list[24].Duration==32*SV.QUARTER) else assert(msg:match('FAIL') and #list==(mode=='occupied' and 1 or 0))end
 print('SynthV '..mode..' PASS')
end
local function rtest(mode)
 local count,undo,msg=0,false,''
 reaper={CountTracks=function()return mode=='occupied' and 1 or 0 end,CountMediaItems=function()return 0 end,CountTempoTimeSigMarkers=function()return 0 end,ShowMessageBox=function(m,_,typ)msg=m;return mode=='cancel' and 2 or 1 end,Undo_BeginBlock2=function()end,SetTempoTimeSigMarker=function()return true end,InsertTrackAtIndex=function()end,GetTrack=function()return {}end,GetSetMediaTrackInfo_String=function()return true end,CreateNewMIDIItemInProj=function(_,a,b,qn)assert(a==0 and b==32 and qn);return {}end,GetActiveTake=function()return {}end,MIDI_GetPPQPosFromProjQN=function(_,q)return q*960 end,MIDI_InsertNote=function()if mode=='fail' and count==5 then return false end;count=count+1;return true end,MIDI_Sort=function()end,MIDI_CountEvts=function()return true,count end,Undo_EndBlock2=function()end,Undo_CanUndo2=function()return 'Vocal Probe 0.1.1'end,Undo_DoUndo2=function()undo=true;count=0 end,UpdateArrange=function()end}
 dofile(dir..'REAPER-Vocal-Probe.lua')
 if mode=='pass' then assert(count==64 and msg:match('PASS')) elseif mode=='fail' then assert(undo and count==0 and msg:match('FAIL')) else assert(count==0 and not undo) end
 print('REAPER '..mode..' PASS')
end
for _,m in ipairs({'pass','occupied','fail'})do svtest(m)end
for _,m in ipairs({'pass','occupied','fail','cancel'})do rtest(m)end
