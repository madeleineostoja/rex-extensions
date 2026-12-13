local worktrees = require("worktrees")
local worktrunk = require("worktrees.worktrunk")

describe("Worktrunk executable", function()
  local original = _G.rex

  after_each(function()
    _G.rex = original
    worktrunk.configure(nil)
  end)

  it("uses the configured path as one argument and defaults to PATH lookup", function()
    local commands = {}
    _G.rex = {
      action = function() end,
      exec = function(argv)
        commands[#commands + 1] = argv[1]
        return nil, "not found"
      end,
    }

    worktrees.setup({ wt = "/My Tools/wt" })
    worktrunk.list("/repo")
    worktrees.setup()
    worktrunk.list("/repo")
    assert.same({ "/My Tools/wt", "wt" }, commands)
  end)

  it("rejects executables relative to a project checkout", function()
    assert.has_error(function()
      worktrees.setup({ wt = "./wt" })
    end, "wt must be an absolute path to Worktrunk")
  end)
end)
