local git = require("worktrees.git")
local navigation = require("worktrees.navigation")
local path = require("worktrees.path")
local projects = require("worktrees.projects")
local registry = require("worktrees.registry")
local ui = require("worktrees.ui")
local worktrees = require("worktrees.worktrees")

describe("repository context", function()
  local project = { id = "/repo/.git", primary = "/repo", session = "session" }
  local other = { id = "/other/.git", primary = "/other" }

  before_each(function()
    stub(registry, "read", { projects = { [project.id] = project } })
    stub(navigation, "cwd", "/other/subdirectory")
    stub(git, "project", other)
    stub(projects, "pick", project)
  end)

  after_each(function()
    registry.read:revert()
    navigation.cwd:revert()
    git.project:revert()
    projects.pick:revert()
  end)

  it("uses an explicit choice before session or terminal context", function()
    assert.equals(other, projects.resolve({ session_id = "session" }, other))
    assert.stub(registry.read).was_not_called()
  end)

  it("resolves a project session without a focused block or cwd", function()
    assert.equals(project, projects.resolve({ session_id = "session" }))
    assert.stub(navigation.cwd).was_not_called()
    assert.stub(projects.pick).was_not_called()
  end)

  it("uses the terminal repository in an unmanaged session", function()
    assert.equals(other, projects.resolve({ session_id = "scratch", block_id = "shell" }))
    assert.stub(git.project).was_called_with("/other/subdirectory")
    assert.stub(projects.pick).was_not_called()
  end)

  it("asks for a project when the terminal has no repository", function()
    git.project:revert()
    stub(git, "project", nil, "not a Git repository")
    assert.equals(project, projects.resolve({}))
    assert.stub(projects.pick).was_called()
  end)
end)

describe("opening a repository", function()
  it("resumes a live project as-is even when opened by path", function()
    local project = { id = "/repo/.git", primary = "/repo", session = "session" }
    local pick = stub(ui, "pick", { text = project.primary })
    local resolve = stub(path, "resolve", project.primary)
    local discover = stub(git, "project", { id = project.id, primary = project.primary })
    local read = stub(registry, "read", { projects = { [project.id] = project } })
    local sessions = stub(navigation, "sessions", { session = {} })
    local open = stub(navigation, "open")
    local ctx = { session_id = "outside" }
    local ok, err = pcall(function()
      projects.run(ctx)
      assert.stub(open).was_called_with(ctx, project)
    end)
    for _, s in ipairs({ pick, resolve, discover, read, sessions, open }) do
      s:revert()
    end
    assert.is_true(ok, err)
  end)
end)

describe("worktree navigation", function()
  local old_rex
  before_each(function()
    old_rex = _G.rex
  end)
  after_each(function()
    _G.rex = old_rex
  end)

  it("reuses live tab IDs and ignores closed tabs without mutating saved state", function()
    _G.rex = {
      session = {
        view = function()
          return { active_window_id = "renamed", windows = { { window_id = "renamed" } } }
        end,
      },
    }
    local project = {
      session = "session",
      windows = { ["/active"] = { id = "renamed", recent = 4 }, ["/closed"] = { id = "closed" } },
    }
    local view = navigation.view(project, { session = { label = "renamed session" } })
    assert.equals("renamed", view.windows["/active"].id)
    assert.is_nil(view.windows["/closed"])
    assert.is_not_nil(project.windows["/closed"])
    assert.is_nil(navigation.view(project, {}).session)
  end)

  it("keeps Git order and marks live tabs regardless of saved history", function()
    local main, current, previous =
      { path = "/main" }, { path = "/current" }, { path = "/previous" }
    local view = {
      session = "repo",
      active = "current",
      windows = {
        ["/current"] = { id = "current", recent = 8 },
        ["/previous"] = { id = "previous", recent = 7 },
      },
    }
    local ordered = worktrees.entries(
      { main, current, previous, { path = "/gone", prunable = true } },
      view,
      "repo"
    )
    assert.equals(main, ordered[1].row)
    assert.is_false(ordered[1].open)
    assert.equals(current, ordered[2].row)
    assert.is_true(ordered[2].current)
    assert.equals(previous, ordered[3].row)
    assert.is_true(ordered[3].open)
    assert.equals(3, #ordered)
  end)
end)
