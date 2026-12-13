local cmd = require("worktrees.command")
local M = {}

function M.absolute(path)
  return type(path) == "string" and path:sub(1, 1) == "/" and not path:find("%z")
end

function M.join(dir, leaf)
  return (dir:gsub("/$", "")) .. "/" .. leaf
end

function M.parent(dir)
  local parent = dir:match("^(.+)/[^/]+$")
  return parent or "/"
end

function M.name(dir)
  return dir:match("([^/]+)$") or dir
end

function M.under(path, dir)
  return path == dir or path:sub(1, #dir + 1) == dir .. "/" or (dir == "/" and M.absolute(path))
end

function M.resolve(path)
  if not M.absolute(path) then
    return nil, "Use an absolute path or a path relative to the displayed folder."
  end
  local out, err = cmd.output({ "/bin/pwd", "-P" }, path)
  return out and cmd.line(out), err
end

function M.display(s)
  -- Keep control characters in paths and diagnostics from changing the meaning of a row.
  return (
    s:gsub("%c", function(c)
      return c == "\n" and "\\n" or ("\\x%02x"):format(c:byte())
    end)
  )
end

function M.short(dir)
  local home = os.getenv("HOME")
  if home and M.under(dir, home) then
    dir = "~" .. dir:sub(#home + 1)
  end
  return M.display(dir)
end

return M
