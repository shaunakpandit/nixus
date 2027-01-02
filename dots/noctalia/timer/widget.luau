barWidget.setGlyph("hourglass")
barWidget.setTooltip("Right-click to cancel")
noctalia.setUpdateInterval(1000)

function update()
  local remaining = math.max(0, (noctalia.state.get("endsAt") or 0) - os.time())
  barWidget.setVisible(remaining > 0)
  barWidget.setText(string.format("%d:%02d", remaining // 60, remaining % 60))
end

noctalia.state.watch("endsAt", update)

function onRightClick()
  noctalia.state.set("endsAt", 0)
end
