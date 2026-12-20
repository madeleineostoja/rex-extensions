local M = {}
local search_path

function M.configure(extra_path)
  search_path = nil
  if extra_path == nil then
    return
  end
  assert(type(extra_path) == "table", "extra_path must be a list of directories")
  for _, dir in ipairs(extra_path) do
    -- A colon would introduce another PATH entry, possibly the working directory.
    assert(
      type(dir) == "string" and dir:match("^/[^:%z]*$"),
      "extra_path entries must be absolute directories without colons"
    )
  end
  if #extra_path > 0 then
    search_path = table.concat(extra_path, ":")
    local inherited = os.getenv("PATH")
    if inherited and inherited ~= "" then
      search_path = search_path .. ":" .. inherited
    end
  end
end

function M.line(s)
  return (s:gsub("\n$", ""))
end

function M.failure(argv, result, err)
  if not result then
    return argv[1] .. ": " .. tostring(err)
  end
  local detail = M.line(result.stderr)
  if detail == "" then
    detail = result.timed_out and "Timed out" or "Exit status " .. tostring(result.code)
  end
  return argv[1] .. ": " .. detail
end

function M.run(argv, cwd, timeout)
  -- Keep inherited overrides from redirecting operations to another repository.
  return rex.exec(argv, {
    cwd = cwd,
    stdin = "",
    timeout = timeout or 10,
    env = {
      PATH = search_path,
      GIT_DIR = false,
      GIT_COMMON_DIR = false,
      GIT_WORK_TREE = false,
      GIT_INDEX_FILE = false,
      GIT_OBJECT_DIRECTORY = false,
      GIT_ALTERNATE_OBJECT_DIRECTORIES = false,
      GIT_PREFIX = false,
      GIT_NAMESPACE = false,
      GH_REPO = false,
    },
  })
end

function M.output(argv, cwd, timeout)
  local result, err = M.run(argv, cwd, timeout)
  if result and result.ok then
    return result.stdout
  end
  return nil, M.failure(argv, result, err)
end

return M
