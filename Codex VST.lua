-- Universal VST/VST3/AU/CLAP/JS interface for REAPER via Composition Studio Bridge.
-- All mutating actions require Studio proposal approval and run inside Undo blocks with rollback.
return function(R, W, decode, root)
  local M = {}
  local SNAP_DIR = (root or "") .. "snapshots/"
  local CONTAINER_FLAG = 0x2000000

  local function trim(s)
    return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", ""))
  end

  local function parse_fx_name(full)
    local s = trim(full)
    local fmt, rest = s:match("^([%w]+i?):%s*(.+)$")
    local is_inst = false
    if fmt then
      is_inst = fmt:sub(-1) == "i"
      fmt = is_inst and fmt:sub(1, -2) or fmt
    else
      fmt = "UNKNOWN"
      rest = s
    end
    local rest_no_ch = trim(rest:gsub("%s*%([%d%-]+%s+[Oo][Uu][Tt]%)%s*$", ""):gsub("%s*%([%d%-]+%s+[Cc][Hh]%)%s*$", ""))
    local vendor = rest_no_ch:match("%(([^%(%)]+)%)%s*$")
    local clean = vendor and trim(rest_no_ch:gsub("%s*%([^%(%)]+%)%s*$", "")) or rest_no_ch
    return clean, vendor or "", fmt, is_inst
  end

  local function sanitize_utf8(s)
    if type(s) ~= "string" then return "" end
    if utf8.len(s) then return s end
    local out = {}
    local i, len = 1, #s
    while i <= len do
      local b = s:byte(i)
      if b < 0x80 then
        out[#out + 1] = string.char(b); i = i + 1
      elseif b >= 0xC2 and b <= 0xDF and i + 1 <= len then
        local b2 = s:byte(i + 1)
        if b2 >= 0x80 and b2 <= 0xBF then
          out[#out + 1] = s:sub(i, i + 1); i = i + 2
        else
          out[#out + 1] = "?"; i = i + 1
        end
      elseif b >= 0xE0 and b <= 0xEF and i + 2 <= len then
        local b2, b3 = s:byte(i + 1), s:byte(i + 2)
        if b2 >= 0x80 and b2 <= 0xBF and b3 >= 0x80 and b3 <= 0xBF then
          out[#out + 1] = s:sub(i, i + 2); i = i + 3
        else
          out[#out + 1] = "?"; i = i + 1
        end
      else
        out[#out + 1] = "?"; i = i + 1
      end
    end
    return table.concat(out)
  end

  local function fx_ident(track, fx)
    if not R.TrackFX_GetNamedConfigParm then return "" end
    local ok, ident = R.TrackFX_GetNamedConfigParm(track, fx, "fx_ident")
    return (ok and type(ident) == "string") and ident or ""
  end

  local function is_instrument(track, fx, parsed_inst)
    if R.TrackFX_GetNamedConfigParm then
      local ok, val = R.TrackFX_GetNamedConfigParm(track, fx, "is_instrument")
      if ok and (val == "1" or val == "true") then return true end
      if ok and (val == "0" or val == "false") then return false end
    end
    return parsed_inst
  end

  local function get_preset_info(track, fx)
    local preset, idx, count = "", -1, 0
    if R.TrackFX_GetPreset then
      local ok, name = R.TrackFX_GetPreset(track, fx, "")
      if ok and type(name) == "string" then preset = name end
    end
    if R.TrackFX_GetPresetIndex then
      local i, n = R.TrackFX_GetPresetIndex(track, fx)
      if type(i) == "number" then idx = i end
      if type(n) == "number" then count = n end
    end
    return preset, idx, count
  end

  local function safe_track_guid(track, is_master)
    if is_master then return "MASTER" end
    return R.GetTrackGUID(track)
  end

  local function collect_fx_recursive(track, is_master, track_name, track_guid, container_idx, parent_guid, out)
    local count
    if container_idx then
      local ok, c = R.TrackFX_GetNamedConfigParm(track, container_idx, "container_count")
      count = (ok and tonumber(c)) or 0
    else
      count = R.TrackFX_GetCount(track)
    end
    for i = 0, count - 1 do
      local fx = i
      if container_idx then
        local ok, child = R.TrackFX_GetNamedConfigParm(track, container_idx, "container_item." .. i)
        if not ok or not tonumber(child) then
          fx = nil
        else
          fx = tonumber(child)
        end
      end
      if fx then
        local ok_name, raw_name = R.TrackFX_GetFXName(track, fx, "")
        local name = ok_name and raw_name or ""
        local clean, vendor, fmt, parsed_inst = parse_fx_name(name)
        local inst = is_instrument(track, fx, parsed_inst)
        local enabled = R.TrackFX_GetEnabled(track, fx) and true or false
        local offline = (R.TrackFX_GetOffline and R.TrackFX_GetOffline(track, fx)) and true or false
        local fx_guid = R.TrackFX_GetFXGUID(track, fx) or ""
        local param_count = R.TrackFX_GetNumParams(track, fx) or 0
        local preset, preset_idx, preset_count = get_preset_info(track, fx)
        local ident = fx_ident(track, fx)
        local is_container = false
        if R.TrackFX_GetNamedConfigParm then
          local cok, ctype = R.TrackFX_GetNamedConfigParm(track, fx, "fx_type")
          if cok and ctype == "Container" then is_container = true end
        end
        out[#out + 1] = {
          name = name,
          shortName = clean,
          vendor = vendor,
          format = fmt,
          isInstrument = inst,
          isContainer = is_container,
          trackName = track_name,
          trackGuid = track_guid,
          isMaster = is_master,
          fxIndex = fx,
          chainIndex = i,
          parentContainerGuid = parent_guid,
          fxGuid = fx_guid,
          fxIdent = ident,
          enabled = enabled,
          offline = offline,
          bypassed = not enabled,
          paramCount = param_count,
          preset = preset,
          presetIndex = preset_idx,
          presetCount = preset_count,
        }
        if is_container and R.TrackFX_GetNamedConfigParm then
          local enc_idx = fx >= CONTAINER_FLAG and fx or (CONTAINER_FLAG + fx)
          collect_fx_recursive(track, is_master, track_name, track_guid, enc_idx, fx_guid, out)
        end
      end
    end
  end

  local function scan_all_plugins()
    local out = {}
    if R.GetMasterTrack then
      local master = R.GetMasterTrack(0)
      if master then
        collect_fx_recursive(master, true, "Master", "MASTER", nil, nil, out)
      end
    end
    for i = 0, R.CountTracks(0) - 1 do
      local track = R.GetTrack(0, i)
      local _, tname = R.GetTrackName(track, "")
      local tguid = safe_track_guid(track, false)
      collect_fx_recursive(track, false, tname or "", tguid, nil, nil, out)
    end
    return out
  end

  local function resolve_target(track_guid, fx_guid)
    assert(type(track_guid) == "string" and #track_guid > 0, "trackGuid fehlt")
    assert(type(fx_guid) == "string" and #fx_guid > 0, "fxGuid fehlt")
    local all = scan_all_plugins()
    local matches = {}
    for _, p in ipairs(all) do
      if p.trackGuid == track_guid and p.fxGuid == fx_guid then
        matches[#matches + 1] = p
      end
    end
    assert(#matches > 0, "Plugin-Instanz nicht gefunden (entfernt oder veraltete GUID)")
    assert(#matches == 1, "Plugin-Instanz mehrdeutig")
    local meta = matches[1]
    local track
    if meta.isMaster then
      track = R.GetMasterTrack(0)
    else
      for i = 0, R.CountTracks(0) - 1 do
        local t = R.GetTrack(0, i)
        if R.GetTrackGUID(t) == track_guid then track = t; break end
      end
    end
    assert(track, "Zugehörige Spur nicht gefunden")
    return track, meta.fxIndex, meta
  end

  local function fnv1a_hash(str)
    local h = 2166136261
    for i = 1, #str do
      h = (h ~ str:byte(i)) & 0xffffffff
      h = (h * 16777619) & 0xffffffff
    end
    return string.format("%08x", h)
  end

  local function read_param(track, fx, p)
    local ok_name, pname = R.TrackFX_GetParamName(track, fx, p, "")
    local val, min_v, max_v, mid_v = nil, 0, 1, 0.5
    if R.TrackFX_GetParamEx then
      local v, mn, mx, md = R.TrackFX_GetParamEx(track, fx, p)
      val, min_v, max_v, mid_v = v, mn, mx, md
    else
      val, min_v, max_v = R.TrackFX_GetParam(track, fx, p)
    end
    local norm = R.TrackFX_GetParamNormalized and R.TrackFX_GetParamNormalized(track, fx, p) or val
    local ok_fmt, fmt = R.TrackFX_GetFormattedParamValue(track, fx, p, "")
    local step, small_step, large_step, is_toggle = nil, nil, nil, false
    if R.TrackFX_GetParameterStepSizes then
      local ok_s, st, sm, lg, tg = R.TrackFX_GetParameterStepSizes(track, fx, p)
      if ok_s then
        step, small_step, large_step, is_toggle = st, sm, lg, tg and true or false
      end
    end
    local pident = ""
    if R.TrackFX_GetNamedConfigParm then
      local ok_id, idv = R.TrackFX_GetNamedConfigParm(track, fx, "param." .. p .. ".ident")
      if ok_id and type(idv) == "string" then pident = idv end
    end
    return {
      index = p,
      name = sanitize_utf8(ok_name and pname or ("Param " .. p)),
      ident = sanitize_utf8(pident),
      normalized = norm,
      value = val,
      formatted = sanitize_utf8(ok_fmt and fmt or ""),
      min = min_v,
      max = max_v,
      mid = mid_v,
      step = step,
      smallStep = small_step,
      largeStep = large_step,
      isToggle = is_toggle,
      automatable = "unknown",
    }
  end

  local function read_all_params_compact(track, fx)
    local count = R.TrackFX_GetNumParams(track, fx) or 0
    local items, parts = {}, {}
    for p = 0, count - 1 do
      local ok_name, pname = R.TrackFX_GetParamName(track, fx, p, "")
      local norm = R.TrackFX_GetParamNormalized and R.TrackFX_GetParamNormalized(track, fx, p) or select(1, R.TrackFX_GetParam(track, fx, p))
      local ok_fmt, fmt = R.TrackFX_GetFormattedParamValue(track, fx, p, "")
      local n = tonumber(norm) or 0
      items[#items + 1] = {
        index = p,
        name = sanitize_utf8(ok_name and pname or ("Param " .. p)),
        normalized = n,
        formatted = sanitize_utf8(ok_fmt and fmt or ""),
      }
      parts[#parts + 1] = string.format("%d=%.6f", p, n)
    end
    return items, fnv1a_hash(table.concat(parts, ";"))
  end

  local function ensure_snap_dir()
    if R.RecursiveCreateDirectory then
      R.RecursiveCreateDirectory(SNAP_DIR, 0)
    end
  end

  local function valid_snapshot_id(id)
    assert(type(id) == "string" and #id >= 8 and #id <= 64 and id:match("^[a-zA-Z0-9_-]+$"), "Ungültige snapshotId")
    return id
  end

  local function save_snapshot(data)
    ensure_snap_dir()
    local path = SNAP_DIR .. data.snapshotId .. ".json"
    local f = assert(io.open(path, "wb"), "Snapshot konnte nicht geschrieben werden")
    local raw = W.encode(data)
    assert(f:write(raw))
    assert(f:close())
    return path
  end

  local function load_snapshot(id)
    valid_snapshot_id(id)
    local path = SNAP_DIR .. id .. ".json"
    local f = assert(io.open(path, "rb"), "Snapshot nicht gefunden: " .. id)
    local raw = f:read(4 * 1024 * 1024 + 1)
    f:close()
    assert(raw and #raw <= 4 * 1024 * 1024, "Snapshot zu groß oder leer")
    return decode(raw)
  end

  -- ===== READ API =====

  function M.list_plugins(q)
    local all = scan_all_plugins()
    local search = type(q.search) == "string" and q.search:lower() or nil
    local fmt_filter = type(q.format) == "string" and q.format:upper() or nil
    local filtered = {}
    for _, p in ipairs(all) do
      local ok = true
      if q.trackGuid and p.trackGuid ~= q.trackGuid then ok = false end
      if ok and fmt_filter and p.format:upper() ~= fmt_filter then ok = false end
      if ok and q.isInstrument ~= nil and p.isInstrument ~= q.isInstrument then ok = false end
      if ok and search and search ~= "" then
        local hay = (p.name .. " " .. p.vendor .. " " .. p.preset .. " " .. p.trackName):lower()
        if not hay:find(search, 1, true) then ok = false end
      end
      if ok then filtered[#filtered + 1] = p end
    end
    local offset = q.offset or 0
    local limit = q.limit or 64
    local page = {}
    for i = offset + 1, math.min(#filtered, offset + limit) do
      page[#page + 1] = filtered[i]
    end
    return {
      total = #filtered,
      offset = offset,
      limit = limit,
      nextOffset = (offset + #page < #filtered) and (offset + #page) or nil,
      plugins = page,
    }
  end

  function M.list_parameters(q)
    local track, fx, meta = resolve_target(q.trackGuid, q.fxGuid)
    local total_params = R.TrackFX_GetNumParams(track, fx) or 0
    local search = type(q.search) == "string" and q.search:lower() or nil
    local matches = {}
    local hash_parts = {}
    for p = 0, total_params - 1 do
      local ok_name, pname = R.TrackFX_GetParamName(track, fx, p, "")
      local norm = R.TrackFX_GetParamNormalized and R.TrackFX_GetParamNormalized(track, fx, p) or select(1, R.TrackFX_GetParam(track, fx, p))
      hash_parts[#hash_parts + 1] = string.format("%d=%.6f", p, tonumber(norm) or 0)
      local name = ok_name and pname or ("Param " .. p)
      if not search or search == "" or name:lower():find(search, 1, true) then
        matches[#matches + 1] = p
      end
    end
    local offset = q.offset or 0
    local limit = q.limit or 64
    local params = {}
    for i = offset + 1, math.min(#matches, offset + limit) do
      params[#params + 1] = read_param(track, fx, matches[i])
    end
    return {
      trackGuid = meta.trackGuid,
      fxGuid = meta.fxGuid,
      pluginName = meta.name,
      preset = meta.preset,
      totalParams = total_params,
      matchedCount = #matches,
      offset = offset,
      limit = limit,
      nextOffset = (offset + #params < #matches) and (offset + #params) or nil,
      snapshotHash = fnv1a_hash(table.concat(hash_parts, ";")),
      parameters = params,
    }
  end

  function M.snapshot_plugin(q)
    local track, fx, meta = resolve_target(q.trackGuid, q.fxGuid)
    local params, shash = read_all_params_compact(track, fx)
    local sid = q.snapshotId and valid_snapshot_id(q.snapshotId) or ("snap_" .. os.time() .. "_" .. shash)
    local data = {
      schemaVersion = 1,
      snapshotId = sid,
      timestamp = os.time(),
      trackGuid = meta.trackGuid,
      trackName = meta.trackName,
      fxGuid = meta.fxGuid,
      fxIdent = meta.fxIdent,
      pluginName = meta.name,
      format = meta.format,
      preset = meta.preset,
      paramCount = #params,
      snapshotHash = shash,
      params = params,
    }
    save_snapshot(data)
    return {
      snapshotId = sid,
      pluginName = meta.name,
      trackGuid = meta.trackGuid,
      fxGuid = meta.fxGuid,
      preset = meta.preset,
      paramCount = #params,
      snapshotHash = shash,
      timestamp = data.timestamp,
      inlineParams = q.includeParams and params or nil,
    }
  end

  function M.diff_snapshots(q)
    local a = load_snapshot(q.snapshotA)
    local b
    if q.live then
      local track, fx, meta = resolve_target(a.trackGuid, a.fxGuid)
      local params, shash = read_all_params_compact(track, fx)
      b = { snapshotId = "live", pluginName = meta.name, preset = meta.preset, snapshotHash = shash, params = params }
    else
      b = load_snapshot(q.snapshotB)
    end
    local eps = q.epsilon or 1e-5
    local map_b = {}
    for _, p in ipairs(b.params) do map_b[p.index] = p end
    local diffs = {}
    for _, pa in ipairs(a.params) do
      local pb = map_b[pa.index]
      if pb and math.abs((pb.normalized or 0) - (pa.normalized or 0)) > eps then
        diffs[#diffs + 1] = {
          index = pa.index,
          name = pa.name,
          beforeNormalized = pa.normalized,
          afterNormalized = pb.normalized,
          delta = pb.normalized - pa.normalized,
          beforeFormatted = pa.formatted,
          afterFormatted = pb.formatted,
        }
      end
    end
    return {
      snapshotA = a.snapshotId,
      snapshotB = b.snapshotId,
      presetA = a.preset,
      presetB = b.preset,
      hashA = a.snapshotHash,
      hashB = b.snapshotHash,
      changedCount = #diffs,
      changes = diffs,
    }
  end

  function M.list_presets(q)
    local track, fx, meta = resolve_target(q.trackGuid, q.fxGuid)
    local preset, idx, count = get_preset_info(track, fx)
    return {
      trackGuid = meta.trackGuid,
      fxGuid = meta.fxGuid,
      pluginName = meta.name,
      currentPreset = preset,
      presetIndex = idx,
      presetCount = count,
      note = "REAPER liefert Namen nur für das aktive Preset ohne Zustandsänderung.",
    }
  end

  -- ===== PROPOSAL / SAFE WRITE API (Undo + Rollback) =====

  local function clamp01(v)
    if v < 0 then return 0 end
    if v > 1 then return 1 end
    return v
  end

  local function validate_changes(track, fx, changes)
    local count = R.TrackFX_GetNumParams(track, fx) or 0
    assert(type(changes) == "table" and #changes >= 1 and #changes <= 256, "1 bis 256 Parameteränderungen erwartet")
    local plan, seen = {}, {}
    for _, c in ipairs(changes) do
      local idx = c.index
      assert(type(idx) == "number" and idx % 1 == 0 and idx >= 0 and idx < count, "Ungültiger Parameterindex: " .. tostring(idx))
      assert(not seen[idx], "Doppelter Parameterindex: " .. tostring(idx))
      seen[idx] = true
      local mode = c.mode or "absolute"
      assert(mode == "absolute" or mode == "relative", "Ungültiger Änderungsmodus")
      assert(type(c.value) == "number" and c.value == c.value and math.abs(c.value) < math.huge, "Ungültiger Parameterwert")
      local cur = R.TrackFX_GetParamNormalized and R.TrackFX_GetParamNormalized(track, fx, idx) or select(1, R.TrackFX_GetParam(track, fx, idx))
      local target
      if mode == "relative" then
        target = clamp01(cur + c.value)
      else
        assert(c.value >= 0 and c.value <= 1, "Normalisierter Wert muss in [0, 1] liegen")
        target = c.value
      end
      local ok_name, pname = R.TrackFX_GetParamName(track, fx, idx, "")
      plan[#plan + 1] = {
        index = idx,
        name = ok_name and pname or ("Param " .. idx),
        before = cur,
        after = target,
        mode = mode,
      }
    end
    return plan
  end

  function M.offer_param_changes(q, project)
    local track, fx, meta = resolve_target(q.trackGuid, q.fxGuid)
    local plan = validate_changes(track, fx, q.changes)
    local summary = string.format("VST-Parameter (%s): %d Änderung(en)", meta.shortName, #plan)
    local payload = {
      kind = "vst_params",
      trackGuid = meta.trackGuid,
      fxGuid = meta.fxGuid,
      fxIdent = meta.fxIdent,
      pluginName = meta.name,
      changes = q.changes,
      preview = plan,
    }
    W.offer("vst_params", W.encode(payload), {
      stage = "vst_edit",
      request = summary,
      workflow_provider = "codex",
      workflow_model = "extern",
      codexId = q.requestId,
      codexProject = project,
      codexSummary = summary,
    })
  end

  function M.offer_restore_snapshot(q, project)
    local snap = load_snapshot(q.snapshotId)
    local track, fx, meta = resolve_target(q.trackGuid or snap.trackGuid, q.fxGuid or snap.fxGuid)
    assert(snap.fxIdent == meta.fxIdent, "Snapshot passt nicht zur Plugin-Identität")
    local summary = string.format("VST-Snapshot wiederherstellen (%s): %s", meta.shortName, snap.snapshotId)
    local payload = {
      kind = "vst_restore",
      snapshotId = snap.snapshotId,
      trackGuid = meta.trackGuid,
      fxGuid = meta.fxGuid,
      fxIdent = meta.fxIdent,
      pluginName = meta.name,
    }
    W.offer("vst_restore", W.encode(payload), {
      stage = "vst_edit",
      request = summary,
      workflow_provider = "codex",
      workflow_model = "extern",
      codexId = q.requestId,
      codexProject = project,
      codexSummary = summary,
    })
  end

  function M.offer_preset_change(q, project)
    local track, fx, meta = resolve_target(q.trackGuid, q.fxGuid)
    assert(q.presetName or type(q.presetIndex) == "number", "presetName oder presetIndex erforderlich")
    local summary = string.format("VST-Preset wechseln (%s): %s", meta.shortName, tostring(q.presetName or ("#" .. q.presetIndex)))
    local payload = {
      kind = "vst_preset",
      trackGuid = meta.trackGuid,
      fxGuid = meta.fxGuid,
      fxIdent = meta.fxIdent,
      pluginName = meta.name,
      presetName = q.presetName,
      presetIndex = q.presetIndex,
    }
    W.offer("vst_preset", W.encode(payload), {
      stage = "vst_edit",
      request = summary,
      workflow_provider = "codex",
      workflow_model = "extern",
      codexId = q.requestId,
      codexProject = project,
      codexSummary = summary,
    })
  end

  function M.apply(record)
    local data = decode(record.payload)
    assert(R.GetPlayState() == 0, "Transport zuerst stoppen")
    local track, fx, meta = resolve_target(data.trackGuid, data.fxGuid)
    assert(meta.fxIdent == data.fxIdent, "Plugin-Identität seit Vorschlag geändert")

    -- Capture pre-change snapshot for rollback & auditability
    local pre_params, pre_hash = read_all_params_compact(track, fx)
    local pre_preset = meta.preset
    local backup_id = "rollback_" .. os.time() .. "_" .. pre_hash
    save_snapshot({
      schemaVersion = 1,
      snapshotId = backup_id,
      timestamp = os.time(),
      trackGuid = meta.trackGuid,
      fxGuid = meta.fxGuid,
      fxIdent = meta.fxIdent,
      pluginName = meta.name,
      preset = pre_preset,
      paramCount = #pre_params,
      snapshotHash = pre_hash,
      params = pre_params,
    })

    local applied = {}
    R.Undo_BeginBlock2(0)
    local ok, err = xpcall(function()
      if data.kind == "vst_params" then
        local plan = validate_changes(track, fx, data.changes)
        for _, item in ipairs(plan) do
          local ok_set = R.TrackFX_SetParamNormalized(track, fx, item.index, item.after)
          assert(ok_set, "Parameter konnte nicht gesetzt werden: " .. item.name)
          applied[#applied + 1] = { index = item.index, before = item.before, after = item.after }
        end
      elseif data.kind == "vst_restore" then
        local snap = load_snapshot(data.snapshotId)
        assert(snap.fxIdent == meta.fxIdent, "Snapshot-Identität stimmt nicht überein")
        for _, p in ipairs(snap.params) do
          local cur = R.TrackFX_GetParamNormalized(track, fx, p.index)
          if math.abs((cur or 0) - p.normalized) > 1e-6 then
            local ok_set = R.TrackFX_SetParamNormalized(track, fx, p.index, clamp01(p.normalized))
            assert(ok_set, "Snapshot-Parameter fehlgeschlagen: " .. p.index)
            applied[#applied + 1] = { index = p.index, before = cur, after = p.normalized }
          end
        end
      elseif data.kind == "vst_preset" then
        if data.presetName then
          assert(R.TrackFX_SetPreset(track, fx, data.presetName), "Preset konnte nicht geladen werden: " .. data.presetName)
        else
          assert(R.TrackFX_SetPresetByIndex(track, fx, data.presetIndex), "Preset-Index ungültig: " .. tostring(data.presetIndex))
        end
      else
        error("Unbekannte VST-Aktion: " .. tostring(data.kind))
      end
    end, debug.traceback)

    if not ok then
      -- Rollback all modified parameters in reverse order
      for i = #applied, 1, -1 do
        local a = applied[i]
        pcall(R.TrackFX_SetParamNormalized, track, fx, a.index, a.before)
      end
      if data.kind == "vst_preset" and pre_preset ~= "" and R.TrackFX_SetPreset then
        pcall(R.TrackFX_SetPreset, track, fx, pre_preset)
      end
      R.Undo_EndBlock2(0, "Composition Studio – VST-Änderung zurückgerollt", -1)
      error(err)
    end
    R.Undo_EndBlock2(0, "Composition Studio – VST · " .. meta.shortName, -1)
    R.UpdateArrange()
    record.vstResult = {
      kind = data.kind,
      trackGuid = meta.trackGuid,
      fxGuid = meta.fxGuid,
      pluginName = meta.name,
      changedCount = #applied,
      rollbackSnapshotId = backup_id,
    }
    return true
  end

  return M
end
