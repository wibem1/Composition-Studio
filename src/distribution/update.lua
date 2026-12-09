local update_job=nil
local function fetch_update(url,raw)
 local tmp,code=temp_path(".lua"),temp_path(".code")
 local headers={"Cache-Control: no-cache","Pragma: no-cache"}
 if raw then headers[#headers+1]="Accept: application/vnd.github.raw+json" end
 local script
 if IS_WINDOWS then
  script=windows_curl_script(nil,nil,tmp,code,headers,url,20)
  if not script or not ps_launch(script,true) then if script then os.remove(script) end; return nil end
 else
  local cmd="/usr/bin/curl -sS -L --connect-timeout 10 --max-time 20"
  for _,h in ipairs(headers) do cmd=cmd.." -H "..shell_quote(h) end
  cmd=cmd.." -o "..shell_quote(tmp).." -w '%{http_code}' "..shell_quote(url).." > "..shell_quote(code..".pending").."; mv "..shell_quote(code..".pending").." "..shell_quote(code)
  script=unix_launch_script(cmd)
  if not script then return nil end
 end
 return {rs=tmp,cd=code,script=script,deadline=reaper.time_precise()+30}
end
local function install_update()
 if busy then
  reaper.ShowMessageBox(update_job and "Das Update läuft bereits. Bitte auf die Abschlussmeldung warten." or "Es läuft noch ein Auftrag. Bitte dessen Abschluss abwarten oder das Studio schließen und erneut öffnen.",SCRIPT_NAME.." – Update",0)
  return
 end
 busy=true; update_status="Update wird geladen …"
 update_job=fetch_update(UPDATE_URL.."?version_check="..os.time(),false)
 if not update_job then
  busy=false;update_status="Update-Prozess konnte nicht gestartet werden."
  reaper.ShowMessageBox(update_status,SCRIPT_NAME.." – Update",0)
 end
end
local function complete_update(status,fresh)
 local rv=fresh and fresh:match("%-%- @version%s+([%w%.%-]+)") or nil
 if status~="200" or not fresh or #fresh<1000 then
  update_status="Update fehlgeschlagen (HTTP "..tostring(status)..")."
  busy=false
  return
 end
 if not rv or not fresh:find('local SCRIPT_NAME="Composition Studio"',1,true) then
  update_status="Update abgebrochen: heruntergeladene Datei ist ungültig."
  busy=false
  return
 end
 if rv==VERSION then
  update_status="Bereits aktuell: "..VERSION
  busy=false
  return
 end
 if not version_is_newer(rv,VERSION) then
  update_status="Kein neueres Update verfügbar. Lokal: "..VERSION..", GitHub: "..rv
  busy=false
  return
 end

 local compiled,syntax_error=load(fresh,"@Composition Studio update","t")
 if not compiled then
  update_status="Update abgebrochen: Lua-Syntaxfehler: "..tostring(syntax_error)
  busy=false
  return
 end

 local previous=read_file(SCRIPT_PATH)
 local staged=SCRIPT_PATH..".pending"
 if not previous or not write_file(SCRIPT_PATH..".backup",previous) or not write_file(staged,fresh) or read_file(staged)~=fresh then
  os.remove(staged); update_status="Update konnte nicht sicher vorbereitet werden."; busy=false; return
 end
 -- Windows cannot rename over an existing file; retain the original until staging passes.
 local rollback=SCRIPT_PATH..".rollback"
 os.remove(rollback)
 local moved=os.rename(SCRIPT_PATH,rollback)
 local installed=moved and os.rename(staged,SCRIPT_PATH)
 if not installed then
  if moved then os.rename(rollback,SCRIPT_PATH) end
  os.remove(staged); update_status="Update fehlgeschlagen; Rückfallkopie: "..SCRIPT_PATH..".backup"; busy=false; return
 end
 os.remove(rollback)
 update_status="Update auf "..rv.." installiert. Neustart …"
 restarting=true; open=false; busy=false
 reaper.SetExtState(EXT_SECTION,WINDOW_STATE_KEY,"1",true)
 reaper.defer(function()
  local ok,e=pcall(dofile,SCRIPT_PATH)
  if not ok then
   -- Keep the failed build for diagnosis and restore the verified original bytes.
   local failed=SCRIPT_PATH..".failed-update"
   os.remove(failed)
   local restored=false
   if write_file(staged,previous) and read_file(staged)==previous and os.rename(SCRIPT_PATH,failed) then
    restored=os.rename(staged,SCRIPT_PATH) and true or false
    if not restored then os.rename(failed,SCRIPT_PATH) end
   end
   reaper.SetExtState(EXT_SECTION,WINDOW_STATE_KEY,"0",true)
   reaper.ShowMessageBox("Die neue Version konnte nicht starten: "..tostring(e)..
    (restored and "\nDie vorherige Version wurde wiederhergestellt. Bitte das Skript erneut starten." or "\nSicherung: "..SCRIPT_PATH..".backup"),SCRIPT_NAME,0)
  end
 end)
end

local function poll_update()
 local j=update_job; if not j then return end
 local status=read_file(j.cd)
 if not status and reaper.time_precise()<j.deadline then return end
 local fresh=read_file(j.rs); os.remove(j.rs); os.remove(j.cd)
 update_job=nil
 local remote_version=fresh and fresh:match("%-%- @version%s+([%w%.%-]+)") or nil
 -- A valid but stale CDN response must not suppress the independent API check.
 if (trim(status)~="200" or not remote_version or not version_is_newer(remote_version,VERSION)) and not j.fallback then
  update_job=fetch_update("https://api.github.com/repos/wibem1/Composition-Studio/contents/Composition%20Studio.lua?ref=main&nocache="..os.time(),true)
  if update_job then update_job.fallback=true; return end
 end
 complete_update(trim(status)=="" and "TIMEOUT" or trim(status),fresh)
 if not restarting then reaper.ShowMessageBox(update_status,SCRIPT_NAME.." – Update",0) end
end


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
  local previous=read_file(path)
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
  local installed=(read_file(path) or ""):match("^%-%- Event Modulation Studio ([%w%.%-]+)") or ""
  if not newer(version,installed) then
   register()
   finish("Installierte Version ist aktuell: "..installed)
   return
  end
  source="https://raw.githubusercontent.com/wibem1/Composition-Studio/event-modulation-studio-"..version.."/experiments/event-modulation/"
  next_file()
 end)
end
