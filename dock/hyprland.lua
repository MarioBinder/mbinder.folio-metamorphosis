local dock_class = "metamorphosis"
local dock_title = "Metamorphosis dock"
local min_dock_size = 560
local install_dir = debug.getinfo(1, "S").source:match("^@(.*/)")
local launcher = install_dir and ("'" .. install_dir:gsub("'", "'\\''") .. "metamorphosis'")
  or [["$HOME/.local/opt/metamorphosis/metamorphosis"]]

hl.window_rule({
  name = "metamorphosis-drop-dock",
  match = { class = "^" .. dock_class .. "$", initial_title = "^" .. dock_title .. "$" },
  float = true,
  size = { 600, 600 },
  min_size = { min_dock_size, min_dock_size },
  no_max_size = true,
  no_initial_focus = true,
  ["hyprbars:no_bar"] = true,
  border_size = 0,
  no_shadow = true,
})

local target
local launch_request
local closing_dock
local reconcile_queued = false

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

local function place_dock(dock, folio)
  local monitor = folio.monitor
  local workspace = folio.workspace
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
  local left = monitor.x + reserved.left
  local top = monitor.y + reserved.top
  local right = monitor.x + width - reserved.right
  local bottom = monitor.y + height - reserved.bottom

  local dock_size = dock.size
  if dock_size.x > right - left or dock_size.y > bottom - top then
    local limit = math.max(min_dock_size, math.min(right - left, bottom - top))
    local dock_width = math.min(dock_size.x, limit)
    local dock_height = math.min(dock_size.y, limit)
    hl.dispatch(hl.dsp.window.resize({ window = dock, x = dock_width, y = dock_height, relative = false }))
    dock_size = dock.size
  end

  local folio_at, folio_size = folio.at, folio.size
  local x = folio_at.x + folio_size.x + 16
  local y = math.floor(folio_at.y + (folio_size.y - dock_size.y) / 2)
  x = math.max(left, math.min(x, right - dock_size.x))
  y = math.max(top, math.min(y, bottom - dock_size.y))
  hl.dispatch(hl.dsp.window.move({ window = dock, x = x, y = y, relative = false }))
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
  if dock and dock == closing_dock then return end
  if target then
    if dock then
      place_dock(dock, target)
    else
      open_dock()
    end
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
    if target or requested then queue_reconcile() end
  end
end)

hl.on("window.close", function(window)
  if window == target then
    target = recent_folio(window)
    queue_reconcile()
  elseif window == closing_dock then
    closing_dock = nil
    if target then queue_reconcile() end
  end
end)

hl.on("window.move_to_workspace", function(window)
  if window == target then queue_reconcile() end
end)

local function attach_existing()
  target = recent_folio()
  if target then queue_reconcile() end
end

hl.on("config.reloaded", attach_existing)
hl.on("hyprland.start", attach_existing)
