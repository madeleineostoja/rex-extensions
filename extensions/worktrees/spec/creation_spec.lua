local git = require("worktrees.git")
local ui = require("worktrees.ui")
local worktrees = require("worktrees.worktrees")
local wt = require("worktrees.worktrunk")

describe("worktree creation", function()
  local project = { id = "/repo/.git", primary = "/repo" }

  before_each(function()
    stub(wt, "switch", nil, "Worktrunk failed")
    stub(ui, "input", nil)
    stub(ui, "notice")
    stub(git, "inventory", {})
    stub(git, "branch_name", true)
    stub(git, "has_branch", false)
  end)

  after_each(function()
    wt.switch:revert()
    ui.input:revert()
    ui.notice:revert()
    git.inventory:revert()
    git.branch_name:revert()
    git.has_branch:revert()
  end)

  it("does not mutate when the name prompt is dismissed", function()
    worktrees.new({}, project)
    assert.stub(wt.switch).was_not_called()
  end)

  it(
    "passes an explicit new name to Worktrunk with its default base and does not retry on failure",
    function()
      worktrees.new({}, project, "feat/new")
      assert.stub(wt.switch).was_called_with(project.primary, "feat/new", true)
      assert.stub(wt.switch).was_called(1)
      assert.stub(ui.notice).was_called()
    end
  )

  it("does not recreate an existing branch", function()
    git.has_branch:revert()
    stub(git, "has_branch", true)
    worktrees.new({}, project, "feat/existing")
    assert.stub(wt.switch).was_called_with(project.primary, "feat/existing", false)
  end)

  it("resolves exact checkout matches before trying to create anything", function()
    local first = { path = "/first", branch = "feat/existing" }
    local second = { path = "/second", branch = "feat/existing" }
    local gone = { path = "/gone", branch = "feat/existing", prunable = true }
    local kind, matches = worktrees.intent(project, { first, second, gone }, "feat/existing")
    assert.equals("open", kind)
    assert.same({ first, second }, matches)
    assert.stub(git.has_branch).was_not_called()
  end)

  it("preserves an invalid name for editing without invoking Worktrunk", function()
    git.branch_name:revert()
    stub(git, "branch_name", false)
    local value
    ui.input.invokes(function(spec)
      value = spec.value
    end)
    worktrees.new({}, project, "bad name")
    assert.equals("bad name", value)
    assert.stub(wt.switch).was_not_called()
  end)

  it(
    "does not retry creation if a hook failed after Worktrunk found or created a checkout",
    function()
      wt.switch:revert()
      stub(wt, "switch", { path = "/checkout", branch = "feat/new" }, "hook failed")
      local reported
      ui.notice.invokes(function(_, lines)
        reported = lines[1]
      end)
      worktrees.new({}, project, "feat/new")
      assert.stub(wt.switch).was_called(1)
      assert.equals("/checkout", reported)
    end
  )
end)
