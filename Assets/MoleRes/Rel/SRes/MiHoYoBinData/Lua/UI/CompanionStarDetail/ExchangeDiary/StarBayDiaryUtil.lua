local M = G.Class("StarBayDiaryUtil")
local default_search_history_limit = 10
local search_history_limit_cfg_id = 196

function M.normalize_text(text)
  if text == nil then
    return ""
  end
  text = tostring(text)
  text = string.gsub(text, "^%s+", "")
  text = string.gsub(text, "%s+$", "")
  return text
end

function M.format_diary_date(timestamp)
  local date_time = TimeUtil.ChangeServerUtcTimeToServerLocalTime(timestamp or 0)
  return TextMapFormatUtil.FormatDateYMD(date_time)
end

function M.clear_image_if_valid(target)
  if is_null(target) then
    return
  end
  target.sprite = nil
end

function M.get_search_history_limit()
  local cfg = ExcelDataUtil.get_value(typeof(BPlayerCfg), search_history_limit_cfg_id)
  if cfg and cfg.value and cfg.value > 0 then
    return cfg.value
  end
  return default_search_history_limit
end

function M.load_search_history(history_limit)
  local result = {}
  local history_str = CsLocalSaveDataUtil.GetString(LocalSaveID.StarBayDiarySearchHistory, "")
  if not string.is_valid(history_str) then
    return result
  end
  for segment in string.gmatch(history_str, [[
[^
]+]]) do
    segment = M.normalize_text(segment)
    if string.is_valid(segment) then
      table.insert(result, segment)
    end
    if history_limit <= #result then
      break
    end
  end
  return result
end

function M.save_search_history(history_list)
  CsLocalSaveDataUtil.SetString(LocalSaveID.StarBayDiarySearchHistory, table.concat(history_list or {}, "\n"))
end

function M.record_search_history(search_text, source_history, history_limit)
  search_text = M.normalize_text(search_text)
  if not string.is_valid(search_text) then
    return source_history or {}, history_limit
  end
  local new_history = {search_text}
  for _, item in ipairs(source_history or {}) do
    item = M.normalize_text(item)
    if string.is_valid(item) and item ~= search_text then
      table.insert(new_history, item)
    end
    if history_limit <= #new_history then
      break
    end
  end
  M.save_search_history(new_history)
  return new_history, history_limit
end

return M
