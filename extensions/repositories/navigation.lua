local package_name = (...):match("^(.*)%.")
local path = require(package_name .. ".path")
local registry = require(package_name .. ".registry")
local M = {}

local terminal = "com.superlogical.terminal"

function M.sessions()
  local result, err = rex.call("session.list")
  if not result then
    return nil, err
  end
  local by_id = {}
  for _, session in ipairs(result.sessions or {}) do
    by_id[session.session_id] = session
  end
  return by_id
end

function M.local_context(ctx)
  if ctx.server ~= nil then
    return nil, "Repositories runs on the local Rex server, not " .. tostring(ctx.server) .. "."
  end
  if ctx.session_id and ctx.block_id then
    local server, err = rex.call("server.status")
    if not server then
      return nil, err
    end
    local view
    view, err = rex.session.describe_block({ session_id = ctx.session_id, block_id = ctx.block_id })
    if not view then
      return nil, err
    end
    if not server.host_id or view.block.host_id ~= server.host_id then
      return nil, "The invoking pane is not on the local Rex server."
    end
  end
  return true
end

function M.cwd(ctx)
  if ctx.session_id and ctx.block_id then
    local result = rex.call(terminal .. ".process", {
      session_id = ctx.session_id,
      block_id = ctx.block_id,
    })
    local cwd = result and result.foreground and result.foreground.cwd
    return path.absolute(cwd) and cwd or nil
  end
end

function M.view(project, sessions)
  if not project.session or not sessions[project.session] then
    return { windows = {} }
  end
  local view = assert(rex.session.view({ session_id = project.session }))
  local present, windows = {}, {}
  for _, window in ipairs(view.windows or {}) do
    present[window.window_id] = true
  end
  for checkout, window in pairs(project.windows) do
    if present[window.id] then
      windows[checkout] = window
    end
  end
  return { session = project.session, active = view.active_window_id, windows = windows }
end

local function select(ctx, session, window)
  if session == ctx.session_id then
    return true
  end
  local target = { session_id = session, window_id = window }
  if ctx.origin == "key" or ctx.origin == "palette" then
    rex.client.queue("session.select", target)
    return true
  end
  if not ctx.client_id then
    return nil, "The session is ready, but no invoking Rex client can select it."
  end
  return rex.call("client.perform", {
    client_id = ctx.client_id,
    action = "session.select",
    args = target,
    origin = ctx.origin,
  })
end

local function rex_label(label)
  if #label <= 128 then
    return label
  end
  -- Rex limits labels, not identities. Cut on a UTF-8 character boundary.
  local last = 125
  while last > 0 and label:byte(last + 1) >= 128 and label:byte(last + 1) <= 191 do
    last = last - 1
  end
  return label:sub(1, last) .. "..."
end

local function shell(cwd)
  return rex.layout.block({ flavor = terminal .. ".shell", options = { cwd = cwd } })
end

function M.new_tab(ctx)
  if not ctx.server and ctx.session_id then
    local ok, project = pcall(registry.for_session, ctx.session_id)
    if ok and project and M.local_context(ctx) then
      -- Ordinary tabs must not replace the tab that Worktrees focuses.
      local created = rex.session.new_window({
        session_id = ctx.session_id,
        layout = shell(project.primary),
        focus = true,
      })
      if created then
        return
      end
    end
  end
  rex.client.queue("client.tab.new")
end

-- A nil row resumes the live project as-is.
function M.open(ctx, project, row)
  local target = registry.update(function(state)
    local saved = state.projects[project.id]
    if not saved then
      saved = { id = project.id, primary = project.primary, recent = 0, windows = {} }
      state.projects[project.id] = saved
    end
    assert(saved.primary == project.primary, "The repository changed. Open it again.")
    local view = M.view(saved, assert(M.sessions()))
    saved.session, saved.windows = view.session, view.windows

    registry.touch(state, saved)
    if not row then
      return { session = assert(saved.session, "The repository session closed. Open it again.") }
    end

    local window = saved.windows[row.path]
    if not window then
      local spec = {
        layout = shell(row.path),
        window_label = rex_label(path.display(row.branch or "Detached HEAD")),
      }
      if not saved.session then
        local created = assert(rex.call("session.create", {
          label = rex_label(path.display(path.name(project.primary))),
          initial_windows = { spec },
        }))
        saved.session = created.session_id
        window = { id = created.initial_windows[1].window_id }
      else
        spec.session_id = saved.session
        spec.focus = false
        window = { id = assert(rex.session.new_window(spec)).window_id }
      end
      saved.windows[row.path] = window
    end
    return { session = saved.session, window = window.id }
  end)

  if target.window and target.session == ctx.session_id then
    assert(rex.session.focus_window({ session_id = target.session, window_id = target.window }))
  end
  assert(select(ctx, target.session, target.window))
end

return M
