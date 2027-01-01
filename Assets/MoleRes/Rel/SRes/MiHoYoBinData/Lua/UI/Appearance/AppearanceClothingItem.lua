local M = G.Class("AppearanceClothingItem", G.UIPanel)
local base = G.UIPanel
local worn_state = {not_worn = 0, worn = 1}

function M:init()
  base.init(self)
  self._index = 0
  self._is_worn = false
  self._guid = 0
  self._name_str = ""
  self._item_id = 0
  self._is_new = false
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

function M:refresh(guid, index)
  self._guid = guid
  self._index = index
  self._is_worn = false
  UIUtil.set_active(self._obj_empty, guid == 0)
  UIUtil.set_active(self._obj_content, guid and 0 < guid)
  if guid == nil or guid < 0 then
    return
  end
  local item = back_bag_module:get_item_from_manager_by_guid(guid, PlayerBagManagerType.Normal)
  if is_null(item) then
    return
  end
  self._item_id = item.ConFigID
  local item_cfg = item_module:get_cfg_by_id(self._item_id)
  self._name_str = item_module:get_item_name_by_id(self._item_id)
  item_module:set_item_big_icon(self._img_icon, 0, item_cfg, self:get_load_proxy())
  self._ui_start_group_rank:SetState(item_cfg.rank)
  self._is_worn = appearance_module:clothing_is_worn_by_guid(guid)
  self._is_new = not red_point_module:is_recorded_with_id(red_point_module.red_point_type.appearance_cloth_new, self._item_id)
  self:refresh_worn_and_select_state()
end

function M:get_index()
  return self._index
end

function M:get_btn()
  return self._btn
end

function M:is_worn()
  return self._is_worn
end

function M:get_guid()
  return self._guid
end

function M:get_cfg_id()
  return self._item_id
end

function M:get_name_str()
  return self._name_str
end

function M:get_trans()
  return self.trans
end

function M:refresh_worn_and_select_state()
  local state = self._is_worn and worn_state.worn or worn_state.not_worn
  self._ui_start_group_worn:SetState(state)
  self:_refresh_red_point()
end

function M:set_red_point_state()
  if self._is_new then
    red_point_module:record_with_id(red_point_module.red_point_type.appearance_cloth_new, self._item_id)
    self._is_new = false
  end
  self:_refresh_red_point()
end

function M:_refresh_red_point()
  if self._is_new then
    self._red_point:ShowRedPoint(red_point_module.point_style_type.new_rp)
  else
    self._red_point:ShowRedPoint(red_point_module.point_style_type.none)
  end
end

function M:refresh_tutorial_key(index)
  local dynamic_tutorial_ui_key = tutorial_module:check_tutorial_dynamic_key(GraphDynamicUIKeyType.UnlockCloth, index)
  if dynamic_tutorial_ui_key and dynamic_tutorial_ui_key ~= 0 then
    self._tutorial_marker:ActiveDynamicTutorialKey(dynamic_tutorial_ui_key)
    return true
  end
  return false
end

function M:is_worn()
  return self._is_worn
end

return M
