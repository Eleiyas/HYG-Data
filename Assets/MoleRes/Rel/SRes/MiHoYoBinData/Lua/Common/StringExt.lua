function string.is_valid(str)
  return str ~= nil and type(str) == "string" and 0 < #str
end

function string.wrap_noparse(text)
  local escaped_text = string.gsub(text or "", "<", "<noparse><</noparse>")
  return escaped_text
end
