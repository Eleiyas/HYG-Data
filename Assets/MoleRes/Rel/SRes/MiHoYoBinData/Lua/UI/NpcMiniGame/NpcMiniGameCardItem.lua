local M = G.Class("NpcMiniGameCardItem", G.UIBase)
local base = G.UIBase
local number_sprite_text = "<sprite name=\"Img_Num_NpcMiniGame_%d\" color=#5A4632>"
local card_type_enum = {
  Number = 0,
  Function = 1,
  Wild = 2,
  Unknown = 3
}
local card_type_enum_to_type_id = {
  [card_type_enum.Number] = 0,
  [card_type_enum.Function] = 1,
  [card_type_enum.Wild] = 2
}
local card_side_enum = {Front = 0, Back = 1}
local card_update_type = {Refresh = 0, Flip = 1}
local card_owner_type = {None = "None", Player = "Player"}
local animator_trigger = {
  In = "in",
  Out = "out",
  Add = "add",
  TurnFront = "turnfront",
  TurnBack = "turnback",
  Refresh = "refresh",
  Back = "back",
  Front = "front",
  Delete = "delete"
}

function M:init()
  base.init(self)
  self._data = nil
  self._allow_click = false
  self._add_on_enable = false
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_callbacks()
end

function M:on_enable()
  base.on_enable(self)
  if self._add_on_enable then
    self:_play_vx(animator_trigger.Add)
    self._add_on_enable = false
  else
    self:_play_vx(animator_trigger.In)
  end
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
end

function M:_add_ui_callbacks()
  self:bind_callback(self._btn_item, pack(self, M._on_btn_item))
end

function M:_on_btn_item()
  if not self._allow_click or is_null(self._data) or not self._data.IsClickable then
    return
  end
  self.holder:set_wait_highlight(false)
  CsNpcMiniGameManagerUtil.ClickCard(self._data.DeckCardId)
  EventCenter.Broadcast(EventID.OnNpcMiniGameClickCardEnd, 0)
end

function M:refresh(data)
  if is_null(data) then
    return
  end
  self._data = data
  self:_set_states(data)
  self:_refresh_card_view(data)
  self:_play_refresh_vx(data)
end

function M:play_update(data, update_type)
  if is_null(data) then
    return
  end
  local trigger = animator_trigger.Refresh
  if update_type == card_update_type.Flip then
    local last_side = self._last_data and self._last_data.CardSide and self._last_data.CardSide
    local new_side = data.CardSide
    if last_side == new_side then
      self:refresh(data)
      return
    end
    if last_side == card_side_enum.Back and new_side == card_side_enum.Front then
      trigger = animator_trigger.TurnFront
    elseif last_side == card_side_enum.Front and new_side == card_side_enum.Back then
      trigger = animator_trigger.TurnBack
    else
      trigger = new_side == card_side_enum.Front and animator_trigger.TurnFront or animator_trigger.TurnBack
    end
  else
    trigger = animator_trigger.Refresh
  end
  self._data = data
  self:_set_states(data)
  self:_refresh_card_view(data)
  self:_play_vx(trigger)
  CsCoroutineManagerUtil.Invoke(0.5, function()
    self:_play_refresh_vx(data)
  end)
end

function M:_set_states(data)
  self:_set_card_type(data)
  self:_set_owner_state(data)
  self:_set_select_state(data)
  self:_set_quality_type(data)
  self:_set_btn_state(data)
end

function M:_set_btn_state(data)
  self._btn_item.interactable = false
end

function M:_set_card_type(data)
  local card_type_id = card_type_enum_to_type_id[data.CardType]
  if card_type_id == nil then
    return
  end
  self._state_group_type:SetState(card_type_id)
end

function M:_set_owner_state(data)
  if is_null(data) or data.OwnerKey == card_owner_type.None then
    self._state_group_headicon:SetState(0)
    return
  end
  if data.OwnerKey == card_owner_type.Player then
    self:_set_player_headicon(data)
  else
    self:_set_npc_headicon(data)
  end
end

function M:_set_player_headicon(data)
  self._state_group_headicon:SetState(2)
  local avatar_id = player_module:get_player_data().playerServerData.AvatarID
  local avatar_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), avatar_id)
  if not_null(avatar_cfg) then
    UIUtil.set_image(self._img_head_icon_dynamic, avatar_cfg.respath, self:get_load_proxy())
  end
end

function M:_set_npc_headicon(data)
  self._state_group_headicon:SetState(1)
  if data.OwnerConfigId == 0 then
    return
  end
  local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), data.OwnerConfigId)
  if is_null(npc_cfg) then
    return
  end
  UIUtil.set_image(self._img_head_icon_dynamic, npc_cfg.iconnamesmall, self:get_load_proxy())
end

function M:_set_select_state(data)
end

function M:_set_quality_type(data)
  if data.CardType ~= card_type_enum.Function then
    return
  end
  if not data.UseQualityColor then
    self._state_group_quality:SetState(0)
  else
    local rank = item_module:get_item_quality_by_id(data.ItemId)
    self._state_group_quality:SetState(rank)
  end
end

function M:_refresh_card_view(data)
  self:_refresh_side_content(data)
  self:_refresh_item_name(data)
end

function M:play_flip()
  self:play_update(self._last_data or {}, card_update_type.Flip)
end

function M:play_delete()
  self:_play_vx(animator_trigger.Delete)
end

function M:play_out()
  self:_play_vx(animator_trigger.Out)
end

function M:_play_refresh_vx(data)
  if self:_need_show_back(data) then
    self:_play_vx(animator_trigger.Back)
  else
    self:_play_vx(animator_trigger.Front)
  end
end

function M:add_on_enable()
  self._add_on_enable = true
end

function M:_refresh_side_content(data)
  self._last_data = data
  if self:_need_show_back(data) then
    UIUtil.set_active(self._trans_front_content, false)
    return
  end
  UIUtil.set_active(self._trans_front_content, true)
  if data.CardType == card_type_enum.Number then
    local text = number_sprite_text:format(data.NumberConfigVar)
    UIUtil.set_text(self._txt_number, text)
  elseif data.CardType == card_type_enum.Function then
    if data.ItemId <= 0 then
      UIUtil.set_active(self._img_tree_dynamic, false)
    else
      UIUtil.set_active(self._img_tree_dynamic, true)
      item_module:set_item_big_icon(self._img_tree_dynamic, data.ItemId, nil, self:get_load_proxy())
    end
  end
end

function M:_refresh_item_name(data)
  if not data.UseItemName or data.CardType ~= card_type_enum.Function then
    UIUtil.set_text(self._txt_name, "")
    return
  end
  item_module:set_item_name(self._txt_name, data.ItemId)
end

function M:set_wait_highlight(is_wait)
  if not_null(self._data) and not self._data.IsClickable then
    self._state_group_highlight:SetState(0)
    self._allow_click = false
  else
    self._state_group_highlight:SetState(is_wait and 1 or 0)
    self._allow_click = is_wait
    self._btn_item.interactable = is_wait
  end
end

function M:_need_show_back(data)
  return data.CardType ~= card_type_enum.Wild and data.CardSide == card_side_enum.Back
end

function M:_play_vx(trigger, callback)
  if is_null(self._animator_helper) then
    return
  end
  self._animator_helper:SetTriggerWithCallback(trigger, callback)
end

return M
