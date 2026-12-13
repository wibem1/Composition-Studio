-- Exercise the distributable installer against an existing, older Studio installation.
local R = reaper
local report = assert(os.getenv("EVENT_REALTIME_REPORT"))
local installed = assert(os.getenv("STUDIO_TEST_INSTALLED"))
local artifact = assert(os.getenv("STUDIO_TEST_ARTIFACT"))
local installer = assert(os.getenv("STUDIO_TEST_INSTALLER"))
local function read(path)
  local f = assert(io.open(path,"rb"))
  local data = f:read("*a")
  f:close()
  return data
end

local function finish(ok,text)
  local f=assert(io.open(report..".tmp","w"))
  f:write(ok and "PASS\n" or "FAIL\n",text,"\n")
  assert(f:close())
  assert(os.rename(report..".tmp",report))
end

local function run()
  local before=read(installed)
  assert(before:find("-- @version 1.9-test6",1,true),"Expected the currently published version")
  R.SetExtState("CompositionStudio","ActiveScriptPath",installed,true)
  local dialogs={}
  local installer_api=setmetatable({
    ShowMessageBox=function(message) dialogs[#dialogs+1]=message;return 0 end,
  },{__index=R})
  local env=setmetatable({reaper=installer_api},{__index=_G})
  assert(loadfile(installer,"t",env))()
  assert(#dialogs==1 and dialogs[1]:find("1.9-test7",1,true),table.concat(dialogs,"\n"))
  assert(read(installed)==read(artifact),"Installer did not install the verified runtime bytes")
  assert(read(installed..".backup")==before,"Prior runtime backup does not match")
  assert(R.ImGui_CreateContext,"ReaImGui failed to load into native REAPER")
  R.DeleteExtState("CompositionStudio","ActiveScriptPath",true)
  R.SetExtState("CompositionStudio","WindowOpen","1",true)
  local action=R.AddRemoveReaScript(true,0,installed,true)
  assert(action>0,"Installed Studio did not register as a REAPER action")
  R.Main_OnCommand(action,0)
  return action
end

local ok,result=xpcall(run,debug.traceback)
if not ok then
  finish(false,result)
else
  local start=R.time_precise()
  local function alive()
    if R.time_precise()-start<1 then
      R.defer(alive)
    else
      if R.GetExtState("CompositionStudio","ActiveScriptPath")~=installed then
        finish(false,"The installed Studio action did not initialise")
        return
      end
      local details=string.format("REAPER %s. Installed verified runtime and backed up 1.9-test6. Started action %d.",R.GetAppVersion(),result)
      local ok,err=xpcall(function()
        local probe=assert(loadfile(assert(os.getenv("STUDIO_TEST_RANGE_PROBE"))))()
        probe(assert(os.getenv("STUDIO_TEST_RANGE_SOURCE")),function(passed,range_result)
          finish(passed,details.."\n"..range_result)
        end)
      end,debug.traceback)
      if not ok then finish(false,err) end
    end
  end
  R.defer(alive)
end
