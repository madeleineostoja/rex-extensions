local git = require("worktrees.git")
local navigation = require("worktrees.navigation")
local path = require("worktrees.path")
local projects = require("worktrees.projects")
local registry = require("worktrees.registry")
local ui = require("worktrees.ui")
local wt = require("worktrees.worktrunk")
local M = {}

function M.matches(rows, name)
  local matches = {}
  for _, row in ipairs(rows) do
    if row.branch == name and not row.prunable and not row.bare then
      matches[#matches + 1] = row
    end
  end
  return matches
end

function M.order(rows, view, current_session)
  local ranked = {}
  for _, row in ipairs(rows) do
    if not row.prunable and not row.bare then
      local window = view.windows[row.path]
      local current = window ~= nil and current_session == view.session and window.id == view.active
      ranked[#ranked + 1] = {
        row = row,
        current = current,
        open = window ~= nil,
        recent = not current and window and window.recent or -1,
        order = #ranked,
      }
    end
  end
  table.sort(ranked, function(a, b)
    if a.recent ~= b.recent then
      return a.recent > b.recent
    elseif a.current ~= b.current then
      return a.current == true
    end
    return a.order < b.order
  end)
  return ranked
end

local function open(ctx, project, row)
  assert(git.checkout(project, row))
  navigation.open(ctx, project, row)
end

local function choose_checkout(project, matches)
  if #matches == 1 then
    return matches[1]
  end
  local items = {}
  for i, row in ipairs(matches) do
    items[i] =
      { id = tostring(i), title = path.display(row.branch), subtitle = path.short(row.path) }
  end
  local choice =
    ui.pick({ title = "Choose Checkout · " .. projects.label(project), items = items })
  return choice and matches[tonumber(choice)]
end

local function switch(ctx, project, name, create)
  local result, err = wt.switch(project.primary, name, create)
  if not result then
    return ui.notice("Could Not Open Worktree", {
      err,
      "Check Worktrees before retrying; setup may have created the checkout.",
    })
  end
  if not err then
    local resolved, resolve_err = path.resolve(result.path)
    if resolved then
      local ok, open_err = pcall(open, ctx, project, { path = resolved, branch = name })
      if ok then
        return
      end
      err = open_err
    else
      err = resolve_err
    end
  end
  return ui.notice("Worktree Created or Found", {
    result.path,
    tostring(err),
    "Open the existing checkout from Worktrees when ready.",
  })
end

function M.intent(project, rows, name)
  local matches = M.matches(rows, name)
  if #matches > 0 then
    return "open", matches
  end
  if not git.branch_name(project.primary, name) then
    return "invalid"
  end
  local exists, err = git.has_branch(project.primary, name)
  assert(exists ~= nil, err)
  return exists and "checkout" or "create"
end

function M.new(ctx, project, name)
  local title = "New Worktree · " .. projects.label(project)
  if name == nil then
    name = ui.input({ title = title, placeholder = "Branch name", confirm = "Open Worktree" })
  end
  while name ~= nil do
    local kind, matches = M.intent(project, assert(git.inventory(project)), name)
    if kind == "open" then
      local row = choose_checkout(project, matches)
      if row then
        return open(ctx, project, row)
      end
      return
    elseif kind ~= "invalid" then
      return switch(ctx, project, name, kind == "create")
    end
    name = ui.input({
      title = "Invalid Branch Name · " .. projects.label(project),
      placeholder = "Enter a valid Git branch name",
      value = name,
      confirm = "Open Worktree",
    })
  end
end

function M.run(ctx, project, cleanup, remove)
  while project do
    local rows = assert(git.inventory(project))
    local saved = registry.read().projects[project.id] or project
    local view = navigation.view(saved, assert(navigation.sessions()))
    local ranked = M.order(rows, view, ctx.session_id)
    local items, names, has_current = {}, {}, false
    for _, entry in ipairs(ranked) do
      local name = path.display(entry.row.branch or "Detached HEAD")
      names[name] = (names[name] or 0) + 1
      has_current = has_current or entry.current
    end
    for i, entry in ipairs(ranked) do
      local name = path.display(entry.row.branch or "Detached HEAD")
      items[i] = {
        id = tostring(i),
        title = name,
        subtitle = names[name] > 1 and path.short(entry.row.path) or nil,
        detail = entry.current and "Current"
          or (entry.open and (has_current and i == 1 and "Previous" or "Open") or nil),
        icon = "branch",
      }
    end
    items[#items + 1] = { id = "new", title = "New Worktree…", icon = "plus" }
    items[#items + 1] = { id = "cleanup", title = "Clean Up…" }
    items[#items + 1] = { id = "remove", title = "Remove Worktrees…" }
    items[#items + 1] = { id = "other", title = "Other Projects…" }
    local choice = ui.pick({
      title = "Worktrees · " .. projects.label(project),
      placeholder = "Search or enter a branch name",
      allow_other = true,
      items = items,
    })
    if choice == "other" then
      project = projects.pick(ctx, "Other Projects") or project
    elseif choice == "new" then
      return M.new(ctx, project)
    elseif choice == "cleanup" then
      return cleanup(ctx, project)
    elseif choice == "remove" then
      return remove(ctx, project)
    elseif type(choice) == "table" then
      return M.new(ctx, project, choice.text)
    elseif choice then
      return open(ctx, project, ranked[tonumber(choice)].row)
    else
      return
    end
  end
end

return M
