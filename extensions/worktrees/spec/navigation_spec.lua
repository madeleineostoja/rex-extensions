local navigation = require("worktrees.navigation")

describe("managed Rex associations", function()
  it("preserves a renamed session and only reuses tabs still in it", function()
    local p = { session = "s", windows = { ["/live"] = "w", ["/moved"] = "x" } }
    local sessions = { s = { label = "renamed" }, other = { label = "project" } }
    local view = { session_id = "s", windows = { { window_id = "w" } } }
    assert.is_true(navigation.reconcile(p, sessions, view))
    assert.same({ ["/live"] = "w" }, p.windows)
    assert.same({ "session", "s" }, { navigation.destination(p) })
    assert.same({ "window", "s", "w" }, { navigation.destination(p, "/live") })
    assert.same({ "new_window", "s" }, { navigation.destination(p, "/moved") })
  end)

  it("does not adopt a same-named session when the managed session is gone", function()
    local p = { session = "old", windows = { ["/live"] = "w" } }
    assert.is_true(navigation.reconcile(p, { new = { label = "project" } }))
    assert.same({}, p.windows)
    assert.same({ "new_session" }, { navigation.destination(p, "/live") })
  end)

  it("preserves associations when a live session cannot be inspected", function()
    local p = { session = "s", windows = { ["/live"] = "w" } }
    assert.is_nil(navigation.reconcile(p, { s = {} }))
    assert.same({ session = "s", windows = { ["/live"] = "w" } }, p)
  end)
end)
