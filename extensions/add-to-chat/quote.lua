local M = {}

local function plain(text)
  text = text:gsub("\r\n", "\n"):gsub("\r", "\n")
  -- Escape and other terminal control characters can break out of a paste.
  if text:find("[%z\1-\8\11\12\14-\31\127]") or text:find("\194[\128-\159]") then
    return nil, "Quotes cannot contain terminal control characters."
  end
  return text
end

local function is_blank(text)
  -- Lua's %s does not include the non-ASCII Unicode White_Space characters.
  text = text
    :gsub("\194[\133\160]", "")
    :gsub("\225\154\128", "")
    :gsub("\226\128[\128-\138\168\169\175]", "")
    :gsub("\226\129\159", "")
    :gsub("\227\128\128", "")
  return not text:find("%S")
end

function M.format(quote)
  local text, err = plain(quote)
  if not text then
    return nil, err
  end
  if is_blank(text) then
    return nil, "The clipboard is empty. Copy the text you want to quote first."
  end

  -- A final newline terminates the selected line; it does not add another one.
  text = text:gsub("\n$", "")
  -- A blank line keeps the reply from continuing the Markdown quote.
  return "\n> " .. text:gsub("\n", "\n> ") .. "\n\n"
end

return M
