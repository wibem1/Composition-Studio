-- Event Modulation Engine 0.2.0-dev
-- Pure Lua; normalized parameter domain; piecewise linear sum with exact clipping crossings.
local M={version="0.2.0-dev"}
local function finite(x) return type(x)=="number" and x==x and math.abs(x)<math.huge end
local function number(x,a,b) assert(finite(x) and x>=a and x<=b,"Invalid numeric input"); return x end
M.shapes={arch={{0,0},{.2,1},{1,0}},rise={{0,0},{.9,1},{1,0}},fall={{0,0},{.02,1},{1,0}},pulse={{0,0},{.05,1},{.8,1},{1,0}}}
function M.plan(notes,target)
  local base=number(target.base,0,1)
  local depth=number(target.depth,-1,1)
  local shape=type(target.shape)=="table" and target.shape or M.shapes[target.shape or "arch"]
  assert(shape and #shape>=2 and #shape<=64,"Invalid curve")
  local prev=-1
  for _,p in ipairs(shape) do number(p[1],0,1); number(p[2],-1,1); assert(p[1]>prev,"Curve times must increase"); prev=p[1] end
  assert(shape[1][1]==0 and shape[#shape][1]==1 and shape[1][2]==0 and shape[#shape][2]==0,"Curve must return to baseline")
  local events={}
  local function event(t,delta) events[#events+1]={t=t,d=delta} end
  assert(#notes>0 and #notes<=10000,"Select 1–10000 events")
  for _,n in ipairs(notes) do
    local a,b=number(n.a,0,1e9),number(n.b,0,1e9)
    assert(b-a>1e-7,"Invalid note duration")
    local factor=1
    local source=target.source or "velocity"
    if source=="velocity" then factor=number(n.vel,0,127)/127
    elseif source=="pitch" then factor=number(n.pitch,0,127)/127
    elseif source=="duration" then factor=math.min(1,(b-a)/number(target.duration_ref or 1,.001,3600))
    else assert(source=="constant","Invalid source") end
    local slope=0
    for i=1,#shape-1 do
      local x,y=shape[i],shape[i+1]
      local nexts=depth*factor*(y[2]-x[2])/((b-a)*(y[1]-x[1]))
      event(a+(b-a)*x[1],nexts-slope)
      slope=nexts
    end
    event(b,-slope)
  end
  table.sort(events,function(a,b)return a.t<b.t end)
  local out={}
  local function add(t,v) out[#out+1]={t=t,v=math.max(0,math.min(1,v))} end
  local t,value,slope=events[1].t,base,0
  local i=1
  while i<=#events do
    local nt=events[i].t
    local nv=value+slope*(nt-t)
    if nt>t and nv~=value then
      local crossings={}
      for _,bound in ipairs({0,1}) do
        local f=(bound-value)/(nv-value)
        if f>0 and f<1 then crossings[#crossings+1]={t=t+f*(nt-t),v=bound} end
      end
      table.sort(crossings,function(a,b)return a.t<b.t end)
      for _,p in ipairs(crossings) do add(p.t,p.v) end
    end
    add(nt,nv)
    t,value=nt,nv
    repeat slope=slope+events[i].d; i=i+1 until i>#events or events[i].t~=nt
  end
  out[#out].v=base
  return out
end
function M.plan_targets(notes,targets)
  assert(#targets>0 and #targets<=32,"Invalid number of targets")
  local result,seen={},{}
  for i,t in ipairs(targets) do
    assert(type(t.id)=="string" and t.id~="" and not seen[t.id],"Duplicate or missing target")
    seen[t.id]=true
    result[i]={id=t.id,points=M.plan(notes,t)}
  end
  return result
end
return M
