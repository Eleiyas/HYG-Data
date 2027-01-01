local M = G.Class("MailFullReward", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self._item_id = nil
end

function M:on_create()
  base.on_create(self)
  self._item_cls = self:add_panel(item_module.item_v2_panel_cls_name, self.trans)
  self:_add_btn_listener()
end

function M:_add_btn_listener()
  self:bind_callback(self._btn, function()
    if self._item_id then
      item_module:open_item_info_dialog(self._item_id)
    end
  end)
end

function M:refresh_view(reward, is_taken)
  if is_null(reward) then
    return
  end
  self._item_id = reward.id
  self._item_cls:set_item_data(reward.id, reward.count)
  UIUtil.set_active(self._obj_done, is_taken)
end

return M
