local M = G.Class("CommonActivityReward", G.UIPanel)
local base = G.UIPanel

function M:on_create()
  base.on_create(self)
  self._reward_items = {}
  self._reward_list = {}
  self._activity_id = 0
  self._activity_title_text_id = nil
  self:bind_callback(self._btn_circle_s_dark, pack(self, M._on_reward_plus_click))
end

function M:refresh(reward_list, is_show_reward_plus, activity_id, activity_title_text_id)
  self._reward_list = reward_list or {}
  self._activity_id = tonumber(activity_id) or 0
  self._activity_title_text_id = activity_title_text_id
  local has_reward = #self._reward_list > 0
  UIUtil.set_active(self._btn_circle_s_dark, has_reward and is_show_reward_plus == true)
  self:_refresh_reward_items(self._reward_list)
  self:set_active(has_reward)
end

function M:_refresh_reward_items(reward_list)
  for index = 1, #reward_list do
    local panel = self._reward_items[index]
    if panel == nil then
      local obj = self._layout_itemreward:AddItem(0)
      if not_null(obj) then
        panel = self:add_panel(item_module.item_v2_panel_cls_name, obj)
        self._reward_items[index] = panel
      end
    end
    if panel ~= nil then
      local reward = reward_list[index]
      local item_id = reward
      local count
      if type(reward) == "table" then
        item_id = reward.item_id
        count = reward.count
      end
      panel:set_item_data(item_id, count)
      panel:bind_item_info_btn(item_id, nil, true)
      panel:set_active(true)
    end
  end
  for index = #reward_list + 1, #self._reward_items do
    self._reward_items[index]:set_active(false)
  end
end

function M:_on_reward_plus_click()
  common_ui_module:show_reward_preview_dialog(self._reward_list, self._activity_id, self._activity_title_text_id)
end

return M
