local package_name = (...):match("^(.*)%.")
local path = require(package_name .. ".path")
local M = {}

local function answer(value, why, detail)
  if not value and why ~= "cancelled" then
    error("Rex prompt: " .. tostring(detail or why), 0)
  end
  return value
end

function M.pick(spec)
  if #spec.items > 2000 then
    error("The list is too large for Rex's native picker (2,000 items).", 0)
  end
  return answer(rex.ui.pick(spec))
end

function M.input(spec)
  return answer(rex.ui.input(spec))
end

function M.notice(title, lines, button)
  local items = {}
  for i, line in ipairs(lines) do
    items[#items + 1] = { id = tostring(i), title = path.display(line) }
  end
  items[#items + 1] = { id = "done", title = button or "Done" }
  return M.pick({ title = title, items = items })
end

return M
