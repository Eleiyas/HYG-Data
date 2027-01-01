local M = G.Class("HairDyeingCoinItem", G.UIBase)
local base = G.UIBase
local num_roll_duration = 0.5

function M:init()
  base.init(self)
  self._item_id = nil
  self._shown_num = nil
  self._is_rolling = false
end

function M:on_create()
  base.on_create(self)
  self:bind_callback(self._btn_item, pack(self, M._on_btn_item))
end

function M:on_enable()
  base.on_enable(self)
  self:refresh_num()
end

function M:on_destroy()
  self:_stop_num_roll()
  base.on_destroy(self)
end

function M:_stop_num_roll()
  self._is_rolling = false
  if is_null(self._txt_num) then
    return
  end
  pcall(function()
    self._txt_num:CleanupRollHelper()
  end)
  local color = self._txt_num.color
  if color ~= nil and color.a < 1 then
    color.a = 1
    self._txt_num.color = color
  end
end

function M:refresh(item_id)
  if self._item_id ~= item_id then
    self:_stop_num_roll()
    self._shown_num = nil
  end
  self._item_id = item_id
  if item_id and 0 < item_id then
    item_module:set_item_icon(self._img_icon_coin, item_id, nil, nil, self:get_load_proxy())
  end
  self:refresh_num()
end

function M:refresh_num()
  if is_null(self._txt_num) or self._is_rolling then
    return
  end
  local num = self._item_id and hair_dyeing_module:get_material_num(self._item_id) or 0
  local shown = self._shown_num
  if shown ~= nil and num > shown then
    if not self._txt_num.gameObject.activeInHierarchy then
      return
    end
    self._shown_num = num
    self._is_rolling = true
    UIUtil.do_anim_txt_number_roll(self._txt_num, shown, num, num_roll_duration, nil, function()
      self._is_rolling = false
      if not is_null(self.game_obj) then
        self:refresh_num()
      end
    end)
    return
  end
  self._shown_num = num
  UIUtil.set_text(self._txt_num, tostring(num))
end

function M:get_item_id()
  return self._item_id
end

function M:_on_btn_item()
  if self._item_id and self._item_id > 0 then
    item_module:open_item_info_dialog(self._item_id, hair_dyeing_module:get_material_num(self._item_id))
  end
end

return M
