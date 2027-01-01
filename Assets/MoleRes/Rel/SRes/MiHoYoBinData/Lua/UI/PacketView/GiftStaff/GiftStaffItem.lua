local M = G.Class("GiftStaffItem", G.UIBase)
local base = G.UIBase

function M:init()
  base.init(self)
  self._gift_item_list = {}
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  UIUtil.set_active(self._txt_num, false)
end

function M:on_enable()
  base.on_enable(self)
end

function M:register_events()
  base.register_events(self)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_click, pack(self, M._on_btn_click))
end

function M:_on_btn_click()
  if self._gift_data.state == 1 then
    self.holder.holder:remove_gift_from_table(self._gift_data.idx)
  end
end

function M:refresh_view(data)
  self._gift_data = data
  if data and data.cfg_id ~= 0 then
    local cfg = item_module:get_cfg_by_id(data.cfg_id)
    self._state_group_quality:SetState(cfg.rank)
    local is_recipe = item_module:item_is_recipe(data.cfg_id)
    self._state_gift:SetState(data.state)
    self._state_group_item:SetState(is_recipe and 1 or 0)
    if is_recipe then
      item_module:set_recipe_card(self._img_recipe_card, data.cfg_id, self:get_load_proxy())
      item_module:set_item_icon(self._img_recipe, data.cfg_id, cfg, nil, self:get_load_proxy())
    else
      item_module:set_item_icon(self._img_item, data.cfg_id, cfg, nil, self:get_load_proxy())
    end
  else
    self._state_group_item:SetState(0)
    self._state_gift:SetState(0)
  end
end

return M
