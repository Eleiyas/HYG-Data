local M = G.Class("CodexTypeCtrlBase")

function M:__ctor()
  self.type = nil
  self.type_name = ""
  self._sub_type_list = nil
  self._sub_type_ctrls = nil
  self._sub_type_ctrl_class_default = "UI/Codex/Module/CodexSubTypeCtrlBase"
  self._type_to_sub_type_ctrl_class_tbl = {
    [CodexDataType.Creature] = "UI/Codex/Module/Controller/CodexCreatureSubTypeCtrl",
    [CodexDataType.Furniture] = "UI/Codex/Module/Controller/CodexFurnitureSubTypeCtrl",
    [CodexDataType.Cloth] = "UI/Codex/Module/Controller/CodexFurnitureSubTypeCtrl"
  }
  self._sub_type_to_sub_type_ctrl_class_tbl = {}
  self._item_count = -1
  self._unlocked_item_count = -1
  self._topic_levels = 0
end

function M:init(type)
  self.type = type
  self:_init_sub_types()
  self:_init_sub_type_ctrls()
end

function M:__delete()
  self:_clear_sub_type_ctrls()
end

function M:update_data()
  self._item_count = -1
  self._unlocked_item_count = -1
  for _, ctrl in pairs(self._sub_type_ctrls) do
    ctrl:update_sub_type_data()
  end
end

function M:invalidate_counts()
  self._unlocked_item_count = -1
  if self._sub_type_ctrls == nil then
    return
  end
  for _, ctrl in pairs(self._sub_type_ctrls) do
    ctrl:invalidate_counts()
  end
end

function M:get_unlocked_item_count()
  if self._sub_type_ctrls == nil then
    return 0
  end
  local count = 0
  for sub_type, ctrl in pairs(self._sub_type_ctrls) do
    if not codex_module:is_package_sub_type(sub_type) then
      count = count + ctrl:get_unlocked_item_count()
    end
  end
  return count
end

function M:get_item_count()
  if self._sub_type_ctrls == nil then
    return 0
  end
  if self._item_count ~= -1 then
    return self._item_count
  end
  local count = 0
  for sub_type, ctrl in pairs(self._sub_type_ctrls) do
    if not codex_module:is_package_sub_type(sub_type) then
      count = count + ctrl:get_item_count()
    end
  end
  self._item_count = count
  return count
end

function M:is_topic_unlocked()
  for _, ctrl in pairs(self._sub_type_ctrls) do
    if ctrl:is_topic_unlocked() then
      return true
    end
  end
  return false
end

function M:get_medal_statics()
  if self._sub_type_ctrls == nil then
    return {}
  end
  local statics = {}
  local levels = self:get_topic_levels()
  for i = 1, levels do
    table.insert(statics, 0)
  end
  for _, ctrl in pairs(self._sub_type_ctrls) do
    local sub_statics = ctrl:get_medal_statics()
    for i = 1, #sub_statics do
      statics[i] = statics[i] + sub_statics[i]
    end
  end
  return statics
end

function M:is_topic_type()
  if not self._sub_type_ctrls then
    return false
  end
  for _, ctrl in pairs(self._sub_type_ctrls) do
    if ctrl:is_topic_sub_type() then
      return true
    end
  end
  return false
end

function M:get_topic_levels()
  if not self:is_topic_type() then
    return 0
  end
  if not self._sub_type_ctrls then
    return 0
  end
  if 0 < self._topic_levels then
    return self._topic_levels
  end
  for _, ctrl in pairs(self._sub_type_ctrls) do
    self._topic_levels = math.max(self._topic_levels, ctrl:get_topic_levels())
  end
  return self._topic_levels
end

function M:get_highest_medal_statics()
  local statics = {}
  if self._sub_type_ctrls == nil then
    return statics
  end
  local topic_levels = self:get_topic_levels()
  for i = 1, topic_levels do
    table.insert(statics, 0)
  end
  for _, ctrl in pairs(self._sub_type_ctrls) do
    local sub_statics = ctrl:get_highest_medal_statics()
    for i = 1, #sub_statics do
      statics[i] = statics[i] + sub_statics[i]
    end
  end
  return statics
end

function M:get_all_sub_type_info()
  if self._sub_type_ctrls == nil then
    return {}
  end
  local infos = {}
  for sub_type, ctrl in pairs(self._sub_type_ctrls) do
    local sub_type_info = ctrl:get_sub_type_info()
    sub_type_info.type = self.type
    table.insert(infos, sub_type_info)
  end
  return infos
end

function M:get_sub_type_ctrl(sub_type)
  if self._sub_type_ctrls == nil and not self:_init_sub_type_ctrls() then
    return nil
  end
  return self._sub_type_ctrls[sub_type]
end

function M:has_reward_items()
  if self._sub_type_ctrls == nil and not self:_init_sub_type_ctrls() then
    return false
  end
  for _, ctrl in pairs(self._sub_type_ctrls) do
    if ctrl:has_reward_items() then
      return true
    end
  end
  return self:_has_global_tag_num_reward()
end

function M:_has_global_tag_num_reward()
  local strategy = codex_module:get_type_view_strategy(self.type)
  if not strategy or strategy:get_tag_num_reward_type() ~= codex_module.TagNumRewardType.Global then
    return false
  end
  local tag = codex_module:get_main_tag(self.type)
  if not tag or tag == "" then
    return false
  end
  local cs_list = CsCodexModuleUtil.GetTagNumRewardListByTag(tag)
  if is_null(cs_list) then
    return false
  end
  for i = 0, cs_list.Count - 1 do
    local rd = cs_list[i]
    if rd.IsUnlocked and not rd.IsRewardTaken then
      return true
    end
  end
  return false
end

function M:has_new_items()
  if self._sub_type_ctrls == nil and not self:_init_sub_type_ctrls() then
    return false
  end
  for _, ctrl in pairs(self._sub_type_ctrls) do
    if ctrl:has_new_items() then
      return true
    end
  end
  return false
end

function M:sort_data_by_sub_type_sequence(data_list)
  local data_groups = codex_module:group_data_by_sub_type(data_list)
  local sorted_data_groups = {}
  for sub_type, data_group in pairs(data_groups) do
    if self:_is_right_sub_type(sub_type) then
      local sorted_data_group = self._sub_type_ctrls[sub_type]:sort_data_by_sequence(data_group)
      if sorted_data_group then
        sorted_data_groups[sub_type] = sorted_data_group
      end
    end
  end
  return sorted_data_groups
end

function M:_init_sub_types()
  if self.type == nil then
    return false
  end
  local cs_sub_type_list = CsCodexModuleUtil.GetSubTypesByType(self.type)
  self._sub_type_list = list_to_table(cs_sub_type_list)
  return true
end

function M:_init_sub_type_ctrls()
  if self._sub_type_list ~= nil or self:_init_sub_types() then
    self._sub_type_ctrls = {}
    for _, sub_type in ipairs(self._sub_type_list) do
      local class = self._sub_type_to_sub_type_ctrl_class_tbl[sub_type] or self._type_to_sub_type_ctrl_class_tbl[self.type] or self._sub_type_ctrl_class_default
      local sub_type_ctrl = G.New(class)
      sub_type_ctrl:init(sub_type)
      self._sub_type_ctrls[sub_type] = sub_type_ctrl
    end
    return true
  end
  return false
end

function M:_clear_sub_type_ctrls()
  if self._sub_type_ctrls == nil then
    return
  end
  for _, ctrl in pairs(self._sub_type_ctrls) do
    ctrl:Delete()
  end
  self._sub_type_ctrls = {}
end

function M:_is_right_sub_type(sub_type)
  return self._sub_type_ctrls[sub_type] ~= nil
end

return M
