local M = {}

local function plain(text)
  text = text:gsub("\r\n", "\n"):gsub("\r", "\n")
  -- Escape and other terminal control characters can break out of a paste.
  if text:find("[%z\1-\8\11\12\14-\31\127]") or text:find("\194[\128-\159]") then
    return nil, "Annotations cannot contain terminal control characters."
  end
  return text
end

local function trim(text)
  return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

function M.is_blank(text)
  -- Lua's %s does not include the non-ASCII Unicode White_Space characters.
  text = text
    :gsub("\194[\133\160]", "")
    :gsub("\225\154\128", "")
    :gsub("\226\128[\128-\138\168\169\175]", "")
    :gsub("\226\129\159", "")
    :gsub("\227\128\128", "")
  return not text:find("%S")
end

function M.preview(quote)
  local text, err = plain(quote)
  if not text then
    return nil, err
  end
  text = trim(text:gsub("%s+", " "))
  local count = 0
  -- Lua 5.1 strings are byte-indexed. Cut before a UTF-8 leading byte.
  for start in text:gmatch("()[^\128-\191]") do
    if count == 80 then
      text = text:sub(1, start - 1) .. "…"
      break
    end
    count = count + 1
  end
  return "“" .. text .. "”"
end

function M.format(quote, comment)
  if M.is_blank(comment) then
    return nil
  end
  local note, err = plain(comment)
  if not note then
    return nil, err
  end
  note = trim(note)
  local text
  text, err = plain(quote)
  if not text then
    return nil, err
  end

  -- A final newline terminates the selected line; it does not add another one.
  text = text:gsub("\n$", "")
  return "\n\n> " .. text:gsub("\n", "\n> ") .. "\n\n" .. note .. "\n\n"
end

return M
