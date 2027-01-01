local M = G.Class("PlayerVisitGiftItem", G.UIBase)
local base = G.UIBase

function M:init()
  base.init(self)
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self._item_cls = item_module:init_item_cls(self._trans_item)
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
  if not self._is_receive and self._data then
    self.holder:receive_gift(self, self._data.gift)
  end
end

function M:set_info(data)
  self._data = data
  item_module:set_item_cls(self._item_cls, data.gift.item_id, data.gift.item_num, self:get_load_proxy())
  self:set_receive(data.is_receive)
  UIUtil.set_text(self._txt_name, data.gift.sender_nickname)
  UIUtil.set_text(self._txt_time, TextMapFormatUtil.FormatDateYMD(TimeUtil.GetUtcDateTimeFromUnixTimeSeconds(data.gift.put_time):ToLocalTime()))
  local avatar_id = data.gift.sender_avatar_id
  local avatar_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), avatar_id)
  if avatar_cfg and avatar_cfg.respath then
    UIUtil.set_image(self._img_head, avatar_cfg.respath, self:get_load_proxy())
  end
end

function M:set_receive(is_receive)
  self._is_receive = is_receive
  self._btn_click.interactable = not is_receive
  self._state_receive:SetState(is_receive and 1 or 0)
  if self._is_receive then
    self._red_point:ShowRedPoint(red_point_module.point_style_type.none)
  else
    self._red_point:ShowRedPoint(red_point_module.point_style_type.strong_rp)
  end
end

function M:is_receive()
  return self._is_receive
end

function M:get_gift()
  return self._data and self._data.gift
end

return M
