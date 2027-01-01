local M = G.Class("LeMiFootprintCountDialog", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/LeMiAchieve/LeMiFootprintCountDialog"
  self.config.type = EUIType.Dialog
  self._cur_index = 1
  self._category_list = nil
  self._all_category_list = nil
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self._all_category_list = le_mi_achievement_module:get_behavior_category_list()
  local extra_data = self:get_extra_data()
  local category = extra_data and extra_data.category
  local tab_index = category == 6 and 2 or 1
  self._tog_01:SetIsOnWithoutNotify(tab_index == 1)
  self._tog_02:SetIsOnWithoutNotify(tab_index == 2)
  self:_switch_tab(tab_index, category)
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_ui_listener()
  self:bind_close_btn(self._btn_close)
  self:bind_close_btn(self._btn_bg_close, true)
  self:bind_callback(self._btn_arrow_left, pack(self, M._on_btn_arrow_left_click))
  self:bind_callback(self._btn_arrow_right, pack(self, M._on_btn_arrow_right_click))
  self:bind_callback(self._tog_01, pack(self, M._on_tog_01_click))
  self:bind_callback(self._tog_02, pack(self, M._on_tog_02_click))
end

function M:_on_tog_01_click(is_on)
  if is_on then
    self:_switch_tab(1)
  end
end

function M:_on_tog_02_click(is_on)
  if is_on then
    self:_switch_tab(2)
  end
end

function M:_on_btn_arrow_left_click()
  if self._cur_index <= 1 then
    return
  end
  self._cur_index = self._cur_index - 1
  self:_refresh_category()
end

function M:_on_btn_arrow_right_click()
  if self._cur_index >= self:_get_category_count() then
    return
  end
  self._cur_index = self._cur_index + 1
  self:_refresh_category()
end

function M:_refresh_category()
  local category = self:_get_cur_category()
  if category == nil then
    return
  end
  local cfg = ExcelDataUtil.get_value(typeof(BBehaviorInfoCfg), category)
  if cfg then
    UIUtil.set_text_by_id(self._text_category, cfg.titletext)
    UIUtil.set_image(self._img_left_show, cfg.icon, self:get_load_proxy())
    UIUtil.set_text_by_id(self._text_include_list, cfg.contenttext)
  end
  local is_aqibao = category == self._all_category_list[6]
  if is_aqibao then
    local foot_step_data = le_mi_achievement_module:get_foot_step_data()
    local archpor_data = foot_step_data and foot_step_data.ArchporNodeData
    local is_slow = archpor_data and archpor_data.DailyItemLimit > 0 and archpor_data.DailyItemCount >= archpor_data.DailyItemLimit
    self._state_income:SetState(is_slow and 1 or 0)
    UIUtil.set_text_by_id(self._text_state, is_slow and "LeMiFootprintDailyPanel_TextEx_12" or "LeMiFootprintDailyPanel_TextEx_11")
  else
    local type_data = le_mi_achievement_module:get_foot_step_type_distance(category)
    local is_slow = type_data and type_data.IsSlow or false
    self._state_income:SetState(is_slow and 1 or 0)
    UIUtil.set_text_by_id(self._text_state, is_slow and "NPCTopicDialog_Placeholder_1text_state_2" or "NPCTopicDialog_Placeholder_1text_state_1")
  end
  local count = self:_get_category_count()
  UIUtil.set_text(self._text_num, string.format("%d/%d", self._cur_index, count))
  self:_refresh_arrow_state(count)
  self:_reset_include_scroll()
end

function M:_reset_include_scroll()
  self._scroll_include:StopMovement()
  self._scroll_include.verticalNormalizedPosition = 1
end

function M:_switch_tab(tab_index, category)
  self._state_tog_switch:SetState(tab_index - 1)
  self._category_list = {}
  if tab_index == 1 then
    for index = 1, math.min(5, #self._all_category_list) do
      table.insert(self._category_list, self._all_category_list[index])
    end
  elseif self._all_category_list[6] then
    table.insert(self._category_list, self._all_category_list[6])
  end
  self._cur_index = self:_index_of_category(category) or 1
  self:_refresh_category()
end

function M:_refresh_arrow_state(count)
  self._btn_arrow_left.interactable = self._cur_index > 1
  self._btn_arrow_right.interactable = count > self._cur_index
end

function M:_get_category_count()
  return self._category_list and #self._category_list or 0
end

function M:_get_cur_category()
  if self._category_list == nil then
    return nil
  end
  return self._category_list[self._cur_index]
end

function M:_index_of_category(category)
  if self._category_list == nil then
    return nil
  end
  for i, v in ipairs(self._category_list) do
    if v == category then
      return i
    end
  end
  return nil
end

return M
