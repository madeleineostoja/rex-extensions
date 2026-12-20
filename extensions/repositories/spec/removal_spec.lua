local match = require("luassert.match")
local git = require("repositories.git")
local removal = require("repositories.removal")
local registry = require("repositories.registry")
local ui = require("repositories.ui")
local navigation = require("repositories.navigation")
local wt = require("repositories.worktrunk")

describe("Worktrunk cleanup", function()
  it("disables the age guard for both preview and removal", function()
    local cmd = require("repositories.command")
    local commands = {}
    local run = stub(cmd, "run", function(args)
      commands[#commands + 1] = table.concat(args, " ")
      return nil, "stopped before execution"
    end)
    wt.preview("/repo")
    wt.cleanup("/repo")
    run:revert()
    assert.equals(2, #commands)
    for _, command in ipairs(commands) do
      assert.matches("--min-age=0s", command, 1, true)
    end
  end)
end)

describe("worktree maintenance", function()
  local project = { id = "/repo/.git", primary = "/repo" }
  local a = { path = "/a", branch = "a", head = "abc" }
  local b = { path = "/b", branch = "b", head = "def" }

  local deleted =
    { kind = "worktree", path = b.path, branch = b.branch, branch_outcome = "deleted" }

  before_each(function()
    stub(git, "inventory", { { path = project.primary }, a, b })
    stub(git, "identity", "identity")
    stub(git, "repository_identity", "repo identity")
    stub(git, "fetch_remotes")
    stub(navigation, "sessions", {})
    stub(registry, "read", { projects = {} })
    stub(ui, "pick")
    stub(wt, "remove", { deleted })
    stub(ui, "notice")
    stub(wt, "preview", { { kind = "worktree", path = "/a", branch = "a", branch_deleted = true } })
    stub(wt, "cleanup", {})
  end)

  after_each(function()
    git.inventory:revert()
    git.identity:revert()
    git.repository_identity:revert()
    git.fetch_remotes:revert()
    navigation.sessions:revert()
    registry.read:revert()
    ui.pick:revert()
    ui.notice:revert()
    wt.remove:revert()
    wt.preview:revert()
    wt.cleanup:revert()
  end)

  it("fetches before previewing and leaves worktrees alone when dismissed", function()
    git.fetch_remotes.invokes(function()
      assert.stub(wt.preview).was_not_called()
    end)
    local calls = 0
    ui.pick.invokes(function()
      calls = calls + 1
      return calls == 1 and "1" or nil
    end)
    removal.cleanup({}, project)
    assert.equals(2, calls)
    assert.stub(git.fetch_remotes).was_called_with(project.primary)
    assert.stub(wt.cleanup).was_not_called()
  end)

  it("does not prune a replacement repository at the previewed path", function()
    ui.pick.invokes(function()
      git.repository_identity.returns("replacement identity")
      return "cleanup"
    end)
    assert.has_error(function()
      removal.cleanup({}, project)
    end, "The repository was replaced while the preview was open. Reopen Clean Up.")
    assert.stub(wt.cleanup).was_not_called()
  end)

  it("removes only an explicitly selected checkout, by path", function()
    ui.pick.invokes(function()
      assert.stub(git.fetch_remotes).was_called_with(project.primary)
      return { "2" }
    end)
    removal.remove({}, project)
    assert.stub(wt.remove).was_called_with(project.primary, { b.path })
    assert.stub(wt.remove).was_called(1)
    assert.stub(wt.preview).was_not_called()
  end)

  it("batches selected paths and reports only unconfirmed removals", function()
    ui.pick.returns({ "1", "2" })
    wt.remove.returns({ deleted }, "partial failure")
    removal.remove({}, project)
    assert.stub(wt.remove).was_called(1)
    assert.stub(wt.remove).was_called_with(project.primary, { a.path, b.path })
    assert.stub(ui.notice).was_called_with(match.is_string(), {
      "partial failure",
      "/a: not reported removed.",
    })
  end)

  it("does not run an untargeted removal when all selections changed", function()
    ui.pick.invokes(function()
      git.inventory.returns({ { path = project.primary } })
      return { "1" }
    end)
    removal.remove({}, project)
    assert.stub(wt.remove).was_not_called()
    assert.stub(ui.notice).was_called(1)
  end)

  it(
    "clears tabs opened before removal without dropping tabs opened after the final inventory",
    function()
      local windows = { [b.path] = { id = "removed-window" } }
      local saved = { projects = { [project.id] = { windows = windows } } }
      local update = stub(registry, "update", function(fn)
        windows["/new"] = { id = "new-window" }
        fn(saved)
      end)
      ui.pick.invokes(function()
        registry.read.returns(saved)
        return { "2" }
      end)
      wt.remove.invokes(function()
        git.inventory.returns({ { path = project.primary }, a })
        return { deleted }
      end)
      local ok, err = pcall(removal.remove, {}, project)
      update:revert()
      assert.is_true(ok, err)
      assert.is_nil(windows[b.path])
      assert.equals("new-window", windows["/new"].id)
    end
  )

  it("rejects a replacement checkout, a changed tip and a newly locked checkout", function()
    local row = { path = "/a", branch = "a", head = "abc", identity = "before" }
    assert.is_true(removal.same_checkout(row, { branch = "a", head = "abc" }, "before"))
    assert.is_false(removal.same_checkout(row, { branch = "a", head = "abc" }, "after"))
    assert.is_false(removal.same_checkout(row, { branch = "a", head = "new" }, "before"))
    assert.is_false(
      removal.same_checkout(row, { branch = "a", head = "abc", locked = true }, "before")
    )
  end)

  it("shows branch-only and retained branch exceptions without selecting anything", function()
    local rows = removal.preview_rows({
      { kind = "branch_only", branch = "old", branch_deleted = true },
      { kind = "worktree", branch = "keep", path = "/keep", branch_deleted = false },
      { kind = "branch_only", branch = "missing", path = "/missing", branch_deleted = false },
    }, { ["/keep"] = true })
    assert.equals("cancel", rows[1].id)
    assert.equals("Branch only", rows[2].detail)
    assert.equals("Keep branch · Open in Rex", rows[3].detail)
    assert.equals("Stale entry · Keep branch", rows[4].detail)
    assert.equals("cleanup", rows[5].id)
    assert.is_nil(rows[3].selected)
  end)
end)
