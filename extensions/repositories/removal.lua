local package_name = (...):match("^(.*)%.")
local git = require(package_name .. ".git")
local navigation = require(package_name .. ".navigation")
local path = require(package_name .. ".path")
local projects = require(package_name .. ".projects")
local registry = require(package_name .. ".registry")
local ui = require(package_name .. ".ui")
local wt = require(package_name .. ".worktrunk")
local M = {}

local function open_tabs(project)
  local saved = registry.read().projects[project.id] or project
  return navigation.view(saved, assert(navigation.sessions())).windows
end

local function checkout_map(rows)
  local by_path = {}
  for _, row in ipairs(rows) do
    if not row.prunable then
      by_path[row.path] = row
    end
  end
  return by_path
end

local function reconcile(project, before, removed, errors)
  local ok, save_err = pcall(function()
    local saved = registry.read().projects[project.id]
    if not saved or not next(saved.windows) then
      return
    end
    -- Include tabs opened during the prompt, but don't compare a later
    -- association with an inventory taken before that tab existed.
    local rows, err = git.inventory(project)
    local live = rows and checkout_map(rows)
    if err then
      errors[#errors + 1] = "Could not check remaining checkouts: " .. err
    end
    local gone = {}
    for checkout, window in pairs(saved.windows) do
      local prior = before[checkout]
      if
        (live and not live[checkout]) or (removed[checkout] and prior and prior.id == window.id)
      then
        gone[checkout] = window.id
      end
    end
    if next(gone) then
      registry.update(function(state)
        local p = state.projects[project.id]
        if p then
          for checkout, id in pairs(gone) do
            if p.windows[checkout] and p.windows[checkout].id == id then
              p.windows[checkout] = nil
            end
          end
        end
      end)
    end
  end)
  if not ok then
    errors[#errors + 1] = "Could not update tab associations: " .. tostring(save_err)
  end
end

local function name(row)
  return path.display(row.branch or (row.path and path.name(row.path)) or "Stale worktree")
end

function M.preview_rows(rows, windows)
  local items = { { id = "cancel", title = "Cancel" } }
  local names = {}
  for _, row in ipairs(rows) do
    names[name(row)] = (names[name(row)] or 0) + 1
  end
  for i, row in ipairs(rows) do
    local title = name(row)
    local detail = {}
    if row.kind == "stale_worktree" or (row.kind == "branch_only" and row.path) then
      detail[#detail + 1] = "Stale entry"
    elseif row.kind == "branch_only" then
      detail[#detail + 1] = "Branch only"
    end
    if row.path and row.branch and row.branch_deleted == false then
      detail[#detail + 1] = "Keep branch"
    end
    if windows[row.path] then
      detail[#detail + 1] = "Open in Rex"
    end
    items[#items + 1] = {
      id = tostring(i),
      title = title,
      subtitle = names[title] > 1 and row.path and path.short(row.path) or nil,
      detail = #detail > 0 and table.concat(detail, " · ") or nil,
      icon = "branch",
    }
  end
  items[#items + 1] = {
    id = "cleanup",
    title = "Clean Up",
    subtitle = "Worktrunk checks again. Ignored files may be lost; tabs stay open.",
  }
  return items
end

local function result_key(row)
  return table.concat({ row.kind, row.branch or "", row.path or "" }, "\0")
end

-- A failed batch can still report successful removals.
local function check_results(project, windows, expected, errors, rows, err, diagnostics)
  if err then
    errors[#errors + 1] = err
  end
  local removed = {}
  for _, row in ipairs(rows or {}) do
    if type(row) == "table" and row.kind and type(row.branch_outcome) == "string" then
      local key = result_key(row)
      if expected[key] and row.path then
        removed[row.path] = true
      end
      expected[key] = nil
      if row.branch_outcome == "retained_failed" or row.branch_outcome == "retained_raced" then
        errors[#errors + 1] = name(row) .. ": local branch could not be deleted."
      end
    end
  end
  if rows and next(expected) then
    for _, label in pairs(expected) do
      errors[#errors + 1] = label .. ": not reported removed."
    end
    if not err and diagnostics and diagnostics ~= "" then
      errors[#errors + 1] = diagnostics
    end
  end
  reconcile(project, windows, removed, errors)
end

function M.cleanup(_, project)
  assert(git.inventory(project))
  local identity = assert(git.repository_identity(project))
  local title = "Clean Up · " .. projects.label(project)
  git.fetch_remotes(project.primary)
  local candidates = assert(wt.preview(project.primary))
  if #candidates == 0 then
    return ui.notice(title, { "Nothing eligible for cleanup." })
  end
  local windows = open_tabs(project)
  local items = M.preview_rows(candidates, windows)
  while true do
    local choice = ui.pick({ title = title, items = items })
    if not choice or choice == "cancel" then
      return
    elseif choice == "cleanup" then
      break
    end
  end

  assert(git.inventory(project))
  assert(
    git.repository_identity(project) == identity,
    "The repository was replaced while the preview was open. Reopen Clean Up."
  )
  local expected, errors = {}, {}
  for _, row in ipairs(candidates) do
    expected[result_key(row)] = name(row)
  end
  check_results(project, windows, expected, errors, wt.cleanup(project.primary))
  if #errors > 0 then
    ui.notice("Check Cleanup Results · " .. projects.label(project), errors)
  end
end

function M.same_checkout(row, current, identity)
  return current
    and not current.locked
    and row.branch == current.branch
    and row.head == current.head
    and row.identity ~= nil
    and row.identity == identity
end

function M.remove(_, project)
  local rows = assert(git.inventory(project))
  local windows = open_tabs(project)
  local items, candidates, names = {}, {}, {}
  for i = 2, #rows do
    local row = rows[i]
    if not row.locked and not row.prunable and not row.bare then
      row.identity = git.identity(project, row)
      if row.identity then
        candidates[#candidates + 1] = row
        names[name(row)] = (names[name(row)] or 0) + 1
      end
    end
  end
  for i, row in ipairs(candidates) do
    items[i] = {
      id = tostring(i),
      title = name(row),
      subtitle = names[name(row)] > 1 and path.short(row.path) or nil,
      detail = windows[row.path] and "Open · tab stays open" or nil,
      icon = "branch",
    }
  end
  local title = "Remove Worktrees · " .. projects.label(project)
  if #items == 0 then
    return ui.notice(title, { "No linked worktrees to remove." })
  end
  git.fetch_remotes(project.primary)
  local choices = ui.pick({
    title = title,
    placeholder = "May delete ignored files and integrated local branches",
    items = items,
    multiple = true,
    confirm = "Remove Selected",
  })
  if not choices or #choices == 0 then
    return
  end

  local current = checkout_map(assert(git.inventory(project)))
  local paths, expected, errors = {}, {}, {}
  for _, choice in ipairs(choices) do
    local row = candidates[tonumber(choice)]
    local live = current[row.path]
    if M.same_checkout(row, live, live and git.identity(project, live)) then
      paths[#paths + 1] = row.path
      expected[result_key({ kind = "worktree", path = row.path, branch = row.branch })] = row.path
    else
      errors[#errors + 1] = row.path
        .. ": Checkout changed; select it again if you still want to remove it."
    end
  end

  if #paths > 0 then
    check_results(project, windows, expected, errors, wt.remove(project.primary, paths))
  end
  if #errors > 0 then
    ui.notice("Check Removal Results · " .. projects.label(project), errors)
  end
end

return M
