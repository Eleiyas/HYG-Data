local M = G.Class("HabitatItem", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self._habitat_id = 0
  self._star_objs = {}
end

function M:on_create()
  base.on_create(self)
end

function M:on_open()
  base.on_open(self)
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_close()
  base.on_close(self)
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
end

function M:refresh(habitat_id, session_new_ids)
  if habitat_id == nil or habitat_id == 0 then
    self._habitat_id = 0
    if not_null(self._tutorial_marker) then
      self._tutorial_marker:DeactiveDynamicTutorialKey()
    end
    blueprint_habitat_module:set_list_item_empty_state(self._obj_none, self._obj_get, true)
    return false
  end
  self._habitat_id = habitat_id
  local ui_cfg = blueprint_habitat_module:get_habitat_ui_cfg(self._habitat_id)
  local ok_logic, logic_cfg = CsHabitatModuleUtil.TryGetHabitatCfg(self._habitat_id)
  if not ok_logic or ui_cfg == nil then
    if not_null(self._tutorial_marker) then
      self._tutorial_marker:DeactiveDynamicTutorialKey()
    end
    blueprint_habitat_module:set_list_item_empty_state(self._obj_none, self._obj_get, true)
    return false
  end
  blueprint_habitat_module:set_list_item_empty_state(self._obj_none, self._obj_get, false)
  if not_null(self._tutorial_marker) then
    if self._habitat_id == 1001 then
      self._tutorial_marker:ActiveDynamicTutorialKey(TutorialUIKey.Blueprint_HabitatItem)
    else
      self._tutorial_marker:DeactiveDynamicTutorialKey()
    end
  end
  self:_refresh_info(ui_cfg)
  self:_refresh_npc(logic_cfg)
  self:_refresh_stars(logic_cfg)
  return self:_refresh_red_point(session_new_ids)
end

function M:_refresh_info(ui_cfg)
  if string.is_valid(ui_cfg.name) then
    UIUtil.set_text(self._txt_name, ui_cfg.name)
  end
  if string.is_valid(ui_cfg.tooltableicon) then
    UIUtil.set_image(self._img_pic, ui_cfg.tooltableicon, self:get_load_proxy())
  end
  if blueprint_habitat_module:has_habitat_ever_been_restored(self._habitat_id) then
    self._state_group:SetState(0)
  else
    self._state_group:SetState(1)
  end
end

function M:_refresh_npc(logic_cfg)
  local npc_icon
  if logic_cfg.RelatedNpcID ~= 0 then
    local npc_cfg = npc_module:get_npc_cfg(logic_cfg.RelatedNpcID)
    if npc_cfg and string.is_valid(npc_cfg.iconnamesmall) then
      npc_icon = npc_cfg.iconnamesmall
    end
  end
  if string.is_valid(npc_icon) then
    UIUtil.set_active(self._img_npc_icon, true)
    UIUtil.set_image(self._img_npc_icon, npc_icon, self:get_load_proxy())
  else
    UIUtil.set_active(self._img_npc_icon, false)
  end
end

function M:_refresh_stars(logic_cfg)
  local star_count = logic_cfg.Star or 0
  for i = 1, star_count do
    local obj = self._star_objs[i]
    if obj == nil then
      obj = self._list_stars:AddItem(0)
      self._star_objs[i] = obj
    end
    UIUtil.set_active(obj, true)
  end
  for i = star_count + 1, #self._star_objs do
    UIUtil.set_active(self._star_objs[i], false)
  end
end

function M:_refresh_red_point(session_new_ids)
  if self._habitat_id == 0 then
    self._red_point:ShowRedPoint(RedPointType.None)
    return false
  end
  local red_state = RedPointType.None
  local is_new_recorded = false
  if blueprint_habitat_module:has_habitat_ever_been_restored(self._habitat_id) and not blueprint_habitat_module:is_habitat_reward_claimed(self._habitat_id) then
    red_state = RedPointType.GiftRP
  end
  if not blueprint_habitat_module:is_habitat_unlock_recorded(self._habitat_id) then
    blueprint_habitat_module:record_habitat_unlock(self._habitat_id)
    is_new_recorded = true
    if session_new_ids ~= nil then
      session_new_ids[self._habitat_id] = true
    end
  end
  if red_state == RedPointType.None and (is_new_recorded or session_new_ids and session_new_ids[self._habitat_id]) then
    red_state = RedPointType.NewRp
  end
  self._red_point:ShowRedPoint(red_state)
  return is_new_recorded
end

function M:get_btn()
  return self._btn_item
end

function M:get_habitat_id()
  return self._habitat_id
end

return M
