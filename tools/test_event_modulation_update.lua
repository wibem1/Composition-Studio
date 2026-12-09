local work=assert(arg[1])
local function read(path)
  local f=io.open(path,"rb")
  if not f then return end
  local s=f:read("*a")
  f:close()
  return s
end
local function write(path,data)
  local f=assert(io.open(path,"wb"))
  assert(f:write(data))
  return f:close()
end
local version=assert(read("event-modulation-version.txt")):match("%S+")
local path=work.."/Scripts/Event Modulation Studio/Event Modulation Studio GUI.lua"
local released=work.."/Event Modulation Studio/"
local versioned="https://raw.githubusercontent.com/wibem1/Composition-Studio/event-modulation-studio-"..version.."/experiments/event-modulation/"
local payloads={
  ["https://raw.githubusercontent.com/wibem1/Composition-Studio/main/event-modulation-version.txt"]=version.."\n",
  [versioned.."Event%20Modulation%20Studio%20GUI.lua"]=assert(read(released.."Event Modulation Studio GUI.lua")),
  [versioned.."host.lua"]=assert(read(released.."host.lua")),
  [versioned.."engine.lua"]=assert(read(released.."engine.lua")),
}
local queue,downloads,registered,messages={},{},0,{}
local reject_registration=false
local env=setmetatable({read_file=read,write_file=write,trim=function(s)return (s or ""):match("^%s*(.-)%s*$")end},{__index=_G})
env.reaper={
  GetResourcePath=function()return work end,
  RecursiveCreateDirectory=function() assert(os.execute('mkdir -p "'..work..'/Scripts/Event Modulation Studio"')) end,
  defer=function(f)queue[#queue+1]=f end,
  AddRemoveReaScript=function(add,section,p,commit)
    assert(add and section==0 and p==path and commit)
    if reject_registration then return 0 end
    registered=registered+1
    return 1
  end,
  ShowMessageBox=function(message)messages[#messages+1]=message end,
}
local source=assert(read("src/distribution/event_modulation_update.lua"))
local function fetch(url)
  local key=url:match("^[^?]+")
  downloads[#downloads+1]=key
  local out=work.."/body"
  local payload=payloads[key]
  if payload then write(out,payload) end
  write(out..".status",payload and "200" or "404")
  return {rs=out,cd=out..".status",deadline=0}
end
env.fetch_update=fetch
local install=assert(load(source.."\nreturn install_event_modulation","@update","t",env))()
local function run()
  local attempts=0
  install()
  while #queue>0 do
    attempts=attempts+1
    assert(attempts<=4)
    table.remove(queue,1)()
  end
  assert(not env.busy)
end
local function compile_module()
  local started=false
  local ui={ImGui_CreateContext=function()return{}end,defer=function(f) assert(type(f)=="function"); started=true end}
  assert(load(assert(read(path)),"@installed","t",setmetatable({reaper=ui},{__index=_G})))()
  assert(started)
end
os.remove(path)
run()
assert(#downloads==4 and registered==1)
compile_module()
local installed=assert(read(path))
run()
assert(#downloads==5 and registered==2 and read(path)==installed)
local earlier=installed:gsub("^%-%- Event Modulation Studio [^ ]+","-- Event Modulation Studio 0.5.0-test1",1)
write(path,earlier)
run()
assert(registered==3 and read(path)==installed and read(path..".backup")==earlier)
write(path,earlier)
reject_registration=true
run()
assert(registered==3 and read(path)==earlier and not read(path..".rollback"))
reject_registration=false
payloads[versioned.."host.lua"]=nil
run()
assert(registered==3 and read(path)==earlier and messages[#messages]:find("HTTP 404",1,true))
write(path,"-- unrelated script")
run()
assert(registered==3 and read(path)=="-- unrelated script")
print("PASS install, version check, upgrade, rollback, failed download and unrelated-file protection")
