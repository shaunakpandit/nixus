-- checks.noctalia-timer splices the plugin's scripts in below and runs this with a stand-in Noctalia.
local now, disk, state, watchers, errors, bar = 1000, nil, {}, {}, {}, {}
local function ignore() end

os = { time = function() return now end }
noctalia = {
  pluginDataDir = function() return "" end,
  readFile = function() return disk end,
  writeFile = function(_, content) disk = content end,
  setUpdateInterval = ignore,
  notifyError = function(_, body) table.insert(errors, body) end,
  state = {
    get = function(key) return state[key] end,
    set = function(key, value)
      state[key] = value
      for _, watcher in watchers do watcher(value) end
    end,
    watch = function(_, watcher) table.insert(watchers, watcher) end,
  },
}
barWidget = {
  setGlyph = ignore,
  setTooltip = ignore,
  setVisible = function(visible) bar.visible = visible end,
  setText = function(text) bar.text = text end,
}

local function startShell()
  state, watchers = {}, {}
  -- splice service.luau
  local service = { update = update, onIpc = onIpc }
  -- splice widget.luau
  return service, { update = update, onRightClick = onRightClick }
end

local service, widget = startShell()
widget.update()
assert(not bar.visible, "hidden without a timer")

service.onIpc("start", "25")
assert(bar.visible and bar.text == "25:00", "shows the countdown at once")

now += 61
service, widget = startShell()
widget.update()
assert(bar.visible and bar.text == "23:59", "survives a shell restart")

now += 24 * 60
service.update()
assert(not bar.visible and #errors == 1, "ends with one notification")
service.update()
assert(#errors == 1, "notifies only once")

service.onIpc("start", "1")
widget.onRightClick()
assert(not bar.visible and disk == "0", "right-click cancels")
service.onIpc("start", "soon")
assert(not bar.visible and #errors == 2, "rejects what isn't a number")
