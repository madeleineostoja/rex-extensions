local path = require("worktrees.path")
local registry = require("worktrees.registry")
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
    return nil, "Worktrees runs on the local Rex server, not " .. tostring(ctx.server) .. "."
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

function M.reconcile(project, sessions, view)
  if not sessions then
    return nil, "Could not inspect Rex sessions."
  end
  if not project.session or not sessions[project.session] then
    project.session = nil
    project.windows = {}
    return true
  end
  if not view or view.session_id ~= project.session then
    return nil, "Could not inspect the project's Rex tabs."
  end
  local present = {}
  for _, window in ipairs(view.windows or {}) do
    present[window.window_id] = true
  end
  for checkout, window in pairs(project.windows) do
    if not present[window] then
      project.windows[checkout] = nil
    end
  end
  return true
end

function M.destination(project, checkout)
  if not project.session then
    return "new_session"
  elseif not checkout then
    return "session", project.session
  elseif project.windows[checkout] then
    return "window", project.session, project.windows[checkout]
  end
  return "new_window", project.session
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

-- checkout is nil for the Projects action: focus a live session as-is, or start
-- it at primary. A worktree action always names its desired first/active tab.
function M.open(ctx, project, checkout, label)
  local target = registry.update(function(state)
    local saved = assert(state.projects[project.id], "The project was forgotten. Choose it again.")
    assert(saved.primary == project.primary, "The project changed. Choose it again.")
    local sessions = assert(M.sessions())
    local view
    if sessions[saved.session] then
      view = assert(rex.session.view({ session_id = saved.session }))
    end
    assert(M.reconcile(saved, sessions, view))
    local kind, session, window = M.destination(saved, checkout)
    if kind == "new_session" or kind == "new_window" then
      local dir = checkout or saved.primary
      local spec = {
        layout = rex.layout.block({ flavor = terminal .. ".shell", options = { cwd = dir } }),
        window_label = rex_label(label or path.display(path.name(dir))),
      }
      if kind == "new_session" then
        local created = assert(rex.call("session.create", {
          label = rex_label(path.display(path.name(saved.primary))),
          initial_windows = { spec },
        }))
        session = created.session_id
        window = created.initial_windows[1].window_id
        saved.session = session
      else
        spec.session_id = session
        spec.focus = false
        window = assert(rex.session.new_window(spec)).window_id
      end
      saved.windows[dir] = window
    end
    registry.touch(state, saved)
    return { session = session, window = window }
  end)

  if target.window and target.session == ctx.session_id then
    local focused, err = rex.session.focus_window({
      session_id = target.session,
      window_id = target.window,
    })
    if not focused then
      return nil, err
    end
  end
  return select(ctx, target.session, target.window)
end

function M.project_view(project, sessions)
  if project.session and sessions[project.session] then
    return rex.session.view({ session_id = project.session })
  end
  return {}
end

return M
