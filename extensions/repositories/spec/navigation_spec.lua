local discovery = require("repositories.discovery")
local git = require("repositories.git")
local navigation = require("repositories.navigation")
local projects = require("repositories.projects")
local registry = require("repositories.registry")
local ui = require("repositories.ui")
local worktrees = require("repositories.worktrees")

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

describe("repository new tabs", function()
  local old_rex, actions, bindings
  before_each(function()
    old_rex, actions, bindings = _G.rex, {}, {}
    _G.rex = {
      action = function(spec)
        actions[spec.name] = spec.run
      end,
      bind = function(key, name)
        bindings[key] = actions[name]
      end,
      layout = {
        block = function(spec)
          return spec
        end,
      },
      session = { new_window = stub().returns({ window_id = "extra" }) },
      client = { queue = stub() },
    }
    stub(registry, "read", { projects = { repo = { session = "repo", primary = "/main" } } })
  end)
  after_each(function()
    registry.read:revert()
    _G.rex = old_rex
  end)

  it("opens a focused shell at the primary checkout even from a linked worktree", function()
    require("repositories").setup()
    rex.call = stub().returns({ host_id = "local" })
    rex.session.describe_block = stub().returns({ block = { host_id = "local" } })
    bindings["cmd+t"]({ session_id = "repo", block_id = "linked" })
    assert.stub(rex.session.new_window).was_called_with({
      session_id = "repo",
      focus = true,
      layout = { flavor = "com.superlogical.terminal.shell", options = { cwd = "/main" } },
    })
    assert.stub(rex.client.queue).was_not_called()
  end)

  it("delegates unmanaged and remote sessions and unreadable state to Rex", function()
    require("repositories").setup({})
    local open = bindings["cmd+t"]
    open({ session_id = "scratch" })
    open({ session_id = "repo", server = "remote" })
    registry.read.invokes(function()
      error("unreadable registry")
    end)
    open({ session_id = "repo" })
    assert.stub(rex.client.queue).was_called(3)
    assert.stub(rex.client.queue).was_called_with("client.tab.new")
    assert.stub(rex.session.new_window).was_not_called()
  end)

  it("leaves the shortcut alone when disabled", function()
    require("repositories").setup({ new_tabs_in_repo = false })
    assert.is_nil(bindings["cmd+t"])
  end)
end)

describe("opening a repository", function()
  it("refreshes the inventory and resumes a live repository session as-is", function()
    local project = { id = "/repo/.git", primary = "/repo", session = "session", recent = 1 }
    local pick = stub(ui, "pick")
    local discover = stub(git, "project", { id = project.id, primary = project.primary })
    local state = { projects = { [project.id] = project }, discovery = { paths = {} } }
    local inventory = stub(discovery, "inventory").invokes(function(force)
      if force then
        state.discovery.paths = { "/alpha", project.primary }
      end
      return state
    end)
    local read = stub(registry, "read", state)
    pick.invokes(function(spec)
      assert.is_nil(spec.allow_other)
      if #spec.items == 1 then
        assert.equals("refresh", spec.items[1].id)
        return "refresh"
      end
      assert.equals(project.primary, spec.items[1].id)
      assert.equals("Open", spec.items[1].detail)
      assert.equals("/alpha", spec.items[2].id)
      return project.primary
    end)
    local sessions = stub(navigation, "sessions", { session = {} })
    local open = stub(navigation, "open")
    local ctx = { session_id = "outside" }
    local ok, err = pcall(function()
      projects.run(ctx)
      assert.stub(open).was_called_with(ctx, project)
      assert.stub(inventory).was_called_with(false)
      assert.stub(inventory).was_called_with(true)
      assert.stub(discover).was_called(1)
    end)
    for _, s in ipairs({ pick, discover, inventory, read, sessions, open }) do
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
