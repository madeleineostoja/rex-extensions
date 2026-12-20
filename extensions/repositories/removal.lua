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

local function preview_key(row)
  return table.concat({ row.kind, row.branch or "", row.path or "" }, "\0")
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
  local rows, err, diagnostics = wt.cleanup(project.primary)
  local removed, expected, errors = {}, {}, {}
  if err then
    errors[#errors + 1] = err
  end
  for _, row in ipairs(candidates) do
    expected[preview_key(row)] = true
  end
  for _, row in ipairs(rows or {}) do
    expected[preview_key(row)] = nil
    if row.path then
      removed[row.path] = true
    end
    if row.branch_outcome == "retained_failed" or row.branch_outcome == "retained_raced" then
      errors[#errors + 1] = name(row) .. ": local branch could not be deleted."
    end
  end
  if rows and next(expected) then
    for _, row in ipairs(candidates) do
      if expected[preview_key(row)] then
        errors[#errors + 1] = name(row) .. ": not reported cleaned up."
      end
    end
    if not err and diagnostics and diagnostics ~= "" then
      errors[#errors + 1] = diagnostics
    end
  end
  reconcile(project, windows, removed, errors)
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

  local removed, errors = {}, {}
  for _, choice in ipairs(choices) do
    local row = candidates[tonumber(choice)]
    local latest, err = git.inventory(project)
    if latest then
      local current = checkout_map(latest)[row.path]
      local identity = current and git.identity(project, current)
      if M.same_checkout(row, current, identity) then
        local result
        result, err = wt.remove(project.primary, row.path)
        if result then
          removed[row.path] = true
          if
            result.branch_outcome == "retained_failed"
            or result.branch_outcome == "retained_raced"
          then
            err = err or "Checkout removed; local branch could not be deleted."
          end
        end
      else
        err = "Checkout changed; select it again if you still want to remove it."
      end
    end
    if err then
      errors[#errors + 1] = row.path .. ": " .. err
    end
  end
  reconcile(project, windows, removed, errors)
  if #errors > 0 then
    ui.notice("Check Removal Results · " .. projects.label(project), errors)
  end
end

return M
