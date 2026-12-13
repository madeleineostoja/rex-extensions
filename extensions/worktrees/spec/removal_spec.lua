local git = require("worktrees.git")
local remove = require("worktrees.removal")

describe("worktree removal", function()
  it("rejects index entries that can hide work from status", function()
    assert.is_true(git.index_allows_removal("H 100644 abc 0\tfile\0"))
    assert.is_false(git.index_allows_removal("h 100644 abc 0\tfile\0"))
    assert.is_false(git.index_allows_removal("S 100644 abc 0\tfile\0"))
    assert.is_false(git.index_allows_removal("H 160000 abc 0\tmodule\0"))
  end)
  it("excludes primary, locked, prunable, detached and nested-checkout parents", function()
    local row = { path = "/work", head = "abc", branch = "feature" }
    assert.is_true(remove.eligible(row, "/main", "main", { row }))
    assert.is_false(remove.eligible(row, "/work", "main", { row }))
    assert.is_false(remove.eligible(row, "/main", "feature", { row }))
    assert.is_false(remove.eligible(row, "/main", "main", { row, { path = "/work/child" } }))
    for _, flag in ipairs({ "locked", "prunable", "detached" }) do
      row[flag] = true
      assert.is_false(remove.eligible(row, "/main", "main", { row }))
      row[flag] = nil
    end
  end)

  it(
    "preselects only an age-qualified candidate with the reviewed branch and no open evidence",
    function()
      local row = { path = "/work", branch = "feature", integrated = true }
      local aged = { ["/work"] = { branch = "feature" } }
      local evidence = { managed = {}, directories = { "/work/subdir" }, complete = true }
      row.open = remove.open_state(row.path, evidence)
      assert.equals("open", row.open)
      assert.is_false(remove.preselected(row, aged))
      evidence.directories = { "/work-other/subdir" }
      evidence.complete = false
      row.open = remove.open_state(row.path, evidence)
      assert.equals("unknown", row.open)
      assert.is_false(remove.preselected(row, aged))
      evidence.complete = true
      row.open = remove.open_state(row.path, evidence)
      assert.equals("closed", row.open)
      assert.is_false(remove.preselected(row, {}))
      assert.is_false(remove.preselected(row, nil))
      assert.is_true(remove.preselected(row, aged))
      row.integrated = false
      assert.is_false(remove.preselected(row, aged))
    end
  )

  it("rejects a replacement checkout and a newly open terminal after review", function()
    local row = {
      path = "/work",
      branch = "feature",
      head = "abc",
      identity = "inode",
      open = "closed",
      outcome = "keep",
    }
    local current = {
      path = "/work",
      branch = "feature",
      head = "abc",
      identity = "inode",
      open = "closed",
      outcome = "keep",
    }
    assert.is_true(remove.unchanged(row, current))
    current.open = "open"
    assert.is_nil(remove.unchanged(row, current))
    current.open = "closed"
    current.identity = "new inode"
    assert.is_nil(remove.unchanged(row, current))
    assert.is_nil(remove.unchanged(row, nil))
  end)
end)
