local navigation = require("worktrees.navigation")
local projects = require("worktrees.projects")
local removal = require("worktrees.removal")
local worktrees = require("worktrees.worktrees")
local wt = require("worktrees.worktrunk")
local M = {}

local function action(name, title, run)
  rex.action({
    name = name,
    title = title,
    category = "Repositories",
    run = function(ctx)
      assert(navigation.local_context(ctx))
      return run(ctx)
    end,
  })
end

local function in_project(run)
  return function(ctx)
    local project = projects.resolve(ctx)
    if project then
      return run(ctx, project)
    end
  end
end

function M.setup(options)
  wt.configure(options and options.wt)
  action("repositories", "Repositories", projects.run)
  action("worktrees", "Worktrees", in_project(worktrees.run))
  action("cleanup_worktrees", "Clean Up Worktrees", in_project(removal.cleanup))
  action("remove_worktrees", "Remove Worktrees", in_project(removal.remove))
end

return M
