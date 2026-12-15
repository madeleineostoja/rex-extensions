local discovery = require("repositories.discovery")
local registry = require("repositories.registry")

describe("repository discovery inventory", function()
  local state, project
  before_each(function()
    project = { primary = "/code/one", recent = 1, session = "repo", windows = {} }
    state = { projects = { ["/code/one/.git"] = project } }
    stub(registry, "read", state)
    stub(registry, "update").invokes(function(change)
      return change(state)
    end)
    stub(discovery, "scan", { "/code/one" })
    discovery.configure({ "/code" })
  end)

  after_each(function()
    registry.read:revert()
    registry.update:revert()
    discovery.scan:revert()
    discovery.configure()
  end)

  it("scans on first use and root changes, but reuses a populated inventory", function()
    assert.same({ "/code/one" }, discovery.inventory().discovery.paths)
    assert.stub(discovery.scan).was_called_with({ "/code" })
    assert.same({ "/code/one" }, discovery.inventory().discovery.paths)
    assert.stub(discovery.scan).was_called(1)

    discovery.configure({ "/work" })
    discovery.scan.returns({ "/work/two" })
    assert.same({ "/work/two" }, discovery.inventory().discovery.paths)
    assert.stub(discovery.scan).was_called_with({ "/work" })
    assert.equals(project, state.projects["/code/one/.git"])
  end)

  it(
    "keeps the last successful inventory on refresh failure and caches an empty refresh",
    function()
      discovery.inventory()
      discovery.scan.returns(nil, "timed out")
      local cached, err = discovery.inventory(true)
      assert.equals("timed out", err)
      assert.same({ "/code/one" }, cached.discovery.paths)
      assert.stub(registry.update).was_called(1)

      discovery.scan.returns({})
      assert.same({}, discovery.inventory(true).discovery.paths)
      assert.same({}, discovery.inventory().discovery.paths)
      assert.stub(discovery.scan).was_called(3)
      assert.equals("repo", state.projects["/code/one/.git"].session)
    end
  )
end)
