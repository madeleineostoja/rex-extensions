local cmd = require("repositories.command")

describe("repository command lookup", function()
  local old_rex, env

  before_each(function()
    old_rex = _G.rex
    _G.rex = {
      exec = function(_, opts)
        env = opts.env
      end,
    }
  end)

  after_each(function()
    cmd.configure()
    _G.rex = old_rex
  end)

  it("prepends directories in order and restores normal inheritance on reset", function()
    cmd.configure({ "/nix/bin", "/other tools/bin" })
    cmd.run({ "gh" })
    assert.equals("/nix/bin:/other tools/bin:" .. os.getenv("PATH"), env.PATH)
    assert.is_false(env.GH_REPO)

    cmd.configure()
    cmd.run({ "git" })
    assert.is_nil(env.PATH)
  end)

  it("rejects entries that could search the current checkout", function()
    for _, dir in ipairs({ "bin", "", "/bin:." }) do
      assert.has_error(function()
        cmd.configure({ dir })
      end)
    end
  end)
end)
