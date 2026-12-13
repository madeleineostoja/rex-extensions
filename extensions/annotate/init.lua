local annotation = require("annotate.annotation")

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
  if annotation.is_blank(result.stdout) then
    fail("The clipboard is empty. Copy the text you want to annotate first.")
  end
  return result.stdout
end

local function require_bracketed_paste(target)
  -- Without bracketed paste, a newline in the annotation can act like Enter.
  local result, err = rex.call("com.superlogical.terminal.modes", target)
  if not result then
    fail("Could not check the originating terminal's paste mode.", err)
  end
  for _, mode in ipairs(result.modes or {}) do
    if mode.name == "bracketed_paste" and mode.set then
      return
    end
  end
  fail(
    "The originating terminal does not have bracketed paste enabled. No annotation was inserted."
  )
end

local function run(ctx)
  if ctx.server then
    fail("Annotate Selection uses the local macOS clipboard. Run it in a local Rex session.")
  end
  if not (ctx.session_id and ctx.block_id) then
    fail("Focus the terminal you want to annotate first.")
  end
  local target = { session_id = ctx.session_id, block_id = ctx.block_id }
  local quote = clipboard()
  local preview, err = annotation.preview(quote)
  if not preview then
    fail(err)
  end

  local comment, why, detail = rex.ui.input({
    -- Rex lays out the title beside the input, so a long title can hide it.
    title = "Comment",
    placeholder = preview,
    confirm = "Add to Chat",
  })
  if comment == nil then
    if why ~= "cancelled" then
      fail("Could not open the Rex comment prompt.", detail or why)
    end
    return
  end

  local text
  text, err = annotation.format(quote, comment)
  if err then
    fail(err)
  end
  if not text then
    return
  end

  require_bracketed_paste(target)
  target.event = { type = "paste", payload = { text = text } }
  local result
  result, err = rex.call("block.event", target)
  if not result then
    fail("Could not insert the annotation into the originating terminal.", err)
  end
end

function M.setup()
  rex.action({
    name = "annotate",
    title = "Annotate Selection",
    description = "Add a quotation and comment to the current chat input without sending it.",
    run = run,
  })
end

return M
