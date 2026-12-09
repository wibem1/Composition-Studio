local dir=debug.getinfo(1,"S").source:sub(2):match("^(.*[/\\])") or "./"
local plan=dofile(dir.."Event Modulation Studio.lua")
local notes={{a=1,b=2,vel=127},{a=3,b=5,vel=64}}
local p=plan(notes,.4,.3,"arch")
assert(#p==6 and p[1].t==1 and p[3].t==2 and p[6].t==5)
assert(math.abs(p[2].v-.7)<1e-10)
assert(math.abs(p[5].v-(.4+.3*64/127))<1e-10)
assert(math.abs(p[5].t-3.4)<1e-10)
assert(plan(notes,.9,1,"rise")[2].v==1)
assert(plan(notes,.1,-1,"fall")[2].v==0)
assert(not pcall(plan,{{a=0,b=2,vel=100},{a=1,b=3,vel=100}},.5,.2,"arch"))
assert(not pcall(plan,notes,.5,.2,"invalid"))
assert(notes[1].a==1 and notes[2].b==5)
print("Event modulation planner assertions passed")
