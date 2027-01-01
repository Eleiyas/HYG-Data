local M = G.Class("LearnRecipeFinishDialog", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/PacketView/LearnRecipeFinishDialog"
  self.config.type = EUIType.Dialog
  self._cur_show_time = 0
  self._coroutine = nil
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  if self._is_show_diy_recipe_info_page then
    self._is_hide = true
    self._is_show_diy_recipe_info_page = false
    player_module:play_exit_learn_anim()
    self:close_self()
  else
    self._group_content.alpha = 0
    self._is_hide = true
  end
end

function M:update(deltaTime)
  if self._cur_show_time > 0 then
    self._cur_show_time = self._cur_show_time - deltaTime
    if self._cur_show_time <= 0 then
      self:_on_btn_hide_click()
    end
  end
end

function M:on_disable()
  base.on_disable(self)
  if self._coroutine then
    CsCoroutineManagerUtil.StopCoroutine(self._coroutine)
    self._coroutine = nil
  end
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.show_learn_recipe_finish_page, function(recipe_ids)
    if recipe_ids == nil or #recipe_ids <= 0 then
      return
    end
    self:_refresh_ui(recipe_ids)
  end)
  self:add_lua_listener(lua_event_module.event_type.close_learn_recipe_finish_page, function()
    self:_close_ui()
  end)
  self:add_evt_listener(EventID.CardLearnEnd, function(value)
    self:_close_ui()
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_hide)
end

function M:on_animation_event(key_tag)
  base.on_animation_event(self, key_tag)
  if key_tag == "show" then
  elseif key_tag == "hide" then
    UIManagerInstance:close(self.guid)
  end
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_info, pack(self, M._on_btn_info_click))
  self:bind_callback(self._btn_hide, pack(self, M._on_btn_hide_click))
end

function M:_on_btn_info_click()
  if self._is_hide or self:is_play_anim() then
    return
  end
  self._is_hide = true
  self._is_show_diy_recipe_info_page = true
  recipe_module:open_diy_recipe_info_page(self._recipe_id, {
    self._recipe_id
  })
end

function M:_on_btn_hide_click()
  if self._is_hide or self:is_play_anim() then
    return
  end
  self._is_hide = true
  self:_close_ui()
end

function M:_refresh_ui(recipe_ids)
  local recipe_id = recipe_ids[1]
  self._recipe_id = recipe_id
  self._cur_show_time = 3
  self._type_state:SetState(0)
  item_module:set_recipe_card(self._img_recipe_bg, recipe_id, self:get_load_proxy())
  local recipe_cfg = recipe_module:get_recipe_cfg_by_id(recipe_id)
  local item_id = not is_null(recipe_cfg) and recipe_cfg.itemid or 0
  local item_cfg = item_module:get_cfg_by_id(item_id)
  item_module:set_item_big_icon(self._img_icon, item_id, item_cfg, self:get_load_proxy())
  self._group_quality:SetState(not is_null(item_cfg) and (item_cfg.rank or 0) or 0)
  if 1 < #recipe_ids then
    UIUtil.set_text_by_id(self._txt_title, "Item_LearnBookMulti_Title")
    UIUtil.set_text_by_id(self._txt_name, "Item_LearnBookMulti_Name", #recipe_ids)
  else
    UIUtil.set_text_by_id(self._txt_title, "LearnRecipeFinishDialog_txt_title_3")
    UIUtil.set_text(self._txt_name, not is_null(item_cfg) and item_cfg.name or "")
  end
  self.binder:PlayAnimation("ShowLearnRecipeFinishInfoAnim")
  local x, y, z = player_module:get_player_pos_new()
  local ux, uy = UIUtil.world_to_ui(x, y + 1.1, z)
  self._trans_content:SetAnchoredPos(ux, uy + 60, 0)
  self._is_hide = false
end

function M:_close_ui()
  self._is_hide = true
  self._coroutine = nil
  player_module:play_exit_learn_anim()
  self._is_show_diy_recipe_info_page = false
  self.binder:PlayAnimation("HideLearnRecipeFinishInfoAnim")
end

return M
