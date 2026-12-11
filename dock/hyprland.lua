local dock_class = "metamorphosis"
local dock_title = "Metamorphosis dock"
local picker_title = "Metamorphosis dock expanded"
local min_dock_size, max_dock_size = 320, 32768
local default_idle_size, picker_size = 600, 560
local state_home = os.getenv("XDG_STATE_HOME")
if not state_home or state_home == "" then state_home = os.getenv("HOME") .. "/.local/state" end
local state_dir = state_home .. "/morph/"
local size_file = state_dir .. "omarchy-dock-size"
local position_file = state_dir .. "omarchy-dock-position"
local temporary_tag = (os.getenv("HYPRLAND_INSTANCE_SIGNATURE") or tostring({})):gsub("[^%w_-]", "")
local install_dir = debug.getinfo(1, "S").source:match("^@(.*/)")
local launcher = install_dir and ("'" .. install_dir:gsub("'", "'\\''") .. "metamorphosis'")
  or [["$HOME/.local/opt/metamorphosis/metamorphosis"]]

local function read_line(path)
  local file = io.open(path, "r")
  if not file then return "" end
  local line = file:read("*l") or ""
  file:close()
  return line
end

local function write_line(path, value)
  local temporary = path .. "." .. temporary_tag .. ".tmp"
  local file = io.open(temporary, "w")
  if not file then return end
  local written = file:write(value, "\n")
  local closed = file:close()
  if not written or not closed or not os.rename(temporary, path) then
    os.remove(temporary)
  end
end

local function valid_size(size)
  return size and size >= min_dock_size and size <= max_dock_size
end

local idle_size = tonumber(read_line(size_file):match("^%d+$"))
if not valid_size(idle_size) then idle_size = default_idle_size end
local side, gap, vertical_offset = read_line(position_file):match("^(%a+) ([+-]?%d+) ([+-]?%d+)$")
gap, vertical_offset = tonumber(gap), tonumber(vertical_offset)
if (side ~= "left" and side ~= "right") or not gap or not vertical_offset
  or math.abs(gap) > 1000000 or math.abs(vertical_offset) > 1000000 then
  side, gap, vertical_offset = "right", 16, 0
end

hl.window_rule({
  name = "metamorphosis-drop-dock",
  match = { class = "^" .. dock_class .. "$", initial_title = "^" .. dock_title .. "$" },
  float = true,
  size = { idle_size, idle_size },
  min_size = { min_dock_size, min_dock_size },
  no_max_size = true,
  keep_aspect_ratio = true,
  no_initial_focus = true,
  no_anim = true,
  ["hyprbars:no_bar"] = true,
  border_size = 0,
  no_shadow = true,
})

local target
local launch_request
local closing_dock
local reconcile_queued = false
local followed_dock
local previous_geometry
local pending_idle_reset
local clamped_dock
local manual_gesture
local picker_transition

local function is_dock(window)
  return window.class == dock_class and window.initial_title == dock_title
end

local function find_dock()
  for _, window in ipairs(hl.get_windows({ class = dock_class })) do
    if window.mapped and is_dock(window) then
      return window
    end
  end
end

local function recent_folio(exclude)
  local latest, latest_rank = nil, math.huge
  for _, window in ipairs(hl.get_windows({ class = "folio" })) do
    if window ~= exclude and window.mapped and window.workspace then
      local rank = window.focus_history_id
      if rank < 0 then rank = math.huge end
      if rank <= latest_rank then
        latest, latest_rank = window, rank
      end
    end
  end
  return latest
end

local function preferred_size(dock)
  return dock.title == picker_title and picker_size or idle_size
end

local function place_dock(dock, folio, apply_preference)
  if manual_gesture and manual_gesture.window == dock then return end
  local anchor = folio or dock
  local monitor = anchor.monitor
  local workspace = anchor.workspace
  if not monitor or not workspace then
    return
  end

  if dock.workspace ~= workspace then
    local move = hl.dispatch(hl.dsp.window.move({ window = dock, workspace = workspace, follow = false }))
    if not move.ok then return end
  end

  local width = math.floor(monitor.width / monitor.scale)
  local height = math.floor(monitor.height / monitor.scale)
  if monitor.transform % 2 == 1 then
    width, height = height, width
  end
  local reserved = monitor.reserved
  local left = math.ceil(monitor.x + reserved.left)
  local top = math.ceil(monitor.y + reserved.top)
  local right = math.floor(monitor.x + width - reserved.right)
  local bottom = math.floor(monitor.y + height - reserved.bottom)

  local dock_size = dock.size
  local limit = math.max(min_dock_size, math.min(right - left, bottom - top))
  local was_clamped = clamped_dock and clamped_dock.window == dock and clamped_dock.title == dock.title
    and dock_size.x == clamped_dock.size and dock_size.y == clamped_dock.size
  local wanted = preferred_size(dock)
  if apply_preference or was_clamped or dock_size.x > limit or dock_size.y > limit then
    local size = math.min(wanted, limit)
    if dock_size.x ~= size or dock_size.y ~= size then
      hl.dispatch(hl.dsp.window.resize({ window = dock, x = size, y = size, relative = false }))
      dock_size = dock.size
    end
    clamped_dock = size < wanted and dock_size.x == size and dock_size.y == size
      and { window = dock, title = dock.title, size = size } or nil
  end

  if not folio then return end
  local folio_at, folio_size = folio.at, folio.size
  local x = side == "left" and (folio_at.x - dock_size.x - gap) or (folio_at.x + folio_size.x + gap)
  local y = math.floor(folio_at.y + (folio_size.y - dock_size.y) / 2) + vertical_offset
  x = math.max(left, math.min(x, right - dock_size.x))
  y = math.max(top, math.min(y, bottom - dock_size.y))
  local dock_at = dock.at
  if dock_at.x ~= x or dock_at.y ~= y then
    hl.dispatch(hl.dsp.window.move({ window = dock, x = x, y = y, relative = false }))
  end
end

local function folio_geometry()
  local at, size, monitor = target.at, target.size, target.monitor
  return { x = at.x, y = at.y, width = size.x, height = size.y, monitor = monitor and monitor.id }
end

local function can_follow()
  if not target or not target.mapped or target.hidden
    or not followed_dock or not followed_dock.mapped or followed_dock.hidden then
    return false
  end
  local workspace = target.workspace
  return workspace ~= nil and workspace.visible == true and followed_dock.workspace == workspace
end

local follow_timer
follow_timer = hl.timer(function()
  if not can_follow() then
    follow_timer:set_enabled(false)
    return
  end
  local geometry = folio_geometry()
  local old = previous_geometry
  if not old or old.x ~= geometry.x or old.y ~= geometry.y or old.width ~= geometry.width
    or old.height ~= geometry.height or old.monitor ~= geometry.monitor then
    previous_geometry = geometry
    place_dock(followed_dock, target)
  end
end, { type = "repeat", timeout = 32 })
follow_timer:set_enabled(false)

local function refresh_follow_timer()
  local enabled = can_follow()
  if follow_timer:is_enabled() ~= enabled then
    follow_timer:set_enabled(enabled)
  end
end

local function open_dock()
  if launch_request then return end

  local request = {}
  launch_request = request
  hl.dispatch(hl.dsp.exec_cmd(launcher .. " --drop-dock"))
  hl.timer(function()
    if launch_request == request then
      launch_request = nil
    end
  end, { type = "oneshot", timeout = 8000 })
end

local function reconcile()
  if not target or not target.mapped or target.class ~= "folio" or not target.workspace then
    target = recent_folio()
  end

  local dock = find_dock()
  followed_dock = target and dock ~= closing_dock and dock or nil
  if followed_dock then
    local apply_preference = pending_idle_reset == followed_dock and followed_dock.title == dock_title
    place_dock(followed_dock, target, apply_preference)
    previous_geometry = folio_geometry()
  end
  pending_idle_reset = nil
  refresh_follow_timer()

  if dock and dock == closing_dock then return end
  if target then
    if not dock then open_dock() end
  elseif dock then
    closing_dock = dock
    local close = hl.dispatch(hl.dsp.window.close({ window = dock }))
    if not close.ok then closing_dock = nil end
  end
end

local function queue_reconcile()
  if reconcile_queued then return end
  reconcile_queued = true
  -- Let Hyprland finish arranging and mapping the windows before reading their geometry.
  hl.timer(function()
    reconcile_queued = false
    reconcile()
  end, { type = "oneshot", timeout = 1 })
end

hl.on("window.open", function(window)
  if window.class == "folio" then
    target = window
    queue_reconcile()
  elseif is_dock(window) then
    local requested = launch_request
    launch_request = nil
    if target or requested then
      pending_idle_reset = window
      queue_reconcile()
    elseif window.title == dock_title then
      hl.timer(function()
        if window.mapped and window.title == dock_title then place_dock(window, nil, true) end
      end, { type = "oneshot", timeout = 1 })
    end
  end
end)

hl.on("window.close", function(window)
  if pending_idle_reset == window then pending_idle_reset = nil end
  if manual_gesture and manual_gesture.window == window then manual_gesture = nil end
  if clamped_dock and clamped_dock.window == window then clamped_dock = nil end
  if picker_transition and picker_transition.window == window then picker_transition = nil end
  if window == followed_dock then
    followed_dock = nil
    refresh_follow_timer()
  end
  if window == target then
    target = recent_folio(window)
    refresh_follow_timer()
    queue_reconcile()
  elseif window == closing_dock then
    closing_dock = nil
    if target then queue_reconcile() end
  end
end)

hl.on("window.title", function(window)
  if not is_dock(window) or (window.title ~= dock_title and window.title ~= picker_title) then return end
  local transition = { window = window }
  picker_transition = transition
  local title = window.title
  -- The Wayland compositor can keep the old size after GTK requests a resize.
  hl.timer(function()
    if picker_transition ~= transition or not window.mapped or window.title ~= title then return end
    picker_transition = nil
    local folio = followed_dock == window and target and target.mapped and target or nil
    place_dock(window, folio, true)
  end, { type = "oneshot", timeout = 25 })
end)

hl.on("window.move_to_workspace", function(window)
  if window == target then queue_reconcile() end
end)

hl.on("window.minimize", function(window)
  if window == target or window == followed_dock then
    hl.timer(refresh_follow_timer, { type = "oneshot", timeout = 1 })
  end
end)

hl.on("workspace.active", refresh_follow_timer)
hl.on("workspace.special_active", refresh_follow_timer)
hl.on("monitor.layout_changed", function()
  previous_geometry = nil
  refresh_follow_timer()
end)

local function attach_existing()
  target = recent_folio()
  if target then queue_reconcile() end
end

hl.on("config.reloaded", attach_existing)
hl.on("hyprland.start", attach_existing)

local function save_size(gesture)
  local window = gesture.window
  local size = window.size
  if size.x == gesture.size.x and size.y == gesture.size.y then return end
  local new_size = math.floor(math.min(size.x, size.y) + 0.5)
  if not valid_size(new_size) then return end
  idle_size = new_size
  clamped_dock = nil
  write_line(size_file, tostring(new_size))
end

local function save_position(gesture)
  local window, folio = gesture.window, gesture.folio
  if not folio or not folio.mapped or window.workspace ~= folio.workspace then return end
  local at = window.at
  if at.x == gesture.at.x and at.y == gesture.at.y then return end
  local folio_at, folio_size, dock_size = folio.at, folio.size, window.size
  side = at.x + dock_size.x / 2 < folio_at.x + folio_size.x / 2 and "left" or "right"
  local horizontal_gap = side == "left" and (folio_at.x - at.x - dock_size.x) or (at.x - folio_at.x - folio_size.x)
  gap = math.floor(horizontal_gap + 0.5)
  vertical_offset = math.floor(at.y - math.floor(folio_at.y + (folio_size.y - dock_size.y) / 2) + 0.5)
  write_line(position_file, string.format("%s %d %d", side, gap, vertical_offset))
end

local function track_mouse_gesture(button, save)
  local gesture
  -- The existing mouse bind starts the native operation and focuses its hit-tested window first.
  hl.bind("SUPER + " .. button, function()
    local window = hl.get_active_window()
    if not window or not window.mapped or not is_dock(window) or window.title ~= dock_title then return end
    local at, size, cursor = window.at, window.size, hl.get_cursor_pos()
    if not cursor or cursor.x < at.x or cursor.x >= at.x + size.x
      or cursor.y < at.y or cursor.y >= at.y + size.y then return end
    gesture = { window = window, folio = target, at = at, size = size }
    manual_gesture = gesture
  end, { non_consuming = true, transparent = true })

  -- Hyprland finishes the native drag before processing this release, even if Super was let go first.
  hl.bind(button, function()
    local completed = gesture
    gesture = nil
    if not completed or manual_gesture ~= completed then return end
    manual_gesture = nil
    local window = completed.window
    if not window.mapped or window.title ~= dock_title then return end
    save(completed)
    if window == followed_dock and target and target.mapped and window.workspace ~= target.workspace then
      queue_reconcile()
    end
  end, { release = true, ignore_mods = true, non_consuming = true, transparent = true })
end

track_mouse_gesture("mouse:272", save_position)
track_mouse_gesture("mouse:273", save_size)
