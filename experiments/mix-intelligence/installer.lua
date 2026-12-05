local R=reaper
local TITLE="Mix Intelligence "..VERSION
local NS="MixIntelligencePrototype"
local function read(path)
  local file=io.open(path,"rb")
  if not file then return nil end
  local data=file:read("*a")
  file:close()
  return data
end
local function rank(v)
  local a,b,c,t=v:match("^(%d+)%.(%d+)%.(%d+)%-test(%d+)$")
  if not a then return 0 end
  return ((tonumber(a)*1000+tonumber(b))*1000+tonumber(c))*1000+tonumber(t)
end
local function install()
  assert(R.GetExtState(NS,"lock")=="","Mix Intelligence vor dem Update schließen.")
  local root=R.GetResourcePath()
  local scripts=root.."/Scripts/Mix Intelligence"
  local effects=root.."/Effects/Mix Intelligence/"..VERSION
  local target=scripts.."/Mix Intelligence.lua"
  local previous=read(target)
  if previous then
    local old=previous:match("^%-%- Mix Intelligence package ([^\r\n]+)")
    assert(old,"Am Ziel liegt ein nicht vom Installer verwaltetes Skript.")
    assert(rank(VERSION)>=rank(old),"Eine neuere Version ist bereits installiert.")
  end
  if R.ShowMessageBox("Mix Intelligence in REAPER installieren oder aktualisieren?",TITLE,4)~=6 then return end
  R.RecursiveCreateDirectory(scripts,0)
  R.RecursiveCreateDirectory(effects,0)
  local created={}
  local tmp=target..".installing"
  local backup=target..".rollback"
  local renamed=false
  local replaced=false
  local function write(path,data)
    local file=assert(io.open(path,"wb"))
    local ok,err=file:write(data)
    local closed,close_err=file:close()
    assert(ok and closed,err or close_err)
  end
  local ok,err=xpcall(function()
    assert(not read(backup) and not read(tmp),"Vorherige Installation hinterließ eine Sicherung. Zielordner prüfen.")
    for name,data in pairs(EFFECTS) do
      local path=effects.."/"..name
      local existing=read(path)
      if existing then assert(existing==data,"Bestehende Effektdatei weicht vom Paket ab: "..name)
      else
        created[#created+1]=path
        write(path,data)
      end
    end
    if previous~=LAUNCHER then
      created[#created+1]=tmp
      write(tmp,LAUNCHER)
      if previous then assert(os.rename(target,backup)); renamed=true end
      assert(os.rename(tmp,target)); replaced=true
    end
    assert(R.AddRemoveReaScript(true,0,target,true)>0,"REAPER konnte die Aktion nicht registrieren.")
  end,debug.traceback)
  if not ok then
    if replaced then os.remove(target) end
    if renamed and not os.rename(backup,target) then
      err=err.."\nVorige Fassung liegt unter "..backup
    end
    for _,path in ipairs(created) do os.remove(path) end
    error(err,0)
  end
  if renamed then os.remove(backup) end
  R.ShowMessageBox("Installiert. In der Aktionsliste nach „Mix Intelligence“ suchen.",TITLE,0)
end
local ok,err=xpcall(install,debug.traceback)
if not ok then R.ShowMessageBox(err,TITLE,0) end
