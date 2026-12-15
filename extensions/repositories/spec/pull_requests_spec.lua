local cmd = require("repositories.command")
local prs = require("repositories.pull_requests")
local ui = require("repositories.ui")
local wt = require("repositories.worktrunk")

describe("pull request browsing and checkout", function()
  local project = { primary = "/repo" }
  local old_rex, decoded

  before_each(function()
    old_rex = _G.rex
    _G.rex = { json = {
      decode = function()
        return decoded
      end,
    } }
    stub(cmd, "output", "[]")
    stub(ui, "pick")
    stub(ui, "notice")
  end)

  after_each(function()
    _G.rex = old_rex
    cmd.output:revert()
    ui.pick:revert()
    ui.notice:revert()
  end)

  it("asks for at most 50 open PRs and keeps GitHub's order in the picker", function()
    decoded = {
      {
        number = 52,
        title = "Newer",
        headRefName = "newer",
        author = { login = "alice" },
        isDraft = true,
      },
      { number = 43, title = "Older", headRefName = "older" },
    }
    ui.pick.invokes(function(spec)
      assert.equals("#52  Newer", spec.items[1].title)
      assert.equals("alice · newer", spec.items[1].subtitle)
      assert.equals("Draft", spec.items[1].detail)
      return spec.items[2].id
    end)
    assert.equals("pr:43", prs.pick(project))
    assert.stub(cmd.output).was_called_with({
      "gh",
      "pr",
      "list",
      "--state",
      "open",
      "--limit",
      "50",
      "--json",
      "number,title,author,headRefName,isDraft",
    }, project.primary)
  end)

  it("reports an empty list or command failure without offering checkouts", function()
    decoded = {}
    assert.is_nil(prs.pick(project))
    assert.stub(ui.notice).was_called_with("Pull Requests", { "No open pull requests." })
    cmd.output.returns(nil, "gh: not found")
    assert.is_nil(prs.pick(project))
    assert.stub(ui.notice).was_called_with("Could Not List Pull Requests", {
      "gh: not found",
      "Check that gh is on the Rex server's PATH and signed in to GitHub.",
    })
    assert.stub(ui.pick).was_not_called()
  end)

  it(
    "accepts a resolved PR branch without relaxing branch-name checks for ordinary switches",
    function()
      decoded = { path = "/checkout", branch = "fix", action = "created" }
      local run = stub(cmd, "run", { ok = true, stdout = "{}", stderr = "" })
      local pr, err = wt.switch(project.primary, "pr:52", false)
      local branch = wt.switch(project.primary, "other", false)
      local called = pcall(function()
        assert
          .stub(run)
          .was_called_with({ "wt", "switch", "--no-cd", "--format=json", "pr:52" }, project.primary, 60)
      end)
      run:revert()
      assert.is_true(called)
      assert.same(decoded, pr, err)
      assert.is_nil(branch)
    end
  )
end)
