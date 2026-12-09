-- Event Modulation Studio 0.1.0-dev
-- Experimental standalone action. No MIDI writes.
local R=reaper
local function plan(notes,base,depth,shape)
  assert(base>=0 and base<=1 and depth>=-1 and depth<=1)
  assert(shape=="arch" or shape=="rise" or shape=="fall")
  local sorted={}
  for _,n in ipairs(notes) do
    assert(n.b>n.a)
    sorted[#sorted+1]=n
  end
  table.sort(sorted,function(a,b)return a.a<b.a end)
  local points={}
  local last=-math.huge
  local function add(t,v)
    points[#points+1]={t=t,v=math.max(0,math.min(1,v))}
  end
  for _,n in ipairs(sorted) do
    assert(n.a>last+0.000001,"Overlapping or adjacent notes: select separated notes for this prototype.")
    local v=base+depth*n.vel/127
    local d=n.b-n.a
    add(n.a,base)
    if shape=="arch" then add(n.a+d*.2,v)
    elseif shape=="rise" then add(n.a+d*.9,v)
    else add(n.a+d*.02,v) end
    add(n.b,base)
    last=n.b
  end
  return points
end
if not R then return plan end
local function run()
  local editor=R.MIDIEditor_GetActive()
  local take=editor and R.MIDIEditor_GetTake(editor)
  assert(take and R.TakeIsMIDI(take),"Open a MIDI editor and select notes.")
  local item=R.GetMediaItemTake_Item(take)
  assert(R.GetMediaItemInfo_Value(item,"B_LOOPSRC")==0,"Disable source looping for this prototype.")
  local track=R.GetMediaItemTake_Track(take)
  local notes={}
  local _,count=R.MIDI_CountEvts(take)
  for i=0,count-1 do
    local ok,sel,mute,a,b,_,_,vel=R.MIDI_GetNote(take,i)
    if ok and sel and not mute then
      local x=R.MIDI_GetProjTimeFromPPQPos(take,a)
      local y=R.MIDI_GetProjTimeFromPPQPos(take,b)
      local start=R.GetMediaItemInfo_Value(item,"D_POSITION")
      assert(x>=start and y<=start+R.GetMediaItemInfo_Value(item,"D_LENGTH")+1e-8,"Selected note outside item.")
      notes[#notes+1]={a=x,b=y,vel=vel}
    end
  end
  assert(#notes>0,"Select at least one unmuted note.")
  local targets={}
  for fx=0,R.TrackFX_GetCount(track)-1 do
    local _,name=R.TrackFX_GetFXName(track,fx,"")
    for p=0,R.TrackFX_GetNumParams(track,fx)-1 do
      local _,pn=R.TrackFX_GetParamName(track,fx,p,"")
      targets[#targets+1]={fx=fx,p=p,label=name.." / "..pn}
    end
  end
  assert(#targets>0,"No FX parameters on source track.")
  local menu={}
  for i,t in ipairs(targets) do menu[i]=i.."  "..t.label:gsub("[|!#<>]"," ") end
  gfx.init("Event Modulation Studio 0.1.0-dev",1,1,0)
  local pick=gfx.showmenu(table.concat(menu,"|"))
  gfx.quit()
  if pick==0 then return end
  local target=targets[pick]
  local ok,raw=R.GetUserInputs("Event Modulation Studio",2,"Depth (-100 to 100),Shape (arch/rise/fall)","30,arch")
  if not ok then return end
  local dep,shape=raw:match("^([^,]+),([^,]+)$")
  local depth=tonumber(dep)
  assert(depth and depth>=-100 and depth<=100,"Invalid depth.")
  assert(R.GetTrackAutomationMode(track)==0 or R.GetTrackAutomationMode(track)==1,"Use Trim/Read or Read automation mode.")
  assert(not R.GetFXEnvelope(track,target.fx,target.p,false),"Existing envelope protected; choose an unused parameter.")
  local base=R.TrackFX_GetParamNormalized(track,target.fx,target.p)
  local points=plan(notes,base,depth/100,shape)
  local _,min,max=R.TrackFX_GetParam(track,target.fx,target.p)
  assert(max>min,"Unsupported parameter range.")
  if R.ShowMessageBox("Create a new parameter envelope for "..#notes.." notes? Existing MIDI remains unchanged. Undo via REAPER.","Event Modulation Studio",1)~=1 then return end
  R.Undo_BeginBlock2(0)
  local success,err=pcall(function()
    local env=assert(R.GetFXEnvelope(track,target.fx,target.p,true),"Cannot create envelope.")
    -- Only a newly created envelope may be cleared.
    assert(R.CountAutomationItems(env)==0,"Unexpected automation items.")
    for i=R.CountEnvelopePoints(env)-1,0,-1 do
      assert(R.DeleteEnvelopePointEx(env,-1,i),"Cannot clear initial point.")
    end
    local mode=R.GetEnvelopeScalingMode(env)
    local function put(t,v)
      local scaled=R.ScaleToEnvelopeMode(mode,min+v*(max-min))
      assert(R.InsertEnvelopePoint(env,t,scaled,0,0,false,true),"Cannot insert point.")
    end
    if points[1].t>0 then put(0,base) end
    for _,p in ipairs(points) do put(p.t,p.v) end
    R.Envelope_SortPoints(env)
  end)
  R.Undo_EndBlock2(0,"Event Modulation Studio: create envelope",-1)
  if not success then
    if R.Undo_CanUndo2(0)=="Event Modulation Studio: create envelope" then R.Undo_DoUndo2(0) end
    error(err)
  end
  R.UpdateArrange()
end
local ok,err=pcall(run)
if not ok then R.ShowMessageBox(tostring(err),"Event Modulation Studio",0) end
