local navigation = require("worktrees.navigation")
local projects = require("worktrees.projects")
local removal = require("worktrees.removal")
local worktrees = require("worktrees.worktrees")
local worktrunk = require("worktrees.worktrunk")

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

function M.setup(options)
  worktrunk.configure(options and options.wt)
  action("projects", "Projects", projects.run)
  action("worktrees", "Worktrees", function(ctx)
    return worktrees.run(ctx, removal.run)
  end)
  action("new_worktree", "New Worktree", for_project("New Worktree", worktrees.new))
  action("remove_worktrees", "Remove Worktrees", for_project("Remove Worktrees", removal.run))
end

return M
