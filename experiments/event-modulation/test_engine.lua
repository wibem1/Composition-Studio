local dir=debug.getinfo(1,"S").source:sub(2):match("^(.*[/\\])") or "./"
local E=dofile(dir.."engine.lua")
local function at(p,t)
  for i=1,#p-1 do
    local a,b=p[i],p[i+1]
    if t>=a.t and t<=b.t then return a.v+(b.v-a.v)*(t-a.t)/(b.t-a.t) end
  end
  return p[#p].v
end
local function near(a,b) assert(math.abs(a-b)<1e-8,tostring(a).." != "..tostring(b)) end
local notes={{a=1,b=3,vel=127,pitch=60},{a=2,b=4,vel=127,pitch=72}}
local triangle={{0,0},{.5,1},{1,0}}
local p=E.plan(notes,{base=.2,depth=.4,shape=triangle,source="constant"})
near(at(p,1),.2); near(at(p,2),.6); near(at(p,2.5),.6); near(at(p,4),.2)
local chord={{a=1,b=3,vel=127},{a=1,b=3,vel=127}}
p=E.plan(chord,{base=.2,depth=.8,shape=triangle})
near(at(p,1.5),1); near(at(p,2),1); near(at(p,2.5),1)
p=E.plan(chord,{base=.8,depth=-.8,shape=triangle})
near(at(p,1.5),0); near(at(p,2),0)
local r=E.plan_targets(notes,{{id="cutoff",base=.2,depth=.4,shape=triangle,source="pitch"},{id="pan",base=.5,depth=-.2,shape=triangle,source="duration"}})
assert(#r==2 and r[1].id=="cutoff" and r[2].id=="pan")
near(at(r[1].points,2),.2+.4*60/127)
near(at(r[2].points,2),.3)
assert(not pcall(E.plan_targets,notes,{{id="x",base=.5,depth=.2},{id="x",base=.5,depth=.2}}))
assert(not pcall(E.plan,notes,{base=.5,depth=.2,shape={{0,0},{0,1},{1,0}}}))
assert(notes[1].a==1 and notes[2].b==4)
print("Event modulation engine regression passed")
