-- Install the optional module independently through the same HTTP transport.
local function install_event_modulation()
 if busy then return end
 local channel="https://raw.githubusercontent.com/wibem1/Composition-Studio/main/event-modulation-version.txt"
 local files={"Event%20Modulation%20Studio%20GUI.lua","engine.lua","host.lua"}
 local bodies={}
 local version,source
 local function finish(message)
  busy=false
  update_status=message
  reaper.ShowMessageBox(message,"Event Modulation Studio – Update",0)
 end
 local function request(url,receive)
  local job=fetch_update(url,false)
  if not job then finish("Download konnte nicht gestartet werden."); return end
  local function poll()
   local status=read_file(job.cd)
   if not status and reaper.time_precise()<job.deadline then reaper.defer(poll); return end
   local data=read_file(job.rs)
   os.remove(job.rs); os.remove(job.cd)
   if trim(status)~="200" or not data then
    finish("Download fehlgeschlagen (HTTP "..tostring(status or "Timeout")..").")
    return
   end
   local ok,err=pcall(receive,data)
   if not ok then finish("Update abgebrochen: "..tostring(err)) end
  end
  reaper.defer(poll)
 end
 local function number_parts(v)
  local a,b,c,d=v:match("^(%d+)%.(%d+)%.(%d+)%-test(%d+)$")
  if a then return {tonumber(a),tonumber(b),tonumber(c),tonumber(d)} end
 end
 local function newer(remote,installed)
  local a,b=number_parts(remote),number_parts(installed)
  if not b then return true end
  for i=1,4 do if a[i]~=b[i] then return a[i]>b[i] end end
  return false
 end
 local path=reaper.GetResourcePath().."/Scripts/Event Modulation Studio/Event Modulation Studio GUI.lua"
 local function installed_source()
  local f,err,code=io.open(path,"rb")
  if not f then
   assert(code==2,err)
   return nil
  end
  local content,read_error=f:read("*a")
  f:close()
  assert(content,read_error)
  assert(content:match("^%-%- Event Modulation Studio [%w%.%-]+"),"Vorhandene Skriptdatei gehört nicht zum Modul.")
  return content
 end
 local function register()
  assert(reaper.AddRemoveReaScript(true,0,path,true)>0,"REAPER konnte die Aktion nicht registrieren.")
 end
 local function installation()
  local gui,engine,host=table.unpack(bodies)
  assert(gui:match("^%-%- Event Modulation Studio ([%w%.%-]+)") == version,"Versionsangabe der Oberfläche passt nicht.")
  local function inline(label,code)
   assert(load(code,"@"..label,"t"))
   return "local "..label.."=(function()\n"..code.."\nend)()"
  end
  local n,m
  gui,n=gui:gsub('local E=dofile%(dir%.%."engine%.lua"%)',function() return inline("E",engine) end,1)
  gui,m=gui:gsub('local H=dofile%(dir%.%."host%.lua"%)',function() return inline("H",host) end,1)
  assert(n==1 and m==1 and load(gui,"@Event Modulation Studio","t"),"Lua-Paket ist ungültig.")
  local previous=installed_source()
  local folder=path:match("^(.*)/[^/]+$")
  reaper.RecursiveCreateDirectory(folder,0)
  local staged,backup=path..".pending",path..".backup"
  local rollback=path..".rollback"
  assert(not read_file(rollback),"Eine Sicherung aus einem unterbrochenen Update liegt neben dem Skript.")
  if previous then assert(write_file(backup,previous) and read_file(backup)==previous,"Sicherung konnte nicht geschrieben werden.") end
  if not write_file(staged,gui) or read_file(staged)~=gui then
   os.remove(staged); error("Skript konnte nicht sicher vorbereitet werden.")
  end
  if previous and not os.rename(path,rollback) then os.remove(staged); error("Installierte Datei konnte nicht gesichert werden.") end
  if not os.rename(staged,path) then
   if previous then os.rename(rollback,path) end
   os.remove(staged); error("Skript konnte nicht installiert werden.")
  end
  local ok,err=pcall(register)
  if not ok then
   os.remove(path)
   if previous then os.rename(rollback,path) end
   error(err)
  end
  if previous then os.remove(rollback) end
  finish(version.." installiert. Event Modulation Studio über die REAPER-Aktionsliste starten oder neu öffnen.")
 end
 local function next_file()
  local file=files[#bodies+1]
  if not file then installation(); return end
  request(source..file,function(data)
   assert(#data>100 and #data<1024*1024,"Ungültige Skriptdatei.")
   bodies[#bodies+1]=data
   next_file()
  end)
 end
 busy=true
 update_status="Event Modulation Studio wird geprüft …"
 request(channel.."?nocache="..os.time(),function(data)
  version=trim(data)
  assert(#version<40 and number_parts(version),"Ungültiger Versionskanal.")
  local installed=(installed_source() or ""):match("^%-%- Event Modulation Studio ([%w%.%-]+)") or ""
  if not newer(version,installed) then
   register()
   finish("Installierte Version ist aktuell: "..installed)
   return
  end
  source="https://raw.githubusercontent.com/wibem1/Composition-Studio/event-modulation-studio-"..version.."/experiments/event-modulation/"
  next_file()
 end)
end
