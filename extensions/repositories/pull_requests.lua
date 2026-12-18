local package_name = (...):match("^(.*)%.")
local cmd = require(package_name .. ".command")
local path = require(package_name .. ".path")
local ui = require(package_name .. ".ui")
local M = {}

function M.pick(project)
  local out, err = cmd.output({
    "gh",
    "pr",
    "list",
    "--state",
    "open",
    "--limit",
    "50",
    "--json",
    "number,title,author,headRefName,isDraft",
  }, project.primary)
  if not out then
    ui.notice("Could Not List Pull Requests", {
      err,
      "Check that gh is on the Rex server's PATH and signed in to GitHub.",
    })
    return
  end
  local prs = out:match("^%s*%[") and rex.json.decode(out)
  if type(prs) ~= "table" then
    ui.notice("Could Not List Pull Requests", { "GitHub CLI returned an unexpected result." })
    return
  end

  local items = {}
  for _, pr in ipairs(prs) do
    if
      type(pr) ~= "table"
      or type(pr.number) ~= "number"
      or pr.number < 1
      or pr.number % 1 ~= 0
      or type(pr.title) ~= "string"
      or type(pr.headRefName) ~= "string"
    then
      ui.notice("Could Not List Pull Requests", { "GitHub CLI returned an unexpected result." })
      return
    end
    local author = type(pr.author) == "table" and pr.author.login
    local subtitle = type(author) == "string" and (author .. " · " .. pr.headRefName)
      or pr.headRefName
    items[#items + 1] = {
      id = "pr:" .. pr.number,
      title = ("#%d  %s"):format(pr.number, path.display(pr.title)),
      subtitle = path.display(subtitle),
      detail = pr.isDraft == true and "Draft" or nil,
    }
  end
  if #items == 0 then
    ui.notice("Pull Requests", { "No open pull requests." })
    return
  end
  return ui.pick({
    title = "Pull Requests · " .. path.display(path.name(project.primary)),
    placeholder = "Search recent pull requests",
    items = items,
  })
end

return M
