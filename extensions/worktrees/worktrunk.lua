local cmd = require("worktrees.command")
local path = require("worktrees.path")
local M = {}
local executable = "wt"

function M.configure(file)
  assert(file == nil or path.absolute(file), "wt must be an absolute path to Worktrunk")
  executable = file or "wt"
end

local function wt(dir, args, timeout)
  local argv = { executable }
  for _, arg in ipairs(args) do
    argv[#argv + 1] = arg
  end
  local result, err = cmd.run(argv, dir, timeout)
  if not result or not result.ok then
    local failure = cmd.failure(argv, result, err)
    if not result and executable == "wt" then
      failure = failure .. ". Add Worktrunk to the Rex server's PATH or set wt in setup()."
    elseif result and failure:lower():find("approv") then
      failure = failure
        .. "\nReview hook approvals in an interactive Worktrunk terminal, then retry."
    end
    return result and result.stdout, failure
  end
  return result.stdout
end

local function decode(out)
  local value = out and rex.json.decode(out)
  if type(value) == "table" then
    return value
  end
end

-- Select a stable wire format without changing the user's list configuration.
function M.list(dir, branches)
  local argv = { "--config-set", "list.json-schema=2", "list", "--format=json" }
  if branches then
    argv[#argv + 1] = "--branches"
  end
  local out, err = wt(dir, argv)
  local result = not err and decode(out)
  if
    not result
    or result.schema ~= 2
    or type(result.items) ~= "table"
    or type(result.repo) ~= "table"
  then
    return nil, err or "Unexpected Worktrunk inventory."
  end
  return result
end

function M.switch(dir, branch, base)
  local args = { "switch", "--no-cd", "--format=json" }
  if base then
    args[#args + 1] = "--create"
    args[#args + 1] = "--base=refs/heads/" .. base
  end
  args[#args + 1] = branch
  local out, err = wt(dir, args, 60)
  local result = decode(out)
  if
    not result
    or not path.absolute(result.path)
    or result.branch ~= branch
    or (result.action ~= "created" and result.action ~= "existing")
  then
    return nil,
      err or "Worktrunk did not return the requested worktree. Check Worktrees before retrying."
  end
  return result, err
end

function M.prune_preview(dir, any_age)
  local args = { "step", "prune", "--dry-run", "--format=json" }
  if any_age then
    args[#args + 1] = "--min-age=0s"
  end
  local out, err = wt(dir, args, 30)
  local rows = not err and decode(out)
  if not rows or not out:match("^%s*%[") then
    return nil, err or "Unexpected Worktrunk prune preview."
  end
  local indexed = {}
  for _, row in ipairs(rows) do
    if row.kind == "worktree" and path.absolute(row.path) then
      indexed[path.resolve(row.path) or row.path] = row
    end
  end
  return indexed
end

local function branch_setting(config)
  return config and config.remove and config.remove["delete-branch"]
end

function M.branch_policy(dir)
  local out, err = wt(dir, { "config", "show", "--format=json" })
  local show = not err and decode(out)
  if not show or not show.user or not show.system then
    return "configured", err or "Could not read Worktrunk branch retention settings."
  end
  -- The JSON does not expose the effective setting after system, pattern
  -- and legacy project-ID matching. Leave that resolution to Worktrunk.
  local config = show.user.config
  if not config then
    -- Without a user file this Worktrunk release omits the merged environment
    -- and system settings from the JSON. Do not infer defaults in that case.
    local env = cmd.output({ "/usr/bin/env", "-0" })
    if show.system.exists or not env or ("\0" .. env):find("\0WORKTRUNK_", 1, true) then
      return "configured"
    end
    config = {}
  end
  for _, project in pairs(config.projects or {}) do
    if branch_setting(project) ~= nil then
      return "configured"
    end
  end
  return branch_setting(config) == false and "keep" or "delete_integrated"
end

function M.remove(dir, row)
  local out, err = wt(dir, { "remove", "--foreground", "--format=json", "--", row.path }, 120)
  local rows = decode(out)
  local result = rows and rows[1]
  if
    not result
    or #rows ~= 1
    or result.kind ~= "worktree"
    or result.branch ~= row.branch
    or result.path ~= row.path
    or type(result.branch_outcome) ~= "string"
  then
    return nil, err or "Unexpected Worktrunk removal result; verify the checkout and branch."
  end
  return result, err
end

return M
