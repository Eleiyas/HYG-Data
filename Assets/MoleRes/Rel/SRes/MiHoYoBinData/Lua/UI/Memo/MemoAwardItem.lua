local M = G.Class("MemoAwardItem", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self._item_cls = nil
  self._award_data = nil
end

function M:on_create()
  base.on_create(self)
  self._item_cls = self:add_panel(item_module.item_v2_panel_cls_name, self.trans)
  self:bind_callback(self._item_cls:get_btn(), function()
    if is_null(self._award_data) then
      return
    end
    local cfg = ExcelDataUtil.get_value(typeof(BItemUseCfg), self._award_data.id)
    if not_null(cfg) and cfg.effecttype == "ITEM_USE_EFFECT_OPEN_RANDOM_BOX" then
      local data = {
        box_id = self._award_data.id
      }
      UIManagerInstance:open("UI/GachaGiftBox/GachaGiftBoxDialog", data)
    else
      item_module:open_item_info_dialog(self._award_data.id, self._award_data.num)
    end
  end)
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:refresh(award_data)
  self:set_active(not is_null(award_data))
  self._award_data = award_data
  if is_null(award_data) then
    return
  end
  self._item_cls:set_item_data(award_data.id, 0)
  self._item_cls:set_num(award_data.min_num, award_data.max_num)
end

return M
