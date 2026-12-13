local cmd = require("worktrees.command")
local path = require("worktrees.path")
local M = {}

local function wt(dir, args, timeout)
  local argv = { "wt" }
  for _, arg in ipairs(args) do
    argv[#argv + 1] = arg
  end
  local result, err = cmd.run(argv, dir, timeout)
  if not result or not result.ok then
    local failure = cmd.failure(argv, result, err)
    if not result then
      failure = failure .. ". Make sure Worktrunk (wt) is on the Rex server's PATH."
    elseif failure:lower():find("approv") then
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

return M
