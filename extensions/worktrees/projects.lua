local cmd = require("worktrees.command")
local git = require("worktrees.git")
local navigation = require("worktrees.navigation")
local path = require("worktrees.path")
local registry = require("worktrees.registry")
local ui = require("worktrees.ui")
local M = {}

local function add()
  local home = os.getenv("HOME") or "/"
  local dir = path.resolve(home) or "/"
  local hint = "Enter a path or browse folders"
  while true do
    local items = {
      { id = "use", title = "Register this folder", subtitle = path.short(dir), icon = "plus" },
    }
    if dir ~= "/" then
      items[#items + 1] = { id = "up", title = "Parent folder", icon = "folder" }
    end
    local out = cmd.output(
      { "/usr/bin/find", "-L", ".", "-mindepth", "1", "-maxdepth", "1", "-type", "d", "-print0" },
      dir
    )
    local dirs = {}
    for entry in (out or ""):gmatch("./([^%z]+)%z") do
      dirs[#dirs + 1] = entry
    end
    table.sort(dirs)
    for _, entry in ipairs(dirs) do
      if #items == 2000 then
        break
      end
      items[#items + 1] = { id = "./" .. entry, title = path.display(entry), icon = "folder" }
    end
    local choice = ui.pick({
      title = "Add Project · " .. path.short(dir),
      placeholder = hint,
      allow_other = true,
      items = items,
    })
    if not choice then
      return nil
    end
    if choice == "up" then
      dir = path.parent(dir)
    elseif type(choice) == "string" and choice ~= "use" then
      dir = path.resolve(path.join(dir, choice)) or dir
    else
      local target = type(choice) == "table" and choice.text or dir
      if target == "~" then
        target = home
      elseif target:sub(1, 2) == "~/" then
        target = path.join(home, target:sub(3))
      elseif not path.absolute(target) then
        target = path.join(dir, target)
      end
      local resolved, err = path.resolve(target)
      local project
      if resolved then
        project, err = git.project(resolved)
      end
      if project then
        return registry.update(function(state)
          local saved = state.projects[project.id]
          if not saved then
            saved = { id = project.id, primary = project.primary, recent = 0, windows = {} }
            state.projects[saved.id] = saved
          end
          registry.touch(state, saved)
          return saved
        end)
      end
      hint = path.display(err or "Choose a local Git checkout")
    end
  end
end

local function rows(state, ctx, sessions)
  local items = {}
  for _, p in ipairs(registry.sorted(state)) do
    local detail
    if p.session and sessions[p.session] then
      detail = p.session == ctx.session_id and "Current" or "Open"
    end
    items[#items + 1] = {
      id = p.id,
      title = path.display(path.name(p.primary)),
      subtitle = path.short(p.primary),
      detail = detail,
      icon = "folder",
    }
  end
  return items
end

function M.label(project)
  return path.display(path.name(project.primary))
end

local function forget(ctx, state, sessions)
  local selected = ui.pick({ title = "Forget Project", items = rows(state, ctx, sessions) })
  local p = selected and state.projects[selected]
  if not p then
    return
  end
  local choice = ui.pick({
    title = "Forget " .. M.label(p) .. "?",
    items = {
      { id = "back", title = "Cancel", subtitle = "No files or terminals will change" },
      { id = "forget", title = "Forget Project", subtitle = path.display(p.primary) },
    },
  })
  if choice == "forget" then
    registry.update(function(current)
      current.projects[selected] = nil
    end)
  end
end

function M.pick(ctx, title, manage)
  local state = registry.read()
  local sessions = assert(navigation.sessions())
  local items = rows(state, ctx, sessions)
  items[#items + 1] = { id = "add", title = "Add Project", icon = "plus" }
  if manage and next(state.projects) then
    items[#items + 1] = { id = "forget", title = "Forget Project" }
  end
  local selected = ui.pick({ title = title, items = items })
  if selected == "add" then
    return add()
  elseif selected == "forget" then
    forget(ctx, state, sessions)
  elseif selected then
    return state.projects[selected]
  end
end

function M.infer(ctx)
  if not ctx.session_id then
    return nil
  end
  local sessions = assert(navigation.sessions())
  if sessions[ctx.session_id] then
    for _, p in pairs(registry.read().projects) do
      if p.session == ctx.session_id then
        return p
      end
    end
  end
end

function M.run(ctx)
  local p = M.pick(ctx, "Projects", true)
  if p then
    local verified, branch = git.verify(p)
    assert(verified, branch)
    assert(navigation.open(ctx, p, nil, branch and path.display(branch)))
  end
end

return M
