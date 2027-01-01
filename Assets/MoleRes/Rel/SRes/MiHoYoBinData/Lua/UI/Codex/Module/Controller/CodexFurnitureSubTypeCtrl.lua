local base_class = require("UI/Codex/Module/CodexSubTypeCtrlBase")
local M = G.Class("CodexFurnitureSubTypeCtrl", base_class)

function M:is_topic_unlocked()
  return false
end

function M:has_new_items()
  if codex_module:is_package_sub_type(self.sub_type) then
    return false
  end
  return base_class.has_new_items(self)
end

function M:has_reward_items()
  if codex_module:is_package_sub_type(self.sub_type) and self:_has_package_reward() then
    return true
  end
  return false
end

function M:_get_reindex_comparator()
  local data_tbl = self._item_id_to_data_tbl
  local cache = {}
  
  local function get_priority(id)
    if cache[id] ~= nil then
      return cache[id]
    end
    local cfg = ExcelDataUtil.get_value(typeof(BCodexCfg), id)
    local p = not is_null(cfg) and cfg.displaypriority or math.huge
    cache[id] = p
    return p
  end
  
  return function(a, b)
    local pa = get_priority(a)
    local pb = get_priority(b)
    if pa ~= pb then
      return pa > pb
    end
    return a < b
  end
end

function M:_init_group_counts()
  if self._item_count <= 0 then
    self._group_counts = {}
    return true
  end
  self._group_counts = {
    [1] = self._item_count
  }
  return true
end

return M
