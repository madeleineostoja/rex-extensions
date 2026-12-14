local git = require("worktrees.git")
local navigation = require("worktrees.navigation")
local path = require("worktrees.path")
local registry = require("worktrees.registry")
local ui = require("worktrees.ui")
local M = {}

function M.label(project)
  return path.display(path.name(project.primary))
end

local function from_path(ctx, input)
  local home = os.getenv("HOME")
  if input == "~" and home then
    input = home
  elseif input:sub(1, 2) == "~/" and home then
    input = path.join(home, input:sub(3))
  elseif not path.absolute(input) then
    input = path.join(navigation.cwd(ctx) or home or "/", input)
  end
  local dir, err = path.resolve(input)
  if not dir then
    return nil, err
  end
  local project, problem = git.project(dir)
  if not project then
    return nil, problem
  end
  local saved = registry.read().projects[project.id]
  return (saved and saved.primary == project.primary) and saved or project
end

local function open_path(ctx, input)
  local hint = "Repository path"
  while true do
    if input and input ~= "" then
      local project, err = from_path(ctx, input)
      if project then
        return project
      end
      hint = path.display(err or "Choose a local Git checkout.")
    end
    input = ui.input({ title = "Open Repository", placeholder = hint, value = input })
    if input == nil then
      return nil
    end
  end
end

function M.pick(ctx, title)
  local state = registry.read()
  if not next(state.projects) then
    return open_path(ctx)
  end
  local sessions = assert(navigation.sessions())
  local items, names = {}, {}
  local projects = registry.sorted(state)
  for _, p in ipairs(projects) do
    local name = M.label(p)
    names[name] = (names[name] or 0) + 1
  end
  for _, p in ipairs(projects) do
    local name = M.label(p)
    local detail
    if p.session and sessions[p.session] then
      detail = p.session == ctx.session_id and "Current" or "Open"
    end
    items[#items + 1] = {
      id = p.id,
      title = name,
      subtitle = names[name] > 1 and path.short(p.primary) or nil,
      detail = detail,
      icon = "folder",
    }
  end
  items[#items + 1] = { id = "open", title = "Open Repository…", icon = "plus" }
  local choice = ui.pick({
    title = title,
    placeholder = "Search or enter a repository path",
    items = items,
    allow_other = true,
  })
  if choice == "open" or type(choice) == "table" then
    return open_path(ctx, type(choice) == "table" and choice.text or nil)
  end
  return state.projects[choice]
end

function M.resolve(ctx, explicit)
  if explicit then
    return explicit
  end
  if ctx.session_id then
    for _, p in pairs(registry.read().projects) do
      if p.session == ctx.session_id then
        return p
      end
    end
  end
  local cwd = navigation.cwd(ctx)
  return (cwd and git.project(cwd)) or M.pick(ctx, "Choose Project")
end

function M.run(ctx)
  local project = M.pick(ctx, "Projects")
  if not project then
    return
  end
  if project.session and assert(navigation.sessions())[project.session] then
    return navigation.open(ctx, project)
  end
  local rows, err = git.inventory(project)
  if not rows then
    local actual = git.project(project.primary)
    -- A different repository at this path is not the saved project. Don't
    -- discard recents on ambiguous errors (e.g. an unmounted volume).
    if actual and actual.id ~= project.id then
      registry.update(function(state)
        local saved = state.projects[project.id]
        if saved and saved.session == project.session then
          state.projects[project.id] = nil
        end
      end)
    end
    return ui.notice("Cannot Open " .. M.label(project), {
      err,
      "If the repository moved, use Open Repository to open its new path.",
    })
  end
  assert(git.checkout(project, rows[1]))
  navigation.open(ctx, project, rows[1])
end

return M
