-- Comprehensive unit tests for Codex VST.lua and RVPS binding stabilization.
-- Run with: lua tests/vst.lua <tmp_dir>
local tmp = arg[1] or "/tmp/cs_vst_test"
os.execute("mkdir -p " .. tmp .. "/snapshots")

-- Minimal JSON encoder/decoder for isolated Lua tests (no REAPER runtime required)
local function esc(s)
  return (s:gsub('[\\"\n\r\t]', {['\\']='\\\\',['"']='\\"',['\n']='\\n',['\r']='\\r',['\t']='\\t'}))
end
local function encode(v)
  local t = type(v)
  if t == "nil" then return "null"
  elseif t == "boolean" or t == "number" then return tostring(v)
  elseif t == "string" then return '"' .. esc(v) .. '"'
  elseif t == "table" then
    local is_arr, n = true, 0
    for k in pairs(v) do
      if type(k) ~= "number" or k % 1 ~= 0 or k < 1 then is_arr = false; break end
      if k > n then n = k end
    end
    local parts = {}
    if is_arr and n == #v then
      for i = 1, n do parts[i] = encode(v[i]) end
      return "[" .. table.concat(parts, ",") .. "]"
    else
      for k, val in pairs(v) do
        parts[#parts + 1] = '"' .. esc(tostring(k)) .. '":' .. encode(val)
      end
      return "{" .. table.concat(parts, ",") .. "}"
    end
  end
  error("Cannot encode " .. t)
end

-- Simple JSON decoder for the structured test payloads (safe local test harness only)
local function decode(raw)
  -- Convert JSON literals to Lua table syntax carefully
  local i, len = 1, #raw
  local function ws() while i <= len and raw:sub(i,i):match("%s") do i = i + 1 end end
  local parse
  local function parse_str()
    i = i + 1
    local out = {}
    while i <= len do
      local c = raw:sub(i,i)
      if c == '"' then i = i + 1; return table.concat(out) end
      if c == '\\' then
        i = i + 1
        local e = raw:sub(i,i)
        out[#out+1] = ({n='\n',r='\r',t='\t',['"']='"',['\\']='\\'})[e] or e
      else
        out[#out+1] = c
      end
      i = i + 1
    end
    error("Unterminated string")
  end
  parse = function()
    ws()
    local c = raw:sub(i,i)
    if c == '"' then return parse_str()
    elseif c == '{' then
      i = i + 1; local o = {}; ws()
      if raw:sub(i,i) == '}' then i = i + 1; return o end
      while true do
        ws(); local k = parse_str(); ws(); assert(raw:sub(i,i)==':'); i = i + 1
        o[k] = parse(); ws()
        local d = raw:sub(i,i); i = i + 1
        if d == '}' then return o end
        assert(d == ',')
      end
    elseif c == '[' then
      i = i + 1; local a = {}; ws()
      if raw:sub(i,i) == ']' then i = i + 1; return a end
      while true do
        a[#a+1] = parse(); ws()
        local d = raw:sub(i,i); i = i + 1
        if d == ']' then return a end
        assert(d == ',')
      end
    elseif raw:sub(i,i+3) == "true" then i = i + 4; return true
    elseif raw:sub(i,i+4) == "false" then i = i + 5; return false
    elseif raw:sub(i,i+3) == "null" then i = i + 4; return nil
    else
      local num = raw:match("^-?%d+%.?%d*[eE]?[+-]?%d*", i)
      assert(num and #num > 0, "Bad JSON at " .. i)
      i = i + #num
      return tonumber(num)
    end
  end
  return parse()
end

-- Mock REAPER API with Master track, regular tracks, FX container, nested FX, and duplicate plugins
local play_state = 0
local fail_param = nil
local undo_blocks = {}

local function make_fx(guid, name, ident, is_inst, params, preset, is_container, children)
  return {
    guid = guid, name = name, ident = ident, is_inst = is_inst,
    enabled = true, offline = false, params = params, preset = preset or "Init",
    presetIdx = 0, presetCount = 3, is_container = is_container or false,
    children = children or {},
  }
end

local function make_params(n, prefix)
  local p = {}
  for i = 0, n - 1 do
    p[i] = { name = (prefix or "Param") .. " " .. i, val = (i % 10) / 10, min = 0, max = 1, mid = 0.5, step = 0.01 }
  end
  return p
end

local tracks = {
  master = {
    name = "Master", guid = "MASTER",
    fx = {
      [0] = make_fx("{FX-M0}", "VST3: ValhallaRoom (Valhalla DSP, LLC)", "ValhallaRoom.vst3", false, make_params(14, "Reverb"), "Large Hall"),
    }
  },
  {
    name = "Bass", guid = "{T-1}",
    fx = {
      [0] = make_fx("{FX-1}", "VST3i: Revolt Patchable Synth (Warsaw Wave)", "RevoltPatchableSynth.vst3", true, make_params(20, "RVPS"), "Singing Wood_v2"),
      [1] = make_fx("{FX-C1}", "Container", "Container", false, make_params(2, "Container"), "", true, {
        [0] = make_fx("{FX-NEST}", "AU: ValhallaDelay (Valhalla DSP, LLC)", "ValhallaDelay.component", false, make_params(8, "Delay"), "Tape"),
      }),
    }
  },
  {
    name = "Keys A", guid = "{T-2}",
    fx = {
      [0] = make_fx("{FX-2}", "VST3i: Revolt Patchable Synth (Warsaw Wave)", "RevoltPatchableSynth.vst3", true, make_params(20, "RVPS"), "Liquid Copper_v2"),
    }
  },
  {
    name = "Drums", guid = "{T-3}",
    fx = {
      [0] = make_fx("{FX-3}", "VST3i: Battery 4 (Native Instruments)", "Battery 4.vst3", true, make_params(128, "Cell"), "Soulesque"),
    }
  },
}

local function find_fx_obj(track, fx)
  if fx >= 0x2000000 then
    local c = track.fx[fx - 0x2000000]
    return c
  end
  return track.fx[fx] or (track.fx[1] and track.fx[1].children and track.fx[1].children[fx - 100])
end

-- Assign unique virtual indices for nested container items
local nested_map = { [100] = tracks[1].fx[1].children[0] }
local function get_fx(track, fx)
  if track.fx[fx] then return track.fx[fx] end
  if fx >= 0x2000000 then return track.fx[fx - 0x2000000] end
  return nested_map[fx]
end

local R = {
  GetPlayState = function() return play_state end,
  GetMasterTrack = function() return tracks.master end,
  CountTracks = function() return #tracks end,
  GetTrack = function(_, i) return tracks[i + 1] end,
  GetTrackName = function(t) return true, t.name end,
  GetTrackGUID = function(t) return t.guid end,
  TrackFX_GetCount = function(t) local c = 0; while t.fx[c] do c = c + 1 end; return c end,
  TrackFX_GetFXName = function(t, fx) local o = get_fx(t, fx); return o ~= nil, o and o.name or "" end,
  TrackFX_GetFXGUID = function(t, fx) local o = get_fx(t, fx); return o and o.guid or "" end,
  TrackFX_GetEnabled = function(t, fx) local o = get_fx(t, fx); return o and o.enabled or false end,
  TrackFX_GetOffline = function(t, fx) local o = get_fx(t, fx); return o and o.offline or false end,
  TrackFX_GetNumParams = function(t, fx)
    local o = get_fx(t, fx); if not o then return 0 end
    local c = 0; while o.params[c] do c = c + 1 end; return c
  end,
  TrackFX_GetParamName = function(t, fx, p)
    local o = get_fx(t, fx); return o and o.params[p] ~= nil, o and o.params[p] and o.params[p].name or ""
  end,
  TrackFX_GetParam = function(t, fx, p)
    local pr = get_fx(t, fx).params[p]; return pr.val, pr.min, pr.max
  end,
  TrackFX_GetParamEx = function(t, fx, p)
    local pr = get_fx(t, fx).params[p]; return pr.val, pr.min, pr.max, pr.mid
  end,
  TrackFX_GetParamNormalized = function(t, fx, p) return get_fx(t, fx).params[p].val end,
  TrackFX_SetParamNormalized = function(t, fx, p, v)
    if fail_param == p then return false end
    local pr = get_fx(t, fx).params[p]
    if not pr or v < 0 or v > 1 then return false end
    pr.val = v
    return true
  end,
  TrackFX_GetFormattedParamValue = function(t, fx, p)
    return true, string.format("%.1f %%", get_fx(t, fx).params[p].val * 100)
  end,
  TrackFX_GetParameterStepSizes = function(t, fx, p)
    local pr = get_fx(t, fx).params[p]; return true, pr.step, pr.step, pr.step * 5, false
  end,
  TrackFX_GetNamedConfigParm = function(t, fx, key)
    local o = get_fx(t, fx)
    if not o then return false, "" end
    if key == "fx_ident" then return true, o.ident end
    if key == "is_instrument" then return true, o.is_inst and "1" or "0" end
    if key == "fx_type" then return true, o.is_container and "Container" or "FX" end
    if key == "container_count" then return true, tostring(#o.children + (o.children[0] and 1 or 0)) end
    if key == "container_item.0" and o.is_container then return true, "100" end
    if key:match("^param%.%d+%.ident$") then return true, "p_" .. key:match("%d+") end
    return false, ""
  end,
  TrackFX_GetPreset = function(t, fx) local o = get_fx(t, fx); return o and o.preset ~= "", o and o.preset or "" end,
  TrackFX_GetPresetIndex = function(t, fx) local o = get_fx(t, fx); return o.presetIdx, o.presetCount end,
  TrackFX_SetPreset = function(t, fx, name)
    local o = get_fx(t, fx)
    if name == "Missing" then return false end
    o.preset = name; return true
  end,
  TrackFX_SetPresetByIndex = function(t, fx, idx)
    local o = get_fx(t, fx)
    if idx < 0 or idx >= o.presetCount then return false end
    o.presetIdx = idx; o.preset = "Preset #" .. idx; return true
  end,
  RecursiveCreateDirectory = function() end,
  Undo_BeginBlock2 = function() undo_blocks[#undo_blocks + 1] = "begin" end,
  Undo_EndBlock2 = function(_, lbl) undo_blocks[#undo_blocks + 1] = "end:" .. lbl end,
  UpdateArrange = function() end,
}

local W
W = {
  records = {},
  encode = encode,
  offer = function(_, payload, meta)
    local r = { payload = payload, meta = meta, state = "ready" }
    W.records[#W.records + 1] = r
    return r
  end,
}

local vst = dofile("Codex VST.lua")(R, W, decode, tmp .. "/")

-- 1. Plugin discovery (Master + tracks + Container + nested AU)
local inv = vst.list_plugins({})
assert(inv.total == 6, "Expected 6 plugins (Master + 3 tracks + Container + nested AU), got " .. inv.total)
assert(inv.plugins[1].isMaster and inv.plugins[1].vendor == "Valhalla DSP, LLC")
local nested_found = false
for _, p in ipairs(inv.plugins) do
  if p.fxGuid == "{FX-NEST}" and p.parentContainerGuid == "{FX-C1}" and p.format == "AU" then
    nested_found = true
  end
end
assert(nested_found, "Nested AU plugin inside Container must be discovered")

-- 2. Filtering & pagination
local rvps_list = vst.list_plugins({ search = "revolt", isInstrument = true })
assert(rvps_list.total == 2, "Should find both duplicate RVPS instances")
local paged = vst.list_plugins({ offset = 1, limit = 2 })
assert(#paged.plugins == 2 and paged.nextOffset == 3)

-- 3. Parameter query, search & pagination on large plugin (Battery 4: 128 params)
local params = vst.list_parameters({ trackGuid = "{T-3}", fxGuid = "{FX-3}", offset = 10, limit = 15 })
assert(params.totalParams == 128 and #params.parameters == 15 and params.nextOffset == 25)
assert(params.parameters[1].index == 10 and params.parameters[1].formatted ~= "")
assert(#params.snapshotHash == 8)

-- 4. Stale / removed GUID rejection
assert(not pcall(vst.list_parameters, { trackGuid = "{T-99}", fxGuid = "{FX-1}" }))
assert(not pcall(vst.list_parameters, { trackGuid = "{T-1}", fxGuid = "{FX-DEAD}" }))

-- 5. Snapshot save & diff
local s1 = vst.snapshot_plugin({ trackGuid = "{T-1}", fxGuid = "{FX-1}", snapshotId = "snap_before_01" })
assert(s1.snapshotId == "snap_before_01" and s1.paramCount == 20)

-- 6. Single, batch & relative parameter proposal + apply + Undo
vst.offer_param_changes({
  trackGuid = "{T-1}", fxGuid = "{FX-1}",
  changes = {
    { index = 0, value = 0.75, mode = "absolute" },
    { index = 1, value = 0.25, mode = "relative" },
  },
  requestId = "11111111111111111111111111111111",
}, "proj1")
assert(vst.apply(W.records[#W.records]))
assert(math.abs(tracks[1].fx[0].params[0].val - 0.75) < 1e-6)
assert(math.abs(tracks[1].fx[0].params[1].val - 0.35) < 1e-6)
assert(undo_blocks[#undo_blocks]:find("VST"))

-- 7. Diff snapshot against live state
local d = vst.diff_snapshots({ snapshotA = "snap_before_01", live = true })
assert(d.changedCount == 2)

-- 8. Invalid values rejected
assert(not pcall(vst.offer_param_changes, {
  trackGuid = "{T-1}", fxGuid = "{FX-1}",
  changes = { { index = 0, value = 1.5, mode = "absolute" } },
}, "proj1"))
assert(not pcall(vst.offer_param_changes, {
  trackGuid = "{T-1}", fxGuid = "{FX-1}",
  changes = { { index = 999, value = 0.5 } },
}, "proj1"))
assert(not pcall(vst.offer_param_changes, {
  trackGuid = "{T-1}", fxGuid = "{FX-1}",
  changes = { { index = 0, value = 0/0 } },
}, "proj1"))

-- 9. Rollback on mid-batch failure
fail_param = 3
vst.offer_param_changes({
  trackGuid = "{T-1}", fxGuid = "{FX-1}",
  changes = {
    { index = 2, value = 0.99 },
    { index = 3, value = 0.88 },
  },
  requestId = "22222222222222222222222222222222",
}, "proj1")
local orig_p2 = tracks[1].fx[0].params[2].val
assert(not pcall(vst.apply, W.records[#W.records]))
assert(math.abs(tracks[1].fx[0].params[2].val - orig_p2) < 1e-6, "Rollback must restore param 2")
fail_param = nil

-- 10. Snapshot restore
vst.offer_restore_snapshot({ snapshotId = "snap_before_01", requestId = "33333333333333333333333333333333" }, "proj1")
assert(vst.apply(W.records[#W.records]))
assert(math.abs(tracks[1].fx[0].params[0].val - 0.0) < 1e-6)

-- 11. Preset query & switch
local pr = vst.list_presets({ trackGuid = "{T-1}", fxGuid = "{FX-1}" })
assert(pr.currentPreset == "Singing Wood_v2" and pr.presetCount == 3)
vst.offer_preset_change({ trackGuid = "{T-1}", fxGuid = "{FX-1}", presetName = "Liquid Copper_v2", requestId = "44444444444444444444444444444444" }, "proj1")
assert(vst.apply(W.records[#W.records]))
assert(tracks[1].fx[0].preset == "Liquid Copper_v2")

-- 12. RVPS binding stabilization tests (exact, stale prefix -> rebind_candidate, duplicate -> ambiguous, missing_live, stale_fx_missing, rebind_rvps)
local ext = {
  WorkflowProjectIdV1 = "p1",
  ["RVPS1:t1"] = encode({ trackGuid = "t1", itemGuid = "i1", proposalId = "a", fxGuid = "fx1", instance = "CS Bass", instanceId = "old.1", session = "oldS" }),
  ["RVPS1:t2"] = encode({ trackGuid = "t2", itemGuid = "i2", proposalId = "a", fxGuid = "fx2", instance = "CS E-Piano", instanceId = "old.2", session = "oldS" }),
  ["RVPS1:t3"] = encode({ trackGuid = "t3", itemGuid = "i3", proposalId = "a", fxGuid = "fx3", instance = "CS Ghost", instanceId = "old.3", session = "oldS" }),
  ["RVPS1:t4"] = encode({ trackGuid = "t4", itemGuid = "i4", proposalId = "a", fxGuid = "fx_gone", instance = "CS Gone", instanceId = "old.4", session = "oldS" }),
}
local rTracks = {
  { name = "Bass", guid = "t1", item = "i1", fx = "fx1" },
  { name = "E-Piano", guid = "t2", item = "i2", fx = "fx2" },
  { name = "Ghost", guid = "t3", item = "i3", fx = "fx3" },
  { name = "Gone", guid = "t4", item = "i4", fx = "fx_other" },
}
local RR = {
  GetProjExtState = function(_, _, k) return 1, ext[k] or "" end,
  SetProjExtState = function(_, _, k, v) ext[k] = v end,
  CountTracks = function() return #rTracks end,
  GetTrack = function(_, i) return rTracks[i + 1] end,
  GetTrackName = function(t) return true, t.name end,
  GetTrackGUID = function(t) return t.guid end,
  TrackFX_GetCount = function() return 1 end,
  TrackFX_GetFXGUID = function(t) return t.fx end,
  CountTrackMediaItems = function() return 1 end,
  CountTakes = function() return 1 end,
  GetTrackMediaItem = function(t) return t end,
  GetActiveTake = function(t) return t end,
  TakeIsMIDI = function() return true end,
  GetSetMediaItemInfo_String = function(t) return true, t.item end,
  MIDI_CountEvts = function() return 1, 1, 0 end,
  GetPlayState = function() return 0 end,
}
local RW = { records = {}, encode = encode }
local revolt = dofile("Codex Revolt.lua")(RR, RW, decode, function(_, p) return p or 0 end)
local live = {
  { name = "CS Bass", id = "new.1" },
  { name = "CS Bass", id = "new.4" }, -- duplicate name => ambiguous!
  { name = "CS E-Piano", id = "new.2" }, -- unique name => rebind_candidate!
}
local res = revolt.resolve_bindings(live)
local by_t = {}
for _, b in ipairs(res) do by_t[b.trackGuid] = b end
assert(by_t.t1.status == "ambiguous" and #by_t.t1.candidates == 2)
assert(by_t.t2.status == "rebind_candidate" and #by_t.t2.candidates == 1 and by_t.t2.candidates[1].id == "new.2")
assert(by_t.t3.status == "missing_live")
assert(by_t.t4.status == "stale_fx_missing")

-- Explicit rebind succeeds for valid live ID and sets bound_live
assert(revolt.run({ command = "rebind_rvps", trackGuid = "t2", itemGuid = "i2", proposalId = "a", fxGuid = "fx2", instance = "CS E-Piano", instanceId = "new.2", live = live }, "newS") == "rebound")
local res2 = revolt.resolve_bindings(live)
for _, b in ipairs(res2) do
  if b.trackGuid == "t2" then assert(b.status == "bound_live" and b.storedInstanceId == "new.2") end
end

print("PASS: All 12 universal VST, Container/AU, Snapshot, Diff, Undo/Rollback, Preset & RVPS Binding Stabilization tests passed!")
