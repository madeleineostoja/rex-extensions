local navigation = require("worktrees.navigation")
local projects = require("worktrees.projects")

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

function M.setup()
  action("projects", "Projects", projects.run)
end

return M
