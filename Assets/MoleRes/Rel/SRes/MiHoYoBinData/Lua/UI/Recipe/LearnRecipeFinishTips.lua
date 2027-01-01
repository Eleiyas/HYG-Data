local M = G.Class("LearnRecipeFinishTips", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/PacketView/LearnRecipeFinishDialog"
  self.config.type = EUIType.Tip
  self._cur_show_time = 0
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  recipe_module:_init_recipe_tracker_data()
end

function M:on_enable()
  base.on_enable(self)
  local extra = self:get_extra_data()
  if type(extra) == "table" then
    self._tracker_id = tonumber(extra.tracker_id)
    self._recipe_cfgs = table.shallow_copy(extra.recipe_cfgs or {})
    self._group_cfgs = table.shallow_copy(extra.group_cfgs or {})
  else
    self._tracker_id = tonumber(extra)
    self._recipe_cfgs = table.shallow_copy(recipe_module._tracker_id_map_cfg_id[self._tracker_id] or {})
    self._group_cfgs = table.shallow_copy(recipe_module._tracker_id_map_cfg_group[self._tracker_id] or {})
  end
  if table.count(self._group_cfgs) > 0 then
    self:_refresh_ui_group(self._group_cfgs[#self._group_cfgs].groupid)
    self._group_cfgs[#self._group_cfgs] = nil
  elseif table.count(self._recipe_cfgs) > 0 then
    self:_refresh_ui_recipe(self._recipe_cfgs[#self._recipe_cfgs].id)
    self._recipe_cfgs[#self._recipe_cfgs] = nil
  else
    self:close_self()
  end
end

function M:update(deltaTime)
  if self._cur_show_time > 0 then
    self._cur_show_time = self._cur_show_time - deltaTime
    if self._cur_show_time <= 0 then
      if table.count(self._recipe_cfgs) < 1 and 1 > table.count(self._group_cfgs) then
        self:_on_btn_hide_click()
      else
        self._cur_show_time = 2
        if 0 < table.count(self._group_cfgs) then
          self:_refresh_ui_group(self._group_cfgs[#self._group_cfgs].groupid)
          self._group_cfgs[#self._group_cfgs] = nil
        elseif 0 < table.count(self._recipe_cfgs) then
          self:_refresh_ui_recipe(self._recipe_cfgs[#self._recipe_cfgs].id)
          self._recipe_cfgs[#self._recipe_cfgs] = nil
        end
      end
    end
  end
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.close_learn_recipe_finish_page, function()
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
    self._cur_show_time = 2
  elseif key_tag == "hide" then
    UIManagerInstance:close(self.guid)
  end
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_hide, pack(self, M._on_btn_hide_click))
end

function M:_on_btn_hide_click()
  if self._is_hide or self:is_play_anim() then
    return
  end
  self._is_hide = true
  self:_close_ui()
end

function M:_refresh_ui_recipe(recipe_id)
  self._recipe_id = recipe_id
  self._type_state:SetState(0)
  local recipe_cfg = recipe_module:get_recipe_cfg_by_id(recipe_id)
  local item_cfg = item_module:get_cfg_by_id(recipe_cfg.itemid)
  item_module:set_recipe_card(self._img_recipe_bg, recipe_id, self:get_load_proxy())
  item_module:set_item_big_icon(self._img_icon, recipe_cfg.itemid, item_cfg, self:get_load_proxy())
  self._group_quality:SetState(not is_null(item_cfg) and (item_cfg.rank or 0) or 0)
  UIUtil.set_text(self._txt_name, string.format(UIUtil.get_text_by_id("DIY_LearnText_2"), not is_null(item_cfg) and item_cfg.name or ""))
  UIUtil.set_text_by_id(self._txt_title, "DIY_LearnTextbyTracker")
  self.binder:PlayAnimation("ShowLearnRecipeFinishInfoAnim")
  self._cur_show_time = 2
  self._is_hide = false
end

function M:_refresh_ui_group(group_id)
  self._type_state:SetState(1)
  local set_cfg = item_module:get_cfg_by_id(group_id)
  item_module:set_item_big_icon(self._img_icon, group_id, set_cfg, self:get_load_proxy())
  self._group_quality:SetState(not is_null(set_cfg) and (set_cfg.rank or 0) or 0)
  UIUtil.set_text(self._txt_name, string.format(UIUtil.get_text_by_id("DIY_LearnText_2"), not is_null(set_cfg) and set_cfg.name or ""))
  UIUtil.set_text_by_id(self._txt_title, "DIYGroup_LearnText")
  self.binder:PlayAnimation("ShowLearnRecipeFinishInfoAnim")
  self._cur_show_time = 2
  self._is_hide = false
end

function M:_close_ui()
  self._is_hide = true
  self._cur_show_time = 0
  player_module:play_exit_learn_anim()
  self.binder:PlayAnimation("HideLearnRecipeFinishInfoAnim")
end

return M
