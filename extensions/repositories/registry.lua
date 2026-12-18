local package_name = (...):match("^(.*)%.")
local cmd = require(package_name .. ".command")
local path = require(package_name .. ".path")
local M = {}

local function location()
  local dir = os.getenv("XDG_STATE_HOME")
  if not path.absolute(dir) then
    local home = os.getenv("HOME")
    assert(path.absolute(home), "Cannot locate the Repositories state directory: HOME is missing.")
    dir = path.join(home, ".local/state")
  end
  return path.join(dir, "rex-extensions")
end

local function path_list(values)
  if type(values) ~= "table" then
    return false
  end
  for i, value in pairs(values) do
    if type(i) ~= "number" or i < 1 or i > #values or i % 1 ~= 0 or not path.absolute(value) then
      return false
    end
  end
  return true
end

local function load(filename)
  local f, err = io.open(filename, "rb")
  if not f then
    if err and err:lower():match("no such file or directory$") then
      return { version = 1, projects = {} }
    end
    error("Cannot read " .. filename .. ": " .. tostring(err), 0)
  end
  local data, read_err = f:read("*a")
  f:close()
  local state = data and rex.json.decode(data)
  local message = "Unreadable Repositories registry: "
    .. filename
    .. ". It has not been overwritten."
  assert(
    type(state) == "table" and state.version == 1 and type(state.projects) == "table",
    read_err or message
  )
  local found = state.discovery
  assert(
    found == nil or (type(found) == "table" and path_list(found.roots) and path_list(found.paths)),
    message
  )
  for id, p in pairs(state.projects) do
    assert(
      path.absolute(id)
        and type(p) == "table"
        and p.id == id
        and path.absolute(p.primary)
        and type(p.windows) == "table"
        and (not p.session or type(p.session) == "string")
        and type(p.recent) == "number",
      message
    )
    for checkout, window in pairs(p.windows) do
      assert(
        path.absolute(checkout) and type(window) == "table" and type(window.id) == "string",
        message
      )
    end
  end
  return state
end

function M.read()
  return load(path.join(location(), "worktrees-navigation.json"))
end

function M.for_session(session)
  if session then
    for _, project in pairs(M.read().projects) do
      if project.session == session then
        return project
      end
    end
  end
end

local function save(state, tmp, filename)
  local data = assert(rex.json.encode(state, { indent = true }))
  local f = assert(io.open(tmp, "wb"))
  local ok, err = f:write(data, "\n")
  local closed, close_err = f:close()
  assert(ok and closed, err or close_err)
  assert(os.rename(tmp, filename))
end

-- Prepare the atomic write before reading. No UI prompts or asynchronous command
-- execution may happen between reloading the latest registry and saving it.
function M.update(change)
  local dir = location()
  local filename = path.join(dir, "worktrees-navigation.json")
  assert(cmd.output({ "/bin/mkdir", "-p", dir }))
  local tmp =
    cmd.line(assert(cmd.output({ "/usr/bin/mktemp", path.join(dir, ".worktrees.XXXXXXXX") })))
  local ok, result = pcall(function()
    local state = load(filename)
    local value = change(state)
    save(state, tmp, filename)
    return value
  end)
  if not ok then
    os.remove(tmp)
    error(result, 0)
  end
  return result
end

function M.touch(state, project)
  local recent = 0
  for _, p in pairs(state.projects) do
    recent = math.max(recent, p.recent)
  end
  project.recent = recent + 1
end

return M
