-- Event Modulation Studio host adapter 0.5.6-dev
local R=reaper
local M={version="0.5.6-dev"}
local SECTION="P_EXT:EventModulationStudio_"
local function num(x) assert(type(x)=="number" and x==x and math.abs(x)<math.huge); return string.format("%.17g",x) end
local function esc(x) return (tostring(x):gsub("([^%w_.-])",function(c)return string.format("%%%02X",c:byte())end)) end
local function unesc(x) return (x:gsub("%%(%x%x)",function(h)return string.char(tonumber(h,16))end)) end
local function split(s)
  local t={}
  for v in (s.."\t"):gmatch("(.-)\t") do t[#t+1]=v end
  return t
end
local function key(track,fx,p)
  return SECTION..R.TrackFX_GetFXGUID(track,fx):gsub("[^%w]","").."_"..p
end
local function snap(env)
  local ok,guid=R.GetSetEnvelopeInfo_String(env,"GUID","",false)
  assert(ok and guid~="","Envelope GUID unavailable")
  assert(R.CountAutomationItems(env)==0,"Automation items protected")
  local t={guid,tostring(R.GetEnvelopeScalingMode(env))}
  for i=0,R.CountEnvelopePoints(env)-1 do
    local got,time,val,shape,tension=R.GetEnvelopePoint(env,i)
    assert(got)
    t[#t+1]=table.concat({num(time),num(val),num(shape),num(tension)},",")
  end
  return table.concat(t,";")
end
function M.load(P,track,fx,p)
  local ok,s=R.GetSetMediaTrackInfo_String(track,key(track,fx,p),"",false)
  if s=="" then return nil end
  assert(ok,"Cannot read track mapping")
  local t=split(s)
  assert(#t==10 and t[1]=="1","Invalid saved modulation")
  local v={take=unesc(t[2]),base=tonumber(t[3]),depth=tonumber(t[4]),shape=t[5],source=t[6],peak=tonumber(t[7]),height=tonumber(t[8]),duration_ref=tonumber(t[9]),snapshot=unesc(t[10])}
  for _,k in ipairs({"base","depth","peak","height","duration_ref"}) do num(v[k]) end
  return v
end
local function equivalent(a,b)
  local function parts(s)
    local out={}
    for v in s:gmatch("[^;]+") do out[#out+1]=v end
    return out
  end
  local x,y=parts(a),parts(b)
  if #x~=#y or x[1]~=y[1] or x[2]~=y[2] then return false end
  for i=3,#x do
    local u,v={},{}
    for n in x[i]:gmatch("[^,]+") do u[#u+1]=tonumber(n) end
    for n in y[i]:gmatch("[^,]+") do v[#v+1]=tonumber(n) end
    if #u~=4 or #v~=4 then return false end
    for j=1,4 do
      if j==3 then if u[j]~=v[j] then return false end
      elseif math.abs(u[j]-v[j])>1e-10*math.max(1,math.abs(u[j]),math.abs(v[j])) then return false end end
    end
  end
  return true
end
local function save(P,track,t,env)
  local s=table.concat({"1",esc(t.take),num(t.base),num(t.depth),t.shape,t.source,num(t.peak),num(t.height),num(t.duration_ref),esc(snap(env))},"\t")
  assert(R.GetSetMediaTrackInfo_String(track,key(track,t.fx,t.p),s,true),"Cannot save mapping")
end
function M.check(P,track,fx,p,take)
  assert(P==R.EnumProjects(-1,"") and R.ValidatePtr2(P,track,"MediaTrack*"),"Project or track changed")
  assert(R.GetPlayState()==0,"Stop playback")
  local global=R.GetGlobalAutomationOverride()
  local mode=R.GetTrackAutomationMode(track)
  assert((global==-1 or global==0 or global==1) and (mode==0 or mode==1),"Automation write mode protected")
  local env=R.GetFXEnvelope(track,fx,p,false)
  local old=M.load(P,track,fx,p)
  if env then
    assert(old,"Existing automation without mapping protected")
    assert(old.take==take,"Different take protected")
    local current=snap(env)
    assert(equivalent(current,old.snapshot),"Existing or edited automation protected; stored="..old.snapshot.." current="..current)
  else
    assert(not old,"Saved envelope missing; undo or reset project state")
  end
  local absent,disabled=0,0
  for _,k in ipairs({"mod.active","plink.active","lfo.active","acs.active"}) do
    local ok,v=R.TrackFX_GetNamedConfigParm(track,fx,"param."..p.."."..k)
    if not ok and v=="" then absent=absent+1
    elseif ok and (tonumber(v)==0 or (k=="mod.active" and tonumber(v)==1 and old and env)) then disabled=disabled+1
    else error("Active or unknown modulation: "..k.." (ok="..tostring(ok)..", value="..tostring(v)..")") end
  end
  assert(absent==4 or disabled==4,"Inconsistent modulation state")
  return old
end
function M.apply(P,track,targets)
  assert(#targets>0 and #targets<=32)
  local seen={}
  for _,t in ipairs(targets) do
    local k=key(track,t.fx,t.p); assert(not seen[k],"Duplicate target"); seen[k]=true
    local old=M.check(P,track,t.fx,t.p,t.take)
    assert(not old or old.base==t.base,"Baseline changed")
    assert(t.hi>t.lo and #t.points>0)
    local last=-math.huge
    for _,p in ipairs(t.points) do assert(p.t>last and p.t>=0 and p.v>=0 and p.v<=1); last=p.t end
  end
  local label="Event Modulation Studio 0.5.6-dev "..tostring(R.time_precise())
  R.Undo_BeginBlock2(P)
  local ok,err=xpcall(function()
    for _,t in ipairs(targets) do
      local env=assert(R.GetFXEnvelope(track,t.fx,t.p,true))
      assert(R.CountAutomationItems(env)==0)
      for i=R.CountEnvelopePoints(env)-1,0,-1 do assert(R.DeleteEnvelopePointEx(env,-1,i)) end
      local mode=R.GetEnvelopeScalingMode(env)
      local function put(time,v)
        assert(R.InsertEnvelopePoint(env,time,R.ScaleToEnvelopeMode(mode,t.lo+v*(t.hi-t.lo)),0,0,false,true))
      end
      if t.points[1].t>0 then put(0,t.base) end
      for _,p in ipairs(t.points) do put(p.t,p.v) end
      R.Envelope_SortPoints(env)
      save(P,track,t,env)
    end
  end,debug.traceback)
  R.Undo_EndBlock2(P,label,-1)
  if not ok then
    if R.Undo_CanUndo2(P)==label then R.Undo_DoUndo2(P) end
    error(err)
  end
  R.UpdateArrange()
end
return M
