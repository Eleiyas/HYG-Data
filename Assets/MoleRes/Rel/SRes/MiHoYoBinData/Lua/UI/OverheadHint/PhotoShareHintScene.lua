local M = G.Class("PhotoShareHintScene", "UI/OverheadHint/HintSceneBase")
local base = G.HintSceneBase

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/OverheadHint/PhotoShareHintScene"
  self.config.type = EUIType.Scene
  self.distance = 10
  self.hint_order = overhead_hint_module.overhead_hint_order.photo_share
  self.hint_item_cls_name = "UI/OverheadHint/PhotoShareHintItem"
  self._tbl_tips_id_and_guid = {}
  self:add_evt_listener(EventID.OnHintHideEvent, pack(self, M._on_hint_hide))
end

function M:on_create()
  base.on_create(self)
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
end

function M:_on_hint_hide(data)
  if data == nil or data.hintOrder ~= self.hint_order then
    return
  end
  local item = self.tbl_cur_show_hint_item and self.tbl_cur_show_hint_item[data.guid]
  if item == nil then
    return
  end
  if item._is_closing then
    self:remove_hint_item(data.guid)
    return
  end
  if item.on_distance_hide ~= nil then
    item:on_distance_hide()
  end
end

function M:_add_hint(params)
  local guid = params.guid
  local item = self:add_hint_item(guid)
  item:refresh_ui(params)
end

function M:_remove_hint(params)
  local guid = params.guid
  local item = self.tbl_cur_show_hint_item and self.tbl_cur_show_hint_item[guid]
  local matched = item ~= nil and (params.isReceive == nil or item._is_receive == true == (params.isReceive == true))
  if not matched then
    return
  end
  if params.isReceive then
    local can_play_out = item.game_obj ~= nil and not is_null(item.game_obj) and item.game_obj.activeInHierarchy
    if can_play_out then
      item:show_share_photo_preview(params)
    else
      self:remove_hint_item(guid)
    end
  else
    self:remove_hint_item(guid)
  end
end

function M:_show_share_photo_preview(params)
  local guid = params.guid
  local item = self:add_hint_item(guid)
  item:show_share_photo_preview(params)
end

return M
