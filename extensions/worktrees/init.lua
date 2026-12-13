local navigation = require("worktrees.navigation")
local projects = require("worktrees.projects")
local worktrees = require("worktrees.worktrees")

local M = {}

local function action(name, title, run)
  rex.action({
    name = name,
    title = title,
    category = "Projects",
    run = function(ctx)
      assert(navigation.local_context(ctx))
      return run(ctx)
    end,
  })
end

local function for_project(title, run)
  return function(ctx)
    local p = worktrees.choose(ctx, title, projects.infer(ctx))
    if p then
      return run(ctx, p)
    end
  end
end

function M.setup()
  action("projects", "Projects", projects.run)
  action("worktrees", "Worktrees", worktrees.run)
  action("new_worktree", "New Worktree", for_project("New Worktree", worktrees.new))
end

return M
