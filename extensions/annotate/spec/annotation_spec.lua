local annotation = require("annotate.annotation")

describe("annotation text", function()
  it("quotes every selected line and keeps indentation and blank lines", function()
    assert.equals(
      "\n\n> first line\n> \n>     indented line\n\nMore detail, please.\n\n",
      annotation.format("first line\r\n\r\n    indented line\r\n", " More detail, please. ")
    )
  end)

  it("does not insert a blank comment", function()
    assert.is_nil(annotation.format("selected text", " \t \n "))
    assert.is_nil(annotation.format("selected text", "\194\160 \227\128\128")) -- NBSP and ideographic space
  end)

  it("shows short previews without quotation marks or an ellipsis", function()
    assert.equals("A short quote", annotation.preview("A short quote"))
  end)

  it("shortens only the preview, without splitting a Unicode character", function()
    local quote = "  " .. string.rep("é", 17) .. "\n🌿 end"
    assert.equals(string.rep("é", 17) .. " …", annotation.preview(quote))
    assert.equals(
      "\n\n> " .. quote:gsub("\n", "\n> ") .. "\n\nNote\n\n",
      annotation.format(quote, "Note")
    )
    assert.equals(
      string.rep("é", 17) .. "🌿…",
      annotation.preview(string.rep("é", 17) .. "🌿 end")
    )
  end)

  it("rejects terminal control characters in both quote and comment", function()
    local quote, quote_error = annotation.preview("line\27[201~")
    assert.is_nil(quote)
    assert.is_string(quote_error)
    local text, comment_error = annotation.format("Selected", "line\7")
    assert.is_nil(text)
    assert.is_string(comment_error)
  end)
end)
