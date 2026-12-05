-- Mix Intelligence 0.3.0-test1
local R=reaper
local dir=debug.getinfo(1,"S").source:sub(2):match("^(.*[/\\])")
local core=dofile(dir.."core.lua")
local receiver=dofile(dir.."receiver.lua")
local controller=dofile(dir.."controller.lua")
local verify=dofile(dir.."verify.lua")
local NS="MixIntelligencePrototype"
local TITLE="Mix Intelligence "..controller.version
local DOWNLOAD="https://github.com/wibem1/Composition-Studio/releases?q=mix-intelligence&expanded=true"

local function message(s) R.ShowMessageBox(s,TITLE,0) end
if R.GetExtState(NS,"lock")~="" then message("Mix Intelligence läuft bereits."); return end
local project=R.EnumProjects(-1,"")
local token=math.floor(R.time_precise()*1000)%1048575+1
R.SetExtState(NS,"lock",tostring(token),false)

local c,cursor,first,last
local phase="setup"
local tracks,protected={},{}
local owned_play,closed,pressed=false,false,false
local page,per_page=1,7
local start_time,last_position,playing_since,pending_play,ending_since
local audition=true
local function active() return R.EnumProjects(-1,"")==project end
local function stop()
  pending_play=nil
  if owned_play and R.ValidatePtr(project,"ReaProject*") then R.OnStopButtonEx(project) end
  owned_play=false
end
local function cleanup()
  if closed then return end
  closed=true
  stop()
  if c and c.phase~="committed" and not c:rollback() then
    message("Rücknahme unvollständig. Mix-Intelligence-Effekte im Projekt prüfen.")
  end
  if cursor and active() then R.SetEditCurPos2(project,cursor,false,false) end
  if R.GetExtState(NS,"lock")==tostring(token) then R.DeleteExtState(NS,"lock",false) end
  gfx.quit()
end
R.atexit(cleanup)

local function must(ok,value)
  if not ok then error(value or "Mix Intelligence wurde angehalten.",0) end
  return value
end
local function begin(position)
  pending_play={position=position,when=R.time_precise()+0.12}
  last_position,playing_since,ending_since=nil,nil,nil
end
local function start_pending()
  if not pending_play or R.time_precise()<pending_play.when then return end
  if R.GetPlayState()~=0 then error("Wiedergabe vor dem Start unterbrochen.",0) end
  R.SetEditCurPos2(project,pending_play.position,false,false)
  R.OnPlayButtonEx(project)
  owned_play=true
  start_time=R.time_precise()
  pending_play=nil
end
local function start()
  if R.GetPlayState()~=0 or R.GetSetRepeat(-1)~=0 then
    message("Wiedergabe stoppen und Wiederholung ausschalten."); return
  end
  first,last=R.GetSet_LoopTimeRange2(project,false,false,0,0,false)
  if last<=first then
    local playable_end=R.GetProjectLength(project)-0.4
    local duration=math.min(12,playable_end)
    first=math.max(0,math.min(R.GetCursorPositionEx(project),playable_end-duration))
    last=first+duration
  end
  if first<0 or last-first<3 or last-first>60 then
    message("Einen spielbaren Zeitbereich zwischen 3 und 60 Sekunden wählen."); return
  end
  local n=0
  for _ in pairs(protected) do n=n+1 end
  if #tracks<2 or n>=#tracks or #tracks>32 then
    message("2 bis 32 Spuren auswählen und mindestens eine zur Korrektur freigeben."); return
  end
  if R.CountSelectedTracks(project)~=#tracks then
    message("Die Spurauswahl hat sich geändert. Mix Intelligence neu öffnen."); return
  end
  for i,t in ipairs(tracks) do
    if R.GetSelectedTrack(project,i-1)~=t.ptr then
      message("Die Spurauswahl hat sich geändert. Mix Intelligence neu öffnen."); return
    end
  end
  cursor=R.GetCursorPositionEx(project)
  c=controller.new(R,core,receiver,project,tracks,protected,token,first,last)
  must(c:prepare())
  phase="measure"
  begin(math.max(0,first-0.35))
end

local function label(x,y,s,size)
  gfx.set(0.10,0.14,0.20)
  gfx.setfont(1,"Arial",size or 18)
  gfx.x,gfx.y=x,y
  gfx.drawstr(s,0,gfx.w-16,gfx.h)
end
local click
local function button(x,y,w,s,action,selected)
  local hover=gfx.mouse_x>=x and gfx.mouse_x<x+w and gfx.mouse_y>=y and gfx.mouse_y<y+36
  if selected then gfx.set(0.68,0.83,0.99)
  elseif hover then gfx.set(0.81,0.88,0.96)
  else gfx.set(0.88,0.91,0.95) end
  gfx.rect(x,y,w,36,1)
  label(x+9,y+7,s,17)
  if hover and click then return action end
end
local function update()
  if R.CF_ShellExecute then R.CF_ShellExecute(DOWNLOAD)
  else message("Aktuellen Installer herunterladen und als ReaScript ausführen:\n\n"..DOWNLOAD) end
end
local function setup()
  label(18,53,"Gesamtmix analysieren · Spurschutz optional")
  local from=(page-1)*per_page+1
  for i=from,math.min(#tracks,from+per_page-1) do
    local t=tracks[i]
    local selected=protected[t.id]
    local action=button(18,84+(i-from)*39,gfx.w-38,(selected and "✓  " or "○  ")..t.name,function()
      protected[t.id]=not selected and true or nil
    end,selected)
    if action then return action end
  end
  if #tracks<2 then label(18,90,"Mindestens zwei Spuren auswählen und das Skript neu öffnen.") end
  if page>1 then
    local action=button(18,362,105,"Zurück",function() page=page-1 end)
    if action then return action end
  end
  if from+per_page<=#tracks then
    local action=button(132,362,105,"Weiter",function() page=page+1 end)
    if action then return action end
  end
  label(18,416,"Optional einen Zeitbereich markieren. Sonst ab Abspielcursor messen.",17)
  return button(18,451,196,"Mix analysieren",start)
    or button(225,451,145,"Update",update)
end
local function measure()
  local heading=c.attempt and ("Kontrollmessung "..c.attempt.." von maximal 3") or "Original wird gemessen"
  label(18,63,heading,22)
  label(18,109,"Der gewählte Ausschnitt wird automatisch wiederholt.")
  local cancel=button(18,155,145,"Abbrechen",cleanup)
  if cancel then return cancel end
  if pending_play then return end
  local now=R.time_precise()
  if ending_since then
    if now-ending_since<0.12 then return end
    local next_phase=must(c:finish(verify.compare))
    if next_phase=="measure" then begin(math.max(0,first-0.35))
    elseif next_phase=="preview" then phase="preview"
    else return function() message(c.reason or "Keine geeignete Korrektur berechnet."); cleanup() end end
    return
  end
  local elapsed=now-start_time
  local state=R.GetPlayState()
  local position=R.GetPlayPositionEx(project)
  if state~=1 then
    if playing_since or elapsed>1.5 then error("Wiedergabe unterbrochen.",0) end
    return
  end
  playing_since=true
  if last_position and (position<last_position-0.03 or position-last_position>0.6) then
    error("Wiedergabeposition gesprungen.",0)
  end
  last_position=position
  if elapsed>last-first+5 then error("Zeitlimit bei der Messung überschritten.",0) end
  must(c:poll(position))
  if position<last+0.25 then return end
  stop()
  ending_since=now
end
local function preview()
  must(c:validate())
  if owned_play and (R.GetPlayPositionEx(project)>=last
    or (R.GetPlayState()~=1 and R.time_precise()-start_time>0.5)) then stop() end
  label(18,58,"A/B-Vergleich mit geschätztem Lautheitsabgleich",21)
  label(18,105,("Pegelunterschied vor Abgleich: %.1f dB"):format(math.abs(c.best.match)))
  label(18,142,"A oder B spielt denselben Ausschnitt ab. Die Leertaste stoppt die Wiedergabe.")
  label(18,183,"Die Übernahme speichert die Korrektur ohne Vorschau-Pegelabgleich.")
  label(18,217,"Das Projekt wird erst beim manuellen Speichern gespeichert.")
  local function listen(corrected)
    if R.GetPlayState()~=0 and not owned_play then message("Wiedergabe in REAPER stoppen."); return end
    stop()
    must(c:ab(corrected))
    audition=corrected
    begin(first)
  end
  return button(18,274,153,"A · Original",function() listen(false) end,not audition)
    or button(181,274,153,"B · Korrektur",function() listen(true) end,audition)
    or button(18,338,153,"Übernehmen",function()
      stop()
      must(c:commit())
      cleanup()
    end)
    or button(181,338,153,"Verwerfen",cleanup)
end

for i=0,R.CountSelectedTracks(project)-1 do
  local ptr=R.GetSelectedTrack(project,i)
  local _,name=R.GetTrackName(ptr)
  tracks[#tracks+1]={ptr=ptr,id=R.GetTrackGUID(ptr),name=name}
end
gfx.init(TITLE,720,510)
local function tick()
  local ok,err=xpcall(function()
    if not active() then error("REAPER-Projekt gewechselt.",0) end
    if R.GetExtState(NS,"lock")~=tostring(token) then error("Mix-Intelligence-Sitzung verloren.",0) end
    local key=gfx.getchar()
    if key<0 or key==27 then cleanup(); return end
    if key==32 and phase=="preview" then stop() end
    start_pending()
    local down=gfx.mouse_cap&1==1
    click,pressed=down and not pressed,down
    gfx.set(0.97,0.98,1); gfx.rect(0,0,gfx.w,gfx.h,1)
    label(18,13,TITLE,24)
    local action
    if phase=="setup" then action=setup()
    elseif phase=="measure" then action=measure()
    else action=preview() end
    if not closed then gfx.update() end
    if action then action() end
  end,debug.traceback)
  if not ok then cleanup(); message(err:match("^[^\n]+") or err) end
  if not closed then R.defer(tick) end
end
R.defer(tick)
