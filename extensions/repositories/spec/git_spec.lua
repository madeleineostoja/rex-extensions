local cmd = require("repositories.command")
local git = require("repositories.git")

describe("remote refs for worktrees", function()
  before_each(function()
    stub(cmd, "output")
  end)

  after_each(function()
    cmd.output:revert()
  end)

  it("uses origin's default and detects a matching branch on another remote", function()
    cmd.output.returns(
      "refs/remotes/origin/HEAD\trefs/remotes/origin/trunk\nrefs/remotes/team/topic\t\n"
    )
    assert.same(
      { base = "refs/remotes/origin/trunk", branch = true },
      git.remote_refs("/repo", { "origin", "team" }, "topic")
    )
    assert.stub(cmd.output).was_called_with({
      "git",
      "for-each-ref",
      "--format=%(refname)%09%(symref)",
      "refs/remotes/origin/topic",
      "refs/remotes/team/topic",
      "refs/remotes/origin/HEAD",
    }, "/repo")
  end)

  it("uses the only remote's default but does not match a branch by prefix", function()
    cmd.output.returns(
      "refs/remotes/team/HEAD\trefs/remotes/team/stable\nrefs/remotes/team/topic/other\t\n"
    )
    assert.same(
      { base = "refs/remotes/team/stable" },
      git.remote_refs("/repo", { "team" }, "topic")
    )
  end)
end)
