local git = require("repositories.git")
local navigation = require("repositories.navigation")
local path = require("repositories.path")
local pull_requests = require("repositories.pull_requests")
local registry = require("repositories.registry")
local ui = require("repositories.ui")
local worktrees = require("repositories.worktrees")
local wt = require("repositories.worktrunk")

describe("worktree creation", function()
  local project = { id = "/repo/.git", primary = "/repo" }

  before_each(function()
    stub(wt, "switch", nil, "Worktrunk failed")
    stub(navigation, "sessions", {})
    stub(pull_requests, "pick")
    stub(navigation, "open")
    stub(git, "checkout", "/checkout")
    stub(path, "resolve", "/checkout")
    stub(registry, "read", { projects = {} })
    stub(ui, "pick", nil)
    stub(ui, "input", nil)
    stub(ui, "notice")
    stub(git, "inventory", {})
    stub(git, "branch_name", true)
    stub(git, "has_branch", false)
    stub(git, "remotes", { "origin" })
    stub(git, "fetch_remotes", true)
    stub(git, "remote_refs", { base = "refs/remotes/origin/main" })
  end)

  after_each(function()
    wt.switch:revert()
    navigation.sessions:revert()
    pull_requests.pick:revert()
    navigation.open:revert()
    git.checkout:revert()
    path.resolve:revert()
    registry.read:revert()
    ui.pick:revert()
    ui.input:revert()
    ui.notice:revert()
    git.inventory:revert()
    git.branch_name:revert()
    git.has_branch:revert()
    git.remotes:revert()
    git.fetch_remotes:revert()
    git.remote_refs:revert()
  end)

  local function enter(name)
    ui.pick.returns({ text = name })
    worktrees.run({}, project)
  end

  it("shows the manual approval command on its own picker row", function()
    wt.switch.returns(nil, "wt: ▲ repo needs approval to execute 1 command:\n  setup")
    enter("feat/new")
    assert.stub(ui.notice).was_called_with("Worktrunk Needs Approval", {
      "In this repository’s terminal, run:",
      "wt config approvals add",
      "Review each command before approving.",
      "Check Worktrees before retrying.",
    })
    assert.stub(wt.switch).was_called(1)
  end)

  it("does not query pull requests or change checkouts until requested", function()
    git.inventory.returns({ { path = "/repo", branch = "main" } })
    ui.pick.invokes(function(spec)
      assert.is_true(spec.allow_other)
      assert.equals(2, #spec.items)
      assert.equals("main", spec.items[1].title)
      assert.equals("Pull Requests…", spec.items[2].title)
    end)
    worktrees.run({}, project)
    assert.stub(wt.switch).was_not_called()
    assert.stub(pull_requests.pick).was_not_called()
    assert.stub(git.fetch_remotes).was_not_called()
  end)

  it("opens the resolved branch from the nested pull request picker", function()
    ui.pick.returns("prs")
    pull_requests.pick.returns("pr:42")
    wt.switch.returns({ path = "/checkout", branch = "contributor/fix" }, nil)
    local ctx = {}
    worktrees.run(ctx, project)
    assert.stub(wt.switch).was_called_with(project.primary, "pr:42", false, nil)
    assert.stub(git.branch_name).was_not_called()
    assert.stub(git.fetch_remotes).was_not_called()
    local row = { path = "/checkout", branch = "contributor/fix" }
    assert.stub(git.checkout).was_called_with(project, row)
    assert.stub(navigation.open).was_called_with(ctx, project, row)
  end)

  it("returns to Worktrees without checking out a PR when the PR picker is cancelled", function()
    local calls = 0
    ui.pick.invokes(function()
      calls = calls + 1
      return calls == 1 and "prs" or nil
    end)
    worktrees.run({}, project)
    assert.stub(ui.pick).was_called(2)
    assert.stub(pull_requests.pick).was_called(1)
    assert.stub(wt.switch).was_not_called()
  end)

  it("delegates a pasted PR URL without creating a branch by that name", function()
    local url = "https://github.com/org/repo/pull/42/files"
    enter(url)
    assert.stub(wt.switch).was_called_with(project.primary, url, false, nil)
    assert.stub(git.branch_name).was_not_called()
  end)

  it("fetches before choosing a new branch's base and does not retry creation", function()
    git.remote_refs.invokes(function()
      assert.stub(git.fetch_remotes).was_called_with(project.primary)
      return { base = "refs/remotes/origin/trunk" }
    end)
    enter("feat/new")
    assert
      .stub(wt.switch)
      .was_called_with(project.primary, "feat/new", true, "refs/remotes/origin/trunk")
    assert.stub(wt.switch).was_called(1)
    assert.stub(ui.notice).was_called()
  end)

  it("checks out a branch found on a remote instead of creating a new branch", function()
    git.remote_refs.returns({ branch = true, base = "refs/remotes/origin/main" })
    enter("feat/remote")
    assert.stub(wt.switch).was_called_with(project.primary, "feat/remote", false, nil)
  end)

  it("uses Worktrunk's default base without fetching in a local-only repo", function()
    git.remotes.returns({})
    enter("feat/new")
    assert.stub(git.fetch_remotes).was_not_called()
    assert.stub(wt.switch).was_called_with(project.primary, "feat/new", true, nil)
  end)

  it("does not create a branch when the user cancels after a fetch failure", function()
    git.fetch_remotes.returns(nil, "Offline")
    local calls = 0
    ui.pick.invokes(function()
      calls = calls + 1
      return calls == 1 and { text = "feat/new" } or "cancel"
    end)
    worktrees.run({}, project)
    assert.equals(2, calls)
    assert.stub(wt.switch).was_not_called()
  end)

  it("uses the cached base only when the user chooses to continue after a fetch failure", function()
    git.fetch_remotes.returns(nil, "Offline")
    ui.pick.invokes(function(spec)
      if spec.allow_other then
        return { text = "feat/new" }
      end
      assert.stub(wt.switch).was_not_called()
      assert.matches("Could Not Fetch Remotes", spec.title, 1, true)
      return "continue"
    end)
    worktrees.run({}, project)
    assert
      .stub(wt.switch)
      .was_called_with(project.primary, "feat/new", true, "refs/remotes/origin/main")
  end)

  it("asks before using Worktrunk's default when the remote default is unknown", function()
    git.remote_refs.returns({})
    ui.pick.invokes(function(spec)
      if spec.allow_other then
        return { text = "feat/new" }
      end
      assert.stub(wt.switch).was_not_called()
      assert.matches("Remote Default Branch Unknown", spec.title, 1, true)
      return "continue"
    end)
    worktrees.run({}, project)
    assert.stub(wt.switch).was_called_with(project.primary, "feat/new", true, nil)
  end)

  it("does not recreate an existing branch", function()
    git.has_branch:revert()
    stub(git, "has_branch", true)
    enter("feat/existing")
    assert.stub(wt.switch).was_called_with(project.primary, "feat/existing", false, nil)
    assert.stub(git.fetch_remotes).was_not_called()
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
