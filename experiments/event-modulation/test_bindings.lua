local dir=debug.getinfo(1,"S").source:sub(2):match("^(.*[/\\])") or "./"
local B=dofile(dir.."bindings.lua")
local a={a=0,b=480,ch=0,pitch=60,vel=90}
local b={a=480,b=960,ch=0,pitch=62,vel=80}
local s=B.snapshot({a,b})
assert(B.resolve(s,{b,a})[1]==a)
local edited={a=120,b=480,ch=0,pitch=60,vel=90}
local r,missing=B.resolve(s,{edited,b})
assert(not r and #missing==1 and missing[1]==1)
assert(not B.resolve(s,{a,a,b}))
assert(not pcall(B.snapshot,{a,a}))
local p={guid="env",mode=0,items=0,points={{t=0,v=.2,shape=0,tension=0}}}
local q={guid="env",mode=0,items=0,points={{t=0,v=.2,shape=0,tension=0}}}
assert(B.unchanged(p,q))
q.points[1].v=.3
assert(not B.unchanged(p,q))
q.points[1].v=.2
q.items=1
assert(not B.unchanged(p,q))
q.items=0
q.guid="other"
assert(not B.unchanged(p,q))
print("Event binding regression passed")
