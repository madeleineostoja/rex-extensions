local discovery = require("repositories.discovery")
local navigation = require("repositories.navigation")
local projects = require("repositories.projects")
local removal = require("repositories.removal")
local worktrees = require("repositories.worktrees")
local wt = require("repositories.worktrunk")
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
  discovery.configure(options and options.roots)
  wt.configure(options and options.wt)
  action("repositories", "Repositories", projects.run)
  action("worktrees", "Worktrees", in_project(worktrees.run))
  action("cleanup_worktrees", "Clean Up Worktrees", in_project(removal.cleanup))
  action("remove_worktrees", "Remove Worktrees", in_project(removal.remove))
end

return M
