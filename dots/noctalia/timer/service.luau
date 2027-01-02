-- endsAt is Unix seconds, or 0 when no timer runs. It is kept on disk because every rebuild and
-- theme toggle restarts the shell.
local path = noctalia.pluginDataDir() .. "/ends-at"

noctalia.state.set("endsAt", tonumber(noctalia.readFile(path) or "") or 0)
noctalia.state.watch("endsAt", function(endsAt)
  noctalia.writeFile(path, tostring(endsAt))
end)
noctalia.setUpdateInterval(1000)

function update()
  local endsAt = noctalia.state.get("endsAt")
  if endsAt > 0 and os.time() >= endsAt then
    noctalia.state.set("endsAt", 0)
    -- Errors are the only plugin notifications that stay until dismissed.
    noctalia.notifyError("Timer", "time's up")
  end
end

function onIpc(event, payload)
  local minutes = tonumber(payload)
  if event ~= "start" or minutes == nil or minutes <= 0 then
    noctalia.notifyError("Timer", "Give a number of minutes, like 25")
    return
  end
  noctalia.state.set("endsAt", os.time() + math.ceil(minutes * 60))
end
