local package_name = (...):match("^(.*)%.")
local discovery = require(package_name .. ".discovery")
local git = require(package_name .. ".git")
local navigation = require(package_name .. ".navigation")
local path = require(package_name .. ".path")
local registry = require(package_name .. ".registry")
local ui = require(package_name .. ".ui")
local M = {}

function M.label(project)
  return path.display(path.name(project.primary))
end

local function entries(state)
  local by_path = {}
  for _, repo in pairs(state.projects) do
    by_path[repo.primary] = repo
  end
  local rows = {}
  for _, primary in ipairs(state.discovery and state.discovery.paths or {}) do
    rows[#rows + 1] = {
      primary = primary,
      name = path.name(primary),
      saved = by_path[primary],
    }
  end
  table.sort(rows, function(a, b)
    local recent_a = a.saved and a.saved.recent or 0
    local recent_b = b.saved and b.saved.recent or 0
    if recent_a ~= recent_b then
      return recent_a > recent_b
    end
    if a.name:lower() ~= b.name:lower() then
      return a.name:lower() < b.name:lower()
    end
    return a.primary < b.primary
  end)
  return rows
end

local function select_path(ctx, title, state)
  local rows = entries(state)
  local sessions = assert(navigation.sessions())
  local items = {}
  -- Reserve one row for Refresh within Rex's 2,000-item limit.
  for i = 1, math.min(#rows, 1999) do
    local row = rows[i]
    local session = row.saved and row.saved.session
    items[i] = {
      id = row.primary,
      title = path.display(row.name),
      subtitle = path.short(row.primary),
      detail = session
          and sessions[session]
          and (session == ctx.session_id and "Current" or "Open")
        or nil,
      icon = "folder",
    }
  end
  items[#items + 1] = { id = "refresh", title = "Refresh" }
  return ui.pick({
    title = #rows > 1999 and (title .. " · First 1,999") or title,
    placeholder = "Search repositories",
    items = items,
  })
end

function M.pick(ctx, title)
  local force = false
  while true do
    local state, err = discovery.inventory(force)
    if err then
      ui.notice("Could Not Discover Repositories", { err, "Check your roots and try Refresh." })
    end
    local choice = select_path(ctx, title, state)
    if not choice then
      return
    end
    if choice ~= "refresh" then
      local project, problem = git.project(choice)
      if not project or project.primary ~= choice then
        ui.notice("Cannot Open Repository", {
          problem or "This path is no longer the primary checkout.",
          "Choose Refresh to update the list.",
        })
        return
      end
      local saved = registry.read().projects[project.id]
      return (saved and saved.primary == project.primary) and saved or project
    end
    force = true
  end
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
  return (cwd and git.project(cwd)) or M.pick(ctx, "Choose Repository")
end

function M.run(ctx)
  local project = M.pick(ctx, "Repositories")
  if not project then
    return
  end
  if project.session and assert(navigation.sessions())[project.session] then
    return navigation.open(ctx, project)
  end
  local rows, err = git.inventory(project)
  if not rows then
    return ui.notice("Cannot Open " .. M.label(project), {
      err,
      "Choose Refresh to update the list.",
    })
  end
  assert(git.checkout(project, rows[1]))
  navigation.open(ctx, project, rows[1])
end

return M
