local git = require("worktrees.git")
local navigation = require("worktrees.navigation")
local path = require("worktrees.path")
local projects = require("worktrees.projects")
local registry = require("worktrees.registry")
local ui = require("worktrees.ui")
local wt = require("worktrees.worktrunk")
local M = {}

local title = "Remove Worktrees"

function M.eligible(row, primary, default, rows)
  if
    not path.absolute(row.path)
    or row.path == primary
    or row.bare
    or row.locked
    or row.prunable
    or row.detached
    or not row.branch
    or row.branch == default
    or not row.head
    or not row.head:find("[1-9a-f]")
  then
    return false
  end
  for _, other in ipairs(rows) do
    if row ~= other and path.under(other.path, row.path) then
      return false
    end
  end
  return true
end

function M.open_state(checkout, evidence)
  if evidence.managed[checkout] then
    return "open"
  end
  for _, cwd in ipairs(evidence.directories) do
    if path.under(cwd, checkout) then
      return "open"
    end
  end
  return evidence.complete and "closed" or "unknown"
end

function M.preselected(row, aged)
  local candidate = aged and aged[row.path]
  return row.integrated == true
    and candidate ~= nil
    and candidate.branch == row.branch
    and row.open == "closed"
end

local branch_copy = {
  delete = "Expected to delete the integrated local branch",
  keep = "Expected to keep the local branch",
  configured = "Integrated branch: Worktrunk applies configured retention",
  unknown = "Worktrunk applies retention; it can delete integrated local branches",
}

local function expectation(row, preview, policy)
  if policy == "keep" then
    return "keep"
  elseif not preview then
    return "unknown"
  end
  local candidate = preview[row.path]
  if candidate and candidate.branch == row.branch then
    if candidate.branch_deleted == false then
      return "keep"
    elseif candidate.branch_deleted == true then
      return policy == "delete_integrated" and "delete" or "configured"
    end
    return "unknown"
  end
  return "keep"
end

local function topology(p)
  assert(git.verify(p))
  local rows = assert(git.worktrees(p.primary))
  for _, row in ipairs(rows) do
    if not row.prunable then
      row.path = path.resolve(row.path) or row.path
    end
  end
  return rows
end

local function scan(p, wanted)
  local data = assert(wt.list(p.primary))
  local default = data.repo.default_branch
  assert(
    type(default) == "string",
    "Worktrunk did not identify the default branch; removal is unavailable."
  )
  local aged, age_err
  if not wanted then
    aged, age_err = wt.prune_preview(p.primary)
  end
  -- This second preview is only for the branch outcome, never for ticking rows.
  local preview, preview_err = wt.prune_preview(p.primary, true)
  local policy, policy_err = wt.branch_policy(p.primary)
  local evidence = assert(navigation.open_evidence(p))
  local rows = topology(p)
  local result = {}
  for _, row in ipairs(rows) do
    if
      (not wanted or wanted == row.path)
      and not path.under(p.id, row.path)
      and M.eligible(row, p.primary, default, rows)
    then
      local identity = git.clean_checkout(p, row)
      if identity then
        row.identity = identity
        row.open = M.open_state(row.path, evidence)
        row.outcome = expectation(row, preview, policy)
        row.integrated = preview and preview[row.path] and preview[row.path].branch == row.branch
        row.selected = M.preselected(row, aged)
        row.default = default
        result[#result + 1] = row
      end
    end
  end
  return result, age_err or preview_err or policy_err
end

function M.unchanged(before, after)
  if not after then
    return nil, "The checkout is no longer eligible or present."
  end
  if
    before.path ~= after.path
    or before.identity ~= after.identity
    or before.branch ~= after.branch
    or before.head ~= after.head
  then
    return nil, "The checkout identity or branch tip changed."
  end
  if
    before.default ~= after.default
    or before.outcome ~= after.outcome
    or before.integrated ~= after.integrated
  then
    return nil, "The expected branch outcome changed."
  end
  if before.open ~= after.open then
    return nil, "The Rex terminal warning changed."
  end
  return true
end

local function warning(open)
  if open == "open" then
    return "Open in Rex. Shells can be left in a deleted directory; editors may have unsaved buffers and processes may fail."
  elseif open == "unknown" then
    return "Rex could not check every terminal. If open, shells and processes can fail and editors may have unsaved buffers."
  end
  return "No open Rex terminal found. Other apps and processes were not checked."
end

local function confirm(p, selected)
  local items = {
    { id = "cancel", title = "Cancel" },
    { id = "warning", title = "Ignored files can be lost", subtitle = path.display(p.primary) },
  }
  for _, row in ipairs(selected) do
    if row.open ~= "closed" then
      items[#items + 1] = {
        id = "terminal_warning",
        title = "Open terminals stay running",
        subtitle = "Shells and processes may fail; editors may have unsaved buffers.",
      }
      break
    end
  end
  for i, row in ipairs(selected) do
    items[#items + 1] = {
      id = tostring(i),
      title = path.display(row.path),
      subtitle = path.display(row.branch) .. " · " .. branch_copy[row.outcome],
      detail = row.open == "open" and "Open in Rex"
        or (row.open == "unknown" and "Open status unknown" or nil),
    }
  end
  items[#items + 1] = {
    id = "remove",
    title = "Remove " .. #selected .. (#selected == 1 and " Worktree" or " Worktrees"),
    subtitle = "Remove only the listed checkouts",
  }
  -- A path row opens its full warning, never a destructive action.
  while true do
    local choice = ui.pick({ title = "Confirm Removal · " .. projects.label(p), items = items })
    if not choice or choice == "cancel" then
      return false
    elseif choice == "remove" then
      return true
    end
    local row = selected[tonumber(choice)]
    if
      row
      and not ui.notice(
        path.display(row.path),
        { branch_copy[row.outcome], warning(row.open) },
        "Back to Review"
      )
    then
      return false
    end
  end
end

local summaries = {
  deleted = "Local branch deleted",
  not_attempted = "Local branch retained",
  retained_unmerged = "Local branch retained (unmerged)",
  retained_checked_out = "Local branch retained (checked out elsewhere)",
  retained_raced = "Local branch retained (changed during removal)",
  retained_failed = "Checkout removed, but branch deletion failed",
}

local function forget_window(p, checkout)
  registry.update(function(state)
    local saved = state.projects[p.id]
    if saved and saved.primary == p.primary then
      saved.windows[checkout] = nil
    end
  end)
end

local function removed(p, row)
  local rows = git.worktrees(p.primary)
  if not rows then
    return false
  end
  for _, current in ipairs(rows) do
    if (path.resolve(current.path) or current.path) == row.path and not current.prunable then
      return false
    end
  end
  return true
end

local function execute(p, row)
  -- Only non-interactive operations are protected here. Errors on one path
  -- must not erase diagnostics from earlier paths or expand the selection.
  local ok, current = pcall(scan, p, row.path)
  if not ok then
    return "Skipped: " .. tostring(current)
  end
  local same, why = M.unchanged(row, current[1])
  if not same then
    return "Skipped: " .. why
  end
  local result, err = wt.remove(p.primary, row)
  local gone = result ~= nil or removed(p, row)
  local note
  if gone then
    local saved, save_err = pcall(forget_window, p, row.path)
    if not saved then
      note = " Could not save the tab association: " .. tostring(save_err)
    end
  end
  if result then
    return (summaries[result.branch_outcome] or ("Branch outcome: " .. result.branch_outcome))
      .. (err and (". Worktrunk reported: " .. err) or "")
      .. (note or "")
  end
  if gone then
    local tip = git.branch_tip(p.primary, row.branch)
    return "Checkout gone; "
      .. (tip and "local branch still exists" or "could not verify the local branch")
      .. ". Worktrunk reported: "
      .. tostring(err)
      .. (note or "")
  end
  return "Not confirmed removed: " .. tostring(err)
end

function M.run(_, p)
  local candidates, err = scan(p)
  if #candidates == 0 then
    ui.notice(title .. " · " .. projects.label(p), { err or "No eligible worktrees." })
    return
  end
  if err then
    local next_step = ui.pick({
      title = "Removal Preview Incomplete · " .. projects.label(p),
      items = {
        { id = "cancel", title = "Cancel" },
        { id = "continue", title = "Review candidates", subtitle = path.display(err) },
      },
    })
    if next_step ~= "continue" then
      return
    end
  end
  local items = {}
  for i, row in ipairs(candidates) do
    local detail
    if row.open == "open" then
      detail = "Open in Rex"
    elseif row.open == "unknown" then
      detail = "Open status unknown"
    elseif row.integrated then
      detail = "Integrated"
    elseif not err then
      detail = "Unmerged"
    end
    items[#items + 1] = {
      id = tostring(i),
      title = path.display(row.branch),
      subtitle = path.short(row.path),
      icon = "branch",
      detail = detail,
      selected = row.selected and not err,
    }
  end
  local choices = ui.pick({
    title = title .. " · " .. projects.label(p),
    items = items,
    multiple = true,
    confirm = "Review selected",
  })
  if not choices or #choices == 0 then
    return
  end
  local selected = {}
  for _, id in ipairs(choices) do
    selected[#selected + 1] = candidates[tonumber(id)]
  end
  if not confirm(p, selected) then
    return
  end
  local results = {}
  for i, row in ipairs(selected) do
    local ok, outcome = pcall(execute, p, row)
    results[#results + 1] = {
      id = tostring(i),
      title = path.display(row.path),
      subtitle = path.display(ok and outcome or ("Check the outcome: " .. tostring(outcome))),
    }
  end
  results[#results + 1] = { id = "done", title = "Done" }
  ui.pick({ title = "Removal Results · " .. projects.label(p), items = results })
end

return M
