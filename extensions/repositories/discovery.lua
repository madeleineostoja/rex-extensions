local package_name = (...):match("^(.*)%.")
local cmd = require(package_name .. ".command")
local path = require(package_name .. ".path")
local registry = require(package_name .. ".registry")
local M = {}
local roots

-- Check the marker before expanding children so we never walk a checkout's
-- contents. Paths are passed as arguments and emitted with NUL separators.
local scan = [[
walk() {
  if [ -d "$1/.git" ]; then
    printf '%s\0' "$1"
    return
  fi
  if [ -f "$1/.git" ] || [ "$2" -eq 0 ] || ! [ -r "$1" ] || ! [ -x "$1" ]; then
    return
  fi
  for child in "${1%/}"/*; do
    if [ ! -L "$child" ] && [ -d "$child" ]; then
      walk "$child" "$(($2 - 1))"
    fi
  done
}
for root do
  if [ -L "$root" ] || ! cd -P "$root" || ! [ -r "$PWD" ] || ! [ -x "$PWD" ]; then
    printf 'Cannot scan repository root: %s\n' "$root" >&2
    exit 1
  fi
  # Shell PWD can retain the caller's casing on macOS. Keep the sentinel
  # until after substitution so a root ending in a newline survives.
  physical=$(/bin/pwd -P && printf '.') || exit 1
  walk "${physical%??}" 5
done
]]

local function resolve_roots(options)
  local values = options or { "~" }
  assert(type(values) == "table" and #values > 0, "roots must be a non-empty list of paths")
  local resolved = {}
  for i, root in ipairs(values) do
    assert(type(root) == "string", "roots must contain paths")
    if root == "~" or root:sub(1, 2) == "~/" then
      local home = os.getenv("HOME")
      assert(path.absolute(home), "Cannot expand a repository root: HOME is missing")
      root = home .. root:sub(2)
    end
    assert(path.absolute(root), "Repository roots must be absolute paths")
    root = root:gsub("/+$", "")
    resolved[i] = root == "" and "/" or root
  end
  return resolved
end

function M.configure(options)
  roots = resolve_roots(options)
end

local function same_roots(a, b)
  if #a ~= #b then
    return false
  end
  for i, root in ipairs(a) do
    if root ~= b[i] then
      return false
    end
  end
  return true
end

function M.scan(search_roots)
  local out, err =
    cmd.output({ "/bin/sh", "-c", scan, "repositories", unpack(search_roots) }, nil, 30)
  if not out then
    return nil, err
  end
  local found, seen = {}, {}
  for repo in out:gmatch("([^%z]+)%z") do
    if not seen[repo] then
      found[#found + 1] = repo
      seen[repo] = true
    end
  end
  return found
end

function M.inventory(force)
  local state = registry.read()
  local search_roots = roots or resolve_roots()
  if not force and state.discovery and same_roots(state.discovery.roots, search_roots) then
    return state
  end
  local paths, err = M.scan(search_roots)
  if not paths then
    return state, err
  end
  return registry.update(function(latest)
    latest.discovery = { roots = search_roots, paths = paths }
    return latest
  end)
end

return M
