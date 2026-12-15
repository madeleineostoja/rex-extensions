local add_to_chat = require("add-to-chat")

describe("Add to Chat", function()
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
    }
    add_to_chat.setup()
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
      event = { type = "paste", payload = { text = "\n\n> Original quote\n\n" } },
    }, paste)
  end)

  it("does not send multiline input without bracketed paste", function()
    allow_paste(false)
    assert.has_error(function()
      action(ctx)
    end, "The originating terminal does not have bracketed paste enabled. No quote was inserted.")
    assert.is_nil(paste)
  end)

  it("does not insert an empty quote", function()
    rex.exec = function()
      return { ok = true, stdout = "" }
    end
    allow_paste(true)
    assert.has_error(function()
      action(ctx)
    end, "The clipboard is empty. Copy the text you want to quote first.")
    assert.is_nil(paste)
  end)

  it("does not insert a quote with terminal control characters", function()
    rex.exec = function()
      return { ok = true, stdout = "line\27[201~" }
    end
    allow_paste(true)
    assert.has_error(function()
      action(ctx)
    end, "Quotes cannot contain terminal control characters.")
    assert.is_nil(paste)
  end)

  it("rejects remote sessions before reading the clipboard", function()
    rex.exec = function()
      error("Clipboard should not be read")
    end
    assert.has_error(function()
      action({ server = "remote", session_id = "s", block_id = "origin" })
    end, "Add to Chat uses the local macOS clipboard. Run it in a local Rex session.")
  end)
end)
