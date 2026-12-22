local package_name = (...):match("^(.*)%.")
local git = require(package_name .. ".git")
local navigation = require(package_name .. ".navigation")
local path = require(package_name .. ".path")
local projects = require(package_name .. ".projects")
local pull_requests = require(package_name .. ".pull_requests")
local registry = require(package_name .. ".registry")
local ui = require(package_name .. ".ui")
local wt = require(package_name .. ".worktrunk")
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

function M.entries(rows, view, current_session)
  local entries = {}
  for _, row in ipairs(rows) do
    if not row.prunable and not row.bare then
      local window = view.windows[row.path]
      local current = window ~= nil and current_session == view.session and window.id == view.active
      entries[#entries + 1] = {
        row = row,
        current = current,
        open = window ~= nil,
      }
    end
  end
  return entries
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

local function switch(ctx, project, target, create, base)
  local result, err = wt.switch(project.primary, target, create, base)
  if err and err:lower():find("needs approval", 1, true) then
    return ui.notice("Worktrunk Needs Approval", {
      "In this repository’s terminal, run:",
      "wt config approvals add",
      "Review each command before approving.",
      result and "Open the checkout from Worktrees." or "Check Worktrees before retrying.",
      result and result.path,
    })
  end
  if not result then
    return ui.notice("Could Not Open Worktree", {
      err,
      "The checkout may already exist.",
      "Check Worktrees before retrying.",
    })
  end
  if not err then
    local resolved, resolve_err = path.resolve(result.path)
    if resolved then
      local ok, open_err = pcall(open, ctx, project, { path = resolved, branch = result.branch })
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
  return exists and "checkout" or "missing"
end

local function create_or_checkout(ctx, project, name)
  local dir = project.primary
  local remotes = assert(git.remotes(dir))
  if #remotes == 0 then
    return switch(ctx, project, name, true)
  end

  local fetched, err = git.fetch_remotes(dir)
  local refs = assert(git.remote_refs(dir, remotes, name))
  if not fetched or (not refs.branch and not refs.base) then
    local title = fetched and "Remote Default Branch Unknown" or "Could Not Fetch Remotes"
    local action = "Create from Worktrunk’s default base"
    if refs.branch then
      action = "Check out the cached remote branch"
    elseif refs.base then
      action = "Create from cached " .. refs.base:sub(#"refs/remotes/" + 1)
    end
    local choice = ui.pick({
      title = title .. " · " .. projects.label(project),
      items = {
        { id = "cancel", title = "Cancel", subtitle = err and path.display(err) },
        { id = "continue", title = path.display(action) },
      },
    })
    if choice ~= "continue" then
      return
    end
  end
  if refs.branch then
    return switch(ctx, project, name, false)
  end
  return switch(ctx, project, name, true, refs.base)
end

local function open_branch(ctx, project, name)
  while name ~= nil do
    local rows = assert(git.inventory(project))
    if wt.is_pr_reference(name) then
      return switch(ctx, project, name, false)
    end
    local kind, matches = M.intent(project, rows, name)
    if kind == "open" then
      local row = choose_checkout(project, matches)
      if row then
        return open(ctx, project, row)
      end
      return
    elseif kind == "checkout" then
      return switch(ctx, project, name, false)
    elseif kind == "missing" then
      return create_or_checkout(ctx, project, name)
    end
    name = ui.input({
      title = "Invalid Branch Name · " .. projects.label(project),
      placeholder = "Enter a valid Git branch name",
      value = name,
      confirm = "Open Worktree",
    })
  end
end

function M.run(ctx, project)
  local rows = assert(git.inventory(project))
  local saved = registry.read().projects[project.id] or project
  local view = navigation.view(saved, assert(navigation.sessions()))
  local entries = M.entries(rows, view, ctx.session_id)
  local items, names = {}, {}
  for _, entry in ipairs(entries) do
    local name = path.display(entry.row.branch or "Detached HEAD")
    names[name] = (names[name] or 0) + 1
  end
  for i, entry in ipairs(entries) do
    local name = path.display(entry.row.branch or "Detached HEAD")
    items[i] = {
      id = tostring(i),
      title = name,
      subtitle = names[name] > 1 and path.short(entry.row.path) or nil,
      detail = entry.current and "Current" or (entry.open and "Open" or nil),
      icon = "branch",
    }
  end
  items[#items + 1] = { id = "prs", title = "Pull Requests…" }
  while true do
    local choice = ui.pick({
      title = "Worktrees · " .. projects.label(project),
      placeholder = "Search or enter a branch or PR URL",
      allow_other = true,
      items = items,
    })
    if choice == "prs" then
      local ref = pull_requests.pick(project)
      if ref then
        return open_branch(ctx, project, ref)
      end
    elseif type(choice) == "table" then
      return open_branch(ctx, project, choice.text)
    elseif choice then
      return open(ctx, project, entries[tonumber(choice)].row)
    else
      return
    end
  end
end

return M
