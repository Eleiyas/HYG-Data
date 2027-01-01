local M = G.Class("StarBayDiaryQueryState")

function M.clone(source_state)
  local query_state = {
    searchText = source_state and source_state.searchText or "",
    selectedTypeIds = {},
    selectedRecorderTypes = {},
    requirePhoto = source_state and source_state.requirePhoto == true or false
  }
  for _, type_id in ipairs(source_state and source_state.selectedTypeIds or {}) do
    table.insert(query_state.selectedTypeIds, type_id)
  end
  for _, recorder_type in ipairs(source_state and source_state.selectedRecorderTypes or {}) do
    table.insert(query_state.selectedRecorderTypes, recorder_type)
  end
  return query_state
end

function M.has_confirmed_filter(query_state)
  return query_state and (#(query_state.selectedTypeIds or {}) > 0 or 0 < #(query_state.selectedRecorderTypes or {}) or query_state.requirePhoto == true)
end

local function clear_reused_table(tbl)
  tbl = tbl or {}
  table.clear(tbl)
  return tbl
end

function M.to_filter_selected(query_state, selected)
  selected = selected or {}
  selected.type = clear_reused_table(selected.type)
  selected.recorder = clear_reused_table(selected.recorder)
  selected.photo = clear_reused_table(selected.photo)
  for _, type_id in ipairs(query_state and query_state.selectedTypeIds or {}) do
    selected.type[type_id] = true
  end
  for _, recorder_type in ipairs(query_state and query_state.selectedRecorderTypes or {}) do
    selected.recorder[recorder_type] = true
  end
  if query_state and query_state.requirePhoto == true then
    selected.photo[true] = true
  end
  return selected
end

function M.from_filter_selected(selected, source_state, query_state)
  query_state = query_state or {}
  query_state.searchText = source_state and source_state.searchText or ""
  query_state.selectedTypeIds = clear_reused_table(query_state.selectedTypeIds)
  query_state.selectedRecorderTypes = clear_reused_table(query_state.selectedRecorderTypes)
  query_state.requirePhoto = selected and selected.photo and selected.photo[true] == true or false
  for type_id, is_on in pairs(selected and selected.type or {}) do
    if is_on == true then
      table.insert(query_state.selectedTypeIds, type_id)
    end
  end
  table.sort(query_state.selectedTypeIds, function(a, b)
    return (a or 0) < (b or 0)
  end)
  for recorder_type, is_on in pairs(selected and selected.recorder or {}) do
    if is_on == true then
      table.insert(query_state.selectedRecorderTypes, recorder_type)
    end
  end
  table.sort(query_state.selectedRecorderTypes, function(a, b)
    return tostring(a or "") < tostring(b or "")
  end)
  return query_state
end

return M
