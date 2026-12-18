local package_name = (...):match("^(.*)%.")
local cmd = require(package_name .. ".command")
local path = require(package_name .. ".path")
local M = {}
local executable = "wt"

function M.configure(file)
  assert(file == nil or path.absolute(file), "wt must be an absolute path to Worktrunk")
  executable = file or "wt"
end

local function run(dir, timeout, ...)
  local argv = { executable, ... }
  local result, err = cmd.run(argv, dir, timeout)
  if not result or not result.ok then
    err = cmd.failure(argv, result, err)
    if not result and executable == "wt" then
      err = err .. ". Add Worktrunk to the Rex server's PATH or set wt in setup()."
    elseif err:lower():find("approv") then
      err = err .. "\nReview hook approvals in an interactive Worktrunk terminal."
    end
  end
  return result and result.stdout, err, result and cmd.line(result.stderr)
end

local function decode(out)
  local value = out and rex.json.decode(out)
  return type(value) == "table" and value or nil
end

function M.is_pr_reference(target)
  if target:match("^pr:%d+$") or target:match("^mr:%d+$") then
    return true
  end
  local url_path = target:match("^https?://[^/%s]+(/[^%s?#]+)")
  if not url_path then
    return false
  end
  local url = url_path .. "/"
  return url:match("^/[^/]+/[^/]+/pull/%d+/") ~= nil
    or url:match("^/.+/%-/merge_requests/%d+/") ~= nil
end

function M.switch(dir, target, create)
  local args = { "switch", "--no-cd", "--format=json" }
  if create then
    args[#args + 1] = "--create"
  end
  args[#args + 1] = target
  local out, err = run(dir, 60, unpack(args))
  local result = decode(out)
  if
    not result
    or not path.absolute(result.path)
    or type(result.branch) ~= "string"
    or result.branch == ""
    or (not M.is_pr_reference(target) and result.branch ~= target)
    or (result.action ~= "created" and result.action ~= "existing")
  then
    return nil, err or "Worktrunk did not report the requested checkout."
  end
  return result, err
end

local function results(out, err)
  local rows = out and out:match("^%s*%[") and decode(out)
  if not rows then
    return nil, err or "Worktrunk returned an unexpected result."
  end
  return rows, err
end

function M.preview(dir)
  local out, err = run(dir, 30, "step", "prune", "--dry-run", "--format=json")
  if err then
    return nil, err
  end
  local rows, failure = results(out)
  if not rows then
    return nil, failure
  end
  for _, row in ipairs(rows) do
    if
      type(row) ~= "table"
      or type(row.branch_deleted) ~= "boolean"
      or (row.branch ~= nil and type(row.branch) ~= "string")
      or not (
        (row.kind == "branch_only" and type(row.branch) == "string")
        or (
          (row.kind == "worktree" or row.kind == "current" or row.kind == "stale_worktree")
          and path.absolute(row.path)
        )
      )
    then
      return nil, "Worktrunk returned an unexpected cleanup preview. No cleanup was run."
    end
  end
  return rows
end

function M.cleanup(dir)
  local out, err, diagnostics = run(dir, 120, "step", "prune", "--foreground", "--format=json")
  local rows, failure = results(out, err)
  return rows, failure, diagnostics
end

function M.remove(dir, checkout)
  local rows, err =
    results(run(dir, 120, "remove", "--foreground", "--format=json", "--", checkout))
  local row = rows and rows[1]
  if
    not row
    or #rows ~= 1
    or row.kind ~= "worktree"
    or row.path ~= checkout
    or type(row.branch_outcome) ~= "string"
  then
    return nil, err or "Worktrunk did not confirm removal of the selected checkout."
  end
  return row, err
end

return M
