local git = require("worktrees.git")
local navigation = require("worktrees.navigation")
local registry = require("worktrees.registry")
local ui = require("worktrees.ui")
local worktrees = require("worktrees.worktrees")
local wt = require("worktrees.worktrunk")

describe("worktree creation", function()
  local project = { id = "/repo/.git", primary = "/repo" }

  before_each(function()
    stub(wt, "switch", nil, "Worktrunk failed")
    stub(navigation, "sessions", {})
    stub(registry, "read", { projects = {} })
    stub(ui, "pick", nil)
    stub(ui, "input", nil)
    stub(ui, "notice")
    stub(git, "inventory", {})
    stub(git, "branch_name", true)
    stub(git, "has_branch", false)
  end)

  after_each(function()
    wt.switch:revert()
    navigation.sessions:revert()
    registry.read:revert()
    ui.pick:revert()
    ui.input:revert()
    ui.notice:revert()
    git.inventory:revert()
    git.branch_name:revert()
    git.has_branch:revert()
  end)

  local function enter(name)
    ui.pick.returns({ text = name })
    worktrees.run({}, project)
  end

  it("offers only checkouts and does not mutate on cancel", function()
    git.inventory.returns({ { path = "/repo", branch = "main" } })
    ui.pick.invokes(function(spec)
      assert.is_true(spec.allow_other)
      assert.equals(1, #spec.items)
      assert.equals("main", spec.items[1].title)
    end)
    worktrees.run({}, project)
    assert.stub(wt.switch).was_not_called()
  end)

  it(
    "passes an explicit new name to Worktrunk with its default base and does not retry on failure",
    function()
      enter("feat/new")
      assert.stub(wt.switch).was_called_with(project.primary, "feat/new", true)
      assert.stub(wt.switch).was_called(1)
      assert.stub(ui.notice).was_called()
    end
  )

  it("does not recreate an existing branch", function()
    git.has_branch:revert()
    stub(git, "has_branch", true)
    enter("feat/existing")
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
    enter("bad name")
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
      enter("feat/new")
      assert.stub(wt.switch).was_called(1)
      assert.equals("/checkout", reported)
    end
  )
end)
