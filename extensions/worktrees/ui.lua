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

return M
