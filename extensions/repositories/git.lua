local package_name = (...):match("^(.*)%.")
local cmd = require(package_name .. ".command")
local path = require(package_name .. ".path")
local M = {}

local function git(dir, ...)
  return cmd.output({ "git", ... }, dir)
end

local function git_path(dir, option)
  local out, err = git(dir, "rev-parse", "--path-format=absolute", option)
  if not out then
    return nil, err
  end
  return path.resolve(cmd.line(out))
end

function M.worktrees(dir)
  local out, err = git(dir, "worktree", "list", "--porcelain", "-z")
  if not out then
    return nil, err
  end
  local rows, row = {}, nil
  for field in out:gmatch("([^%z]+)%z") do
    local key, value = field:match("^(%S+) ?(.*)$")
    if key == "worktree" then
      if not path.absolute(value) then
        return nil, "Git did not return an absolute checkout path."
      end
      row = { path = value }
      rows[#rows + 1] = row
    elseif row and key == "branch" then
      row.branch = value:match("^refs/heads/(.+)$")
    elseif row and key == "HEAD" then
      row.head = value
    elseif row and (key == "bare" or key == "locked" or key == "prunable") then
      row[key] = true
    end
  end
  if #rows == 0 then
    return nil, "Git did not return a primary checkout."
  end
  return rows
end

function M.project(dir)
  local id, err = git_path(dir, "--git-common-dir")
  if not id then
    return nil, err
  end
  local rows
  rows, err = M.worktrees(dir)
  if not rows then
    return nil, err
  end
  if rows[1].bare then
    return nil, "Open a repository with a working checkout."
  end
  local primary
  primary, err = path.resolve(rows[1].path)
  if not primary then
    return nil, err
  end
  if git_path(primary, "--git-common-dir") ~= id then
    return nil, "The primary checkout no longer belongs to this repository."
  end
  return { id = id, primary = primary }
end

function M.inventory(project)
  local rows, err = M.worktrees(project.primary)
  if not rows then
    return nil, err
  end
  local primary = not rows[1].bare and path.resolve(rows[1].path)
  if primary ~= project.primary or git_path(project.primary, "--git-common-dir") ~= project.id then
    return nil, "Repository changed. Use Repositories to open it again."
  end
  rows[1].path = primary
  return rows
end

function M.checkout(project, row)
  local root = git_path(row.path, "--show-toplevel")
  if root ~= row.path or git_path(root, "--git-common-dir") ~= project.id then
    return nil, "Checkout changed or is unavailable: " .. path.display(row.path)
  end
  local ref = git(root, "symbolic-ref", "--quiet", "HEAD")
  local branch = ref and ref:match("^refs/heads/(.+)\n$")
  if branch ~= row.branch then
    return nil, "The branch at " .. path.display(row.path) .. " changed. Reopen Worktrees."
  end
  return root
end

local function fingerprint(first, second)
  return cmd.output({ "/usr/bin/stat", "-f", "%d:%i:%B", first, second })
end

function M.repository_identity(project)
  return fingerprint(project.primary, project.id)
end

function M.fetch_remotes(dir)
  -- The current branch's remote may not be the one Worktrunk checks.
  local out, err = cmd.output(
    { "git", "fetch", "--all", "--no-tags", "--no-prune", "--no-recurse-submodules" },
    dir,
    30
  )
  if not out then
    return nil, err
  end
  return true
end

function M.remotes(dir)
  local out, err = git(dir, "remote")
  if not out then
    return nil, err
  end
  local remotes = {}
  for remote in out:gmatch("[^\n]+") do
    remotes[#remotes + 1] = remote
  end
  return remotes
end

function M.remote_refs(dir, remotes, name)
  local primary = #remotes == 1 and remotes[1] or nil
  local branches = {}
  local args = { "for-each-ref", "--format=%(refname)%09%(symref)" }
  for _, remote in ipairs(remotes) do
    if remote == "origin" then
      primary = remote
    end
    local ref = "refs/remotes/" .. remote .. "/" .. name
    branches[ref] = true
    args[#args + 1] = ref
  end
  local prefix = primary and "refs/remotes/" .. primary .. "/"
  local head = prefix and prefix .. "HEAD"
  if head then
    args[#args + 1] = head
  end
  local out, err = git(dir, unpack(args))
  if not out then
    return nil, err
  end
  local refs = {}
  for ref, target in out:gmatch("([^\n\t]+)\t([^\n]*)\n") do
    if ref == head and target:sub(1, #prefix) == prefix then
      refs.base = target
    elseif branches[ref] and target == "" then
      refs.branch = true
    end
  end
  return refs
end

function M.identity(project, row)
  local root = M.checkout(project, row)
  local gitdir = root and git_path(root, "--absolute-git-dir")
  if not gitdir or gitdir == project.id or path.under(project.id, root) then
    return nil
  end
  -- A path can be reused while the picker is open. Check both the directory
  -- and its Git registration before handing the selected path to Worktrunk.
  return fingerprint(root, gitdir)
end

function M.branch_name(dir, name)
  if name == "" or name == "@" or name == "-" or name == "^" or name:find("%z") then
    return false
  end
  local out = git(dir, "check-ref-format", "--branch", name)
  return out and cmd.line(out) == name
end

function M.has_branch(dir, name)
  local ref = "refs/heads/" .. name
  local out, err = git(dir, "for-each-ref", "--format=%(refname)", ref)
  if not out then
    return nil, err
  end
  return ("\n" .. out):find("\n" .. ref .. "\n", 1, true) ~= nil
end

return M
