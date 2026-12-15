local quote = require("add-to-chat.quote")

describe("quote formatting", function()
  it("quotes each line, preserves Unicode and indentation, and leaves room for a reply", function()
    assert.equals(
      "\n\n> café\n> \n>     indented 🌿  \n\n",
      quote.format("café\r\n\r\n    indented 🌿  \r\n")
    )
  end)

  it("rejects a whitespace-only clipboard", function()
    local text, err = quote.format(" \t \n \194\160 \227\128\128") -- NBSP and ideographic space
    assert.is_nil(text)
    assert.equals("The clipboard is empty. Copy the text you want to quote first.", err)
  end)

  it("rejects terminal control characters that can break out of a paste", function()
    local text, err = quote.format("line\27[201~")
    assert.is_nil(text)
    assert.equals("Quotes cannot contain terminal control characters.", err)
  end)
end)
