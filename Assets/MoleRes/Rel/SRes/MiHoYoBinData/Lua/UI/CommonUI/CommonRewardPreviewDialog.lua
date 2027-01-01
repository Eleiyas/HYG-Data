local M = G.Class("CommonRewardPreviewDialog", G.UIWindow)
local base = G.UIWindow
local TITLE_TEXT_ID = "CommonRewardPreviewDialog_txt01"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/CommonUI/CommonRewardPreviewDialog"
  self.config.type = EUIType.Dialog
  self._reward_items = {}
end

function M:on_create()
  base.on_create(self)
  self:bind_close_btn(self._btn_close_1)
  self:bind_close_btn(self._btn_close_2, true)
end

function M:on_enable()
  base.on_enable(self)
  self:_refresh_title()
  self:_refresh_reward_list()
end

function M:_refresh_title()
  local data = self:get_extra_data() or {}
  local activity_name = ""
  if string.is_valid(data.activity_title_text_id) then
    activity_name = UIUtil.get_text_by_id(data.activity_title_text_id)
  elseif data.activity_id ~= nil and data.activity_id > 0 then
    local ui_cfg = ExcelDataUtil.get_value(typeof(BActivityUICfg), data.activity_id)
    activity_name = ui_cfg ~= nil and ui_cfg.activityname or ""
  end
  local has_title = string.is_valid(activity_name)
  UIUtil.set_active(self._txt_title01, has_title)
  if has_title then
    local title = UIUtil.get_text_by_id(TITLE_TEXT_ID, activity_name)
    UIUtil.set_text(self._txt_title01, title)
  end
end

function M:_refresh_reward_list()
  local data = self:get_extra_data()
  local reward_list = data ~= nil and data.reward_list or {}
  for index = 1, #reward_list do
    local panel = self._reward_items[index]
    if panel == nil then
      local obj = self._list_item:AddItem(0)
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

return M
