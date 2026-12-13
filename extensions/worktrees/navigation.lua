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

function M.open(ctx, project, label)
  local target = registry.update(function(state)
    local saved = assert(state.projects[project.id], "The project was forgotten. Choose it again.")
    assert(saved.primary == project.primary, "The project changed. Choose it again.")
    local sessions = assert(M.sessions())
    local view
    if sessions[saved.session] then
      view = assert(rex.session.view({ session_id = saved.session }))
    end
    assert(M.reconcile(saved, sessions, view))
    local window
    if not saved.session then
      local name = path.display(path.name(saved.primary))
      local created = assert(rex.call("session.create", {
        label = rex_label(name),
        initial_windows = {
          {
            layout = rex.layout.block({
              flavor = terminal .. ".shell",
              options = { cwd = saved.primary },
            }),
            window_label = rex_label(label or name),
          },
        },
      }))
      saved.session = created.session_id
      window = created.initial_windows[1].window_id
      saved.windows[saved.primary] = window
    end
    registry.touch(state, saved)
    return { session = saved.session, window = window }
  end)
  return select(ctx, target.session, target.window)
end

return M
