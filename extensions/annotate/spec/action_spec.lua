local annotate = require("annotate")

describe("Annotate Selection", function()
  local original_rex, action, paste
  local ctx = { session_id = "s", block_id = "origin" }

  before_each(function()
    original_rex = _G.rex
    paste = nil
    _G.rex = {
      action = function(spec)
        action = spec.run
      end,
      exec = function()
        return { ok = true, stdout = "Original quote" }
      end,
      ui = {
        input = function()
          return "A comment"
        end,
      },
    }
    annotate.setup()
  end)

  after_each(function()
    _G.rex = original_rex
  end)

  local function allow_paste(enabled)
    rex.call = function(method, args)
      if method == "com.superlogical.terminal.modes" then
        assert.same({ session_id = "s", block_id = "origin" }, args)
        return { modes = { { name = "bracketed_paste", set = enabled } } }
      end
      assert.equals("block.event", method)
      assert.is_nil(paste)
      paste = args
      return {}
    end
  end

  it("sends one paste and no submit key to the originating terminal", function()
    allow_paste(true)
    action(ctx)
    assert.same({
      session_id = "s",
      block_id = "origin",
      event = { type = "paste", payload = { text = "\n\n> Original quote\n\nA comment\n\n" } },
    }, paste)
  end)

  it("keeps long previews out of the title and pastes the full quote", function()
    local quote = string.rep("a", 100)
    rex.exec = function()
      return { ok = true, stdout = quote }
    end
    rex.ui.input = function(spec)
      assert.equals("Comment", spec.title)
      assert.equals(string.rep("a", 18) .. "…", spec.placeholder)
      return "A comment"
    end
    allow_paste(true)
    action(ctx)
    assert.equals("\n\n> " .. quote .. "\n\nA comment\n\n", paste.event.payload.text)
  end)

  it("does not send multiline input without bracketed paste", function()
    allow_paste(false)
    assert.has_error(
      function()
        action(ctx)
      end,
      "The originating terminal does not have bracketed paste enabled. No annotation was inserted."
    )
    assert.is_nil(paste)
  end)

  it("leaves the terminal untouched when the prompt is cancelled", function()
    rex.ui.input = function()
      return nil, "cancelled"
    end
    action(ctx)
  end)
end)
