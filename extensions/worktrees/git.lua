local cmd = require("worktrees.command")
local path = require("worktrees.path")
local M = {}

local function git(cwd, ...)
  return cmd.output({ "git", ... }, cwd)
end

function M.worktrees(cwd)
  local out, err = git(cwd, "worktree", "list", "--porcelain", "-z")
  if not out then
    return nil, err
  end
  local rows, row = {}, nil
  for field in out:gmatch("([^%z]+)%z") do
    local key, value = field:match("^(%S+) ?(.*)$")
    if key == "worktree" then
      row = { path = value }
      rows[#rows + 1] = row
    elseif row and key == "branch" then
      row.branch = value:match("^refs/heads/(.+)$")
    elseif row and key == "bare" then
      row.bare = true
    end
  end
  if not rows[1] or not path.absolute(rows[1].path) then
    return nil, "Git did not return a primary checkout."
  end
  return rows
end

local function git_path(cwd, option)
  local out, err = git(cwd, "rev-parse", "--path-format=absolute", option)
  if not out then
    return nil, err
  end
  return path.resolve(cmd.line(out))
end

function M.project(dir)
  local common, err = git_path(dir, "--git-common-dir")
  if not common then
    return nil, err
  end
  local rows
  rows, err = M.worktrees(dir)
  if not rows then
    return nil, err
  end
  if rows[1].bare then
    return nil, "A project needs a primary checkout; bare repositories are not supported."
  end
  local primary
  primary, err = path.resolve(rows[1].path)
  if not primary then
    return nil, "Primary checkout " .. path.display(rows[1].path) .. " is unavailable: " .. err
  end
  local primary_common
  primary_common, err = git_path(primary, "--git-common-dir")
  if primary_common ~= common then
    return nil, err or "The primary checkout belongs to another repository."
  end
  return { id = common, primary = primary }, rows[1].branch
end

function M.verify(project)
  local actual, branch = M.project(project.primary)
  if not actual or actual.id ~= project.id or actual.primary ~= project.primary then
    return nil,
      "Project unavailable: "
        .. path.display(project.primary)
        .. ". Use Projects to forget this entry or add the repository at its current path."
        .. (not actual and (" " .. branch) or "")
  end
  return actual, branch
end

function M.branch_name(dir, name)
  local out = git(dir, "check-ref-format", "--branch", name)
  -- Git can expand previous-checkout syntax here. Only accept literal names.
  return out and cmd.line(out) == name
end

function M.branch_tip(dir, name)
  local out = git(dir, "show-ref", "--verify", "--hash", "refs/heads/" .. name)
  return out and cmd.line(out)
end

function M.checkout(dir)
  local root = git_path(dir, "--show-toplevel")
  local common = root and git_path(root, "--git-common-dir")
  if not common then
    return nil
  end
  local out = git(root, "symbolic-ref", "--quiet", "HEAD")
  return { path = root, id = common, branch = out and out:match("^refs/heads/(.+)\n$") }
end

return M
