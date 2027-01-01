local M = G.Class("HairDyeingSelectedFlowerItem", G.UIBase)
local base = G.UIBase
local COUNT_TEXT_ID = "HairDyeing_Flower_MultiSelectProgress"
local FILL_COLOR_HEX_NOT_ENOUGH = "#FD7855"
local FILL_COLOR_HEX_ENOUGH = "#E2C05B"

function M:init()
  base.init(self)
  self._item_id = nil
  self._on_click = nil
  self._is_show_num_mode = false
  self._trans_num_bg = nil
  self._trans_slot_slider = nil
  self._trans_slot_bar_bg = nil
  self._trans_slot_ring = nil
end

function M:on_create()
  base.on_create(self)
  if not is_null(self._btn_item) then
    self:bind_callback(self._btn_item, pack(self, M._on_btn_click))
  end
end

function M:_on_btn_click()
  if self._on_click then
    self._on_click(self._item_id)
  end
end

function M:set_on_click(callback)
  self._on_click = callback
end

function M:refresh(data)
  self._item_id = data.item_id
  self._is_show_num_mode = data.show_num ~= nil
  self._ui_state_group:SetState(1)
  if self._item_id and self._item_id > 0 then
    item_module:set_item_icon(self._img_icon, self._item_id, nil, nil, self:get_load_proxy())
  end
  self:_refresh_quality_state()
  if not is_null(self._img_icon_color) then
    UIUtil.set_active(self._img_icon_color, false)
  end
  if data.show_num ~= nil then
    if not_null(self._fill_buff) then
      UIUtil.set_active(self._fill_buff, false)
    end
    if not_null(self._txt_num) then
      UIUtil.set_active(self._txt_num, true)
      UIUtil.set_text(self._txt_num, tostring(data.show_num))
    end
    self:_refresh_num_bg(true)
    self:_refresh_slot_slider_mode(true)
    return
  end
  self:_refresh_slot_slider_mode(false)
  local cost = math.max(0, data.num or 0)
  local owned = 0
  if self._item_id and self._item_id > 0 then
    owned = hair_dyeing_module:get_material_num(self._item_id) or 0
  end
  local is_enough = cost <= owned
  if not_null(self._fill_buff) then
    local progress = 1
    if not is_enough and 0 < cost then
      progress = math.min(owned, cost) / cost
    elseif cost <= 0 then
      progress = 1
    end
    UIUtil.set_active(self._fill_buff, true)
    self._fill_buff.fillColor = ColorUtil.get_color(is_enough and FILL_COLOR_HEX_ENOUGH or FILL_COLOR_HEX_NOT_ENOUGH)
    if self._fill_buff.SetProgress then
      self._fill_buff:SetProgress(progress)
    else
      self._fill_buff.progress = progress
    end
  end
  if not_null(self._txt_num) then
    UIUtil.set_active(self._txt_num, true)
    if is_enough then
      UIUtil.set_text(self._txt_num, tostring(cost))
    else
      UIUtil.set_text_by_id(self._txt_num, COUNT_TEXT_ID, owned, cost)
    end
  end
  self:_refresh_num_bg(true)
end

function M:_refresh_quality_state()
  if not not_null(self._ui_state_group_quality) then
    return
  end
  local rank = 0
  if self._item_id and 0 < self._item_id then
    rank = item_module:get_item_quality_by_id(self._item_id) or 0
  end
  self._ui_state_group_quality:SetState(rank)
end

function M:_refresh_num_bg(is_show)
  if self._trans_num_bg == nil then
    local trans = UIUtil.find_trans(self.game_obj.transform, "node/img_bg")
    if is_null(trans) then
      self._trans_num_bg = false
      return
    end
    self._trans_num_bg = trans
  end
  if self._trans_num_bg == false then
    return
  end
  UIUtil.set_active(self._trans_num_bg, is_show == true)
end

function M:_refresh_slot_slider_mode(is_show_num)
  local show_num = is_show_num == true
  if self._trans_slot_slider == nil then
    local trans = UIUtil.find_trans(self.game_obj.transform, "node/slider_countdown")
    if is_null(trans) then
      self._trans_slot_slider = false
    else
      self._trans_slot_slider = trans
    end
  end
  if self._trans_slot_slider == false or is_null(self._trans_slot_slider) then
    self._trans_slot_slider = false
    return
  end
  UIUtil.set_active(self._trans_slot_slider, true)
  if self._trans_slot_bar_bg == nil then
    local trans = UIUtil.find_trans(self._trans_slot_slider, "Background")
    if is_null(trans) then
      self._trans_slot_bar_bg = false
    else
      self._trans_slot_bar_bg = trans
    end
  end
  if self._trans_slot_bar_bg ~= false and not is_null(self._trans_slot_bar_bg) then
    UIUtil.set_active(self._trans_slot_bar_bg, show_num)
  end
  if self._trans_slot_ring == nil then
    local trans = UIUtil.find_trans(self._trans_slot_slider, "Fill Area/Fill_buff")
    if is_null(trans) then
      self._trans_slot_ring = false
    else
      self._trans_slot_ring = trans
    end
  end
  if self._trans_slot_ring ~= false and not is_null(self._trans_slot_ring) then
    UIUtil.set_active(self._trans_slot_ring, not show_num)
  end
end

function M:get_item_id()
  return self._item_id
end

return M
