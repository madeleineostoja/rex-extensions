local package_name = ...
local quote = require(package_name .. ".quote")

local M = {}

local function fail(message, detail)
  error(detail and (message .. " " .. detail) or message, 0)
end

local function clipboard()
  -- pbpaste uses the process locale for its output encoding.
  local result, err = rex.exec({ "pbpaste", "-Prefer", "txt" }, {
    stdin = "",
    timeout = 3,
    env = { LC_ALL = "en_US.UTF-8" },
  })
  if not result then
    fail("Could not read the macOS clipboard.", err)
  end
  if not result.ok then
    fail("Could not read the macOS clipboard.")
  end
  return result.stdout
end

local function require_bracketed_paste(target)
  -- Without bracketed paste, a pasted newline can act like Enter.
  local result, err = rex.call("com.superlogical.terminal.modes", target)
  if not result then
    fail("Could not check the originating terminal's paste mode.", err)
  end
  for _, mode in ipairs(result.modes or {}) do
    if mode.name == "bracketed_paste" and mode.set then
      return
    end
  end
  fail("The originating terminal does not have bracketed paste enabled. No quote was inserted.")
end

local function run(ctx)
  if ctx.server then
    fail("Add to Chat uses the local macOS clipboard. Run it in a local Rex session.")
  end
  if not (ctx.session_id and ctx.block_id) then
    fail("Focus the terminal where you want to add the quote first.")
  end
  local target = { session_id = ctx.session_id, block_id = ctx.block_id }
  local text, err = quote.format(clipboard())
  if not text then
    fail(err)
  end

  require_bracketed_paste(target)
  target.event = { type = "paste", payload = { text = text } }
  local result
  result, err = rex.call("block.event", target)
  if not result then
    fail("Could not insert the quote into the originating terminal.", err)
  end
end

function M.setup()
  rex.action({
    name = "add_to_chat",
    title = "Add to Chat",
    description = "Quote copied text in the current chat input without sending it.",
    run = run,
  })
end

return M
