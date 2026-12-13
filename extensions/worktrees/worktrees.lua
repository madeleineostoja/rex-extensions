local git = require("worktrees.git")
local navigation = require("worktrees.navigation")
local path = require("worktrees.path")
local projects = require("worktrees.projects")
local registry = require("worktrees.registry")
local ui = require("worktrees.ui")
local wt = require("worktrees.worktrunk")
local M = {}

function M.choose(ctx, action, project)
  if not project then
    project = M.change_project(ctx, action)
  end
  while project do
    local choice = ui.pick({
      title = action .. " · " .. projects.label(project),
      items = {
        { id = "continue", title = "Continue", subtitle = path.short(project.primary) },
        { id = "change", title = "Change Project" },
      },
    })
    if choice == "continue" then
      return project
    elseif choice == "change" then
      project = M.change_project(ctx, action)
    else
      return nil
    end
  end
end

function M.change_project(ctx, action)
  return projects.pick(ctx, action .. " · Choose Project")
end

local function inventory(project, branches)
  assert(git.verify(project))
  local data = assert(wt.list(project.primary, branches))
  local checkouts, local_branches = {}, {}
  for _, item in ipairs(data.items) do
    local checkout = item.worktree
    if checkout and path.absolute(checkout.path) then
      checkouts[#checkouts + 1] = {
        path = path.resolve(checkout.path) or checkout.path,
        branch = not checkout.detached and item.branch or nil,
        state = item.display and item.display.state,
      }
    end
    if branches and not item.remote and type(item.branch) == "string" then
      local_branches[item.branch] = true
    end
  end
  return checkouts, local_branches, data.repo.default_branch
end

local function open(ctx, project, row)
  local actual = git.checkout(row.path)
  if
    not actual
    or actual.path ~= row.path
    or actual.id ~= project.id
    or actual.branch ~= row.branch
  then
    error(
      "Checkout changed or is unavailable: " .. path.display(row.path) .. ". Reopen Worktrees.",
      0
    )
  end
  local label = actual.branch and path.display(actual.branch) or "Detached HEAD"
  assert(navigation.open(ctx, project, row.path, label))
end

local function exact_rows(rows, name)
  local matches = {}
  for _, row in ipairs(rows) do
    if row.branch == name then
      matches[#matches + 1] = row
    end
  end
  return matches
end

local function current_branch(ctx, project)
  if ctx.session_id and ctx.block_id then
    local process = rex.call("com.superlogical.terminal.process", {
      session_id = ctx.session_id,
      block_id = ctx.block_id,
    })
    local foreground = process and process.foreground
    if foreground and path.absolute(foreground.cwd) then
      local checkout = git.checkout(foreground.cwd)
      if checkout and checkout.id == project.id then
        return checkout.branch
      end
    end
  end
end

local function base_for(ctx, p, name, branches, default)
  local items, added, remaining = {}, {}, {}
  local function add(branch, detail)
    if branch and branches[branch] and not added[branch] then
      items[#items + 1] =
        { id = branch, title = path.display(branch), detail = detail, icon = "branch" }
      added[branch] = true
    end
  end
  add(default, "Default branch")
  add(current_branch(ctx, p), "Current branch")
  for branch in pairs(branches) do
    if not added[branch] then
      remaining[#remaining + 1] = branch
    end
  end
  table.sort(remaining)
  for _, branch in ipairs(remaining) do
    add(branch)
  end
  if #items == 0 then
    return nil, "No local base branch exists. Create an initial commit first."
  end
  return ui.pick({
    title = "Base for " .. path.display(name) .. " · " .. projects.label(p),
    items = items,
  })
end

local function create(ctx, p, name)
  local rows, branches, default = inventory(p, true)
  local matches = exact_rows(rows, name)
  if #matches > 0 then
    local target = matches[1]
    if #matches > 1 then
      local items = {}
      for i, row in ipairs(matches) do
        items[i] =
          { id = tostring(i), title = path.display(name), subtitle = path.display(row.path) }
      end
      local choice = ui.pick({ title = "Choose Checkout · " .. projects.label(p), items = items })
      target = choice and matches[tonumber(choice)]
    end
    if target then
      open(ctx, p, target)
    end
    return true
  end

  if not git.branch_name(p.primary, name) then
    return nil, "Enter a valid Git branch name."
  elseif name == "@" or name == "-" or name == "^" then
    return nil,
      "Worktrunk treats this name as a shortcut. Choose another name or check it out outside Rex."
  end

  local base
  local tip = branches[name] and git.branch_tip(p.primary, name)
  if tip then
    local choice = ui.pick({
      title = "Check Out " .. path.display(name) .. " · " .. projects.label(p),
      items = {
        { id = "cancel", title = "Cancel" },
        { id = "create", title = "Create Worktree", subtitle = "Use the existing branch" },
      },
    })
    if choice ~= "create" then
      return true
    end
  else
    local err
    base, err = base_for(ctx, p, name, branches, default)
    if not base then
      return not err, err
    end
  end

  local saved = registry.read().projects[p.id]
  assert(saved and saved.primary == p.primary, "The project changed. Choose it again.")
  assert(git.verify(p))
  local latest = git.branch_tip(p.primary, name)
  if tip ~= latest and (tip or latest) then
    return nil, "The branch changed while the prompt was open. Review it again."
  end
  if base and not git.branch_tip(p.primary, base) then
    return nil, "The base no longer resolves to a local branch. Choose a base again."
  end
  local result, err = wt.switch(p.primary, name, base)
  if not result then
    return nil, err .. "\nCheck Worktrees before retrying."
  end
  if err then
    error(
      "Worktree exists at " .. path.display(result.path) .. ". Reopen it from Worktrees.\n" .. err,
      0
    )
  end
  local resolved = path.resolve(result.path)
  if not resolved then
    error(
      "Worktrunk reported "
        .. path.display(result.path)
        .. ", but it is unavailable. Check Worktrees.",
      0
    )
  end
  local opened, open_err = pcall(open, ctx, p, { path = resolved, branch = name })
  if not opened then
    error(
      "Worktree exists at "
        .. path.display(resolved)
        .. ". Reopen it from Worktrees.\n"
        .. tostring(open_err),
      0
    )
  end
  return true
end

function M.new(ctx, p, name)
  local previous
  while true do
    if name == nil then
      name = ui.input({
        title = "New Worktree · " .. projects.label(p),
        placeholder = "Enter an existing or new branch name",
        value = previous,
      })
      if name == nil then
        return
      end
    end
    local done, err = create(ctx, p, name)
    if done then
      return
    end
    local choice = ui.pick({
      title = "Could Not Open Worktree · " .. projects.label(p),
      items = {
        { id = "retry", title = "Edit Branch Name", subtitle = path.display(err) },
        { id = "cancel", title = "Cancel" },
      },
    })
    if choice ~= "retry" then
      return
    end
    previous, name = name, nil
  end
end

function M.run(ctx, remove)
  local p = projects.infer(ctx) or M.change_project(ctx, "Worktrees")
  while p do
    local rows = inventory(p)
    local sessions = assert(navigation.sessions())
    local view = assert(navigation.project_view(p, sessions))
    assert(navigation.reconcile(p, sessions, view))
    local items = {}
    for i, row in ipairs(rows) do
      local window = p.windows[row.path]
      local detail
      if window then
        detail = p.session == ctx.session_id and view.active_window_id == window and "Current"
          or "Open"
      elseif row.state == "integrated" or row.state == "empty" then
        detail = "Integrated"
      end
      items[#items + 1] = {
        id = tostring(i),
        title = path.display(row.branch or "Detached HEAD"),
        subtitle = path.short(row.path),
        detail = detail,
        icon = "branch",
      }
    end
    items[#items + 1] = { id = "new", title = "New Worktree", icon = "plus" }
    items[#items + 1] = { id = "remove", title = "Remove Worktrees" }
    items[#items + 1] = { id = "change", title = "Change Project" }
    local choice = ui.pick({
      title = "Worktrees · " .. projects.label(p),
      placeholder = "Search or enter a new branch name",
      allow_other = true,
      items = items,
    })
    if choice == "change" then
      p = M.change_project(ctx, "Worktrees")
    elseif choice == "new" then
      return M.new(ctx, p)
    elseif choice == "remove" then
      return remove(ctx, p)
    elseif type(choice) == "table" then
      return M.new(ctx, p, choice.text)
    elseif choice then
      return open(ctx, p, rows[tonumber(choice)])
    else
      return
    end
  end
end

return M
