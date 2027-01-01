local M = G.Class("CodexMainPage", G.UIWindow)
local base = G.UIWindow
local type_btn_item_class = "UI/Codex/CodexMainPageItem"
local search_mixin = require("UI/Codex/Search/CodexSearchMixin")

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Codex/CodexMainPage"
  self.config.type = EUIType.Page
  self._is_close = false
  self._type_to_btn_obj_map = {}
  self._type_btn_items = {}
  self._score_btn_red_point_type = RedPointType.None
  self._search_panel = nil
  self._search_panel_root = nil
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self:_add_lua_evt_listener()
  search_mixin.ensure_search_panel(self, function()
    return {include_package = false}
  end)
  if self._search_panel then
    self._search_panel:set_outside_click_callback(function(panel)
      panel:collapse()
    end)
    self._search_panel:set_field_state_callback(function(_is_open)
      self:_on_search_field_state_changed(_is_open)
    end)
  end
  local type_to_btn_obj_map = {
    [CodexDataType.Creature] = self._trans_btn_creature,
    [CodexDataType.Furniture] = self._trans_btn_furniture,
    [CodexDataType.Plant] = self._trans_btn_plant,
    [CodexDataType.Item] = self._trans_btn_item,
    [CodexDataType.Cloth] = self._trans_btn_clothes,
    [CodexDataType.Food] = self._trans_btn_food
  }
  for type, obj in pairs(type_to_btn_obj_map) do
    self._type_to_btn_obj_map[type] = obj
  end
  self:set_ui_culling(self.rect_trans, 2)
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  self:_refresh_page()
  self:_preload_type_ctrl_data()
end

function M:on_disable()
  base.on_disable(self)
  self._is_type_ctrl_preloaded = false
  self:_close_search_panel(true)
end

function M:on_destroy()
  base.on_destroy(self)
  self:_remove_lua_evt_listener()
end

function M:close_self()
  base.close_self(self)
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_ui_listener()
  self:bind_close_btn(self._btn_close)
  self:bind_callback(self._btn_score, pack(self, M._on_btn_score))
  if not_null(self._btn_fullscreen) then
    self:bind_callback(self._btn_fullscreen, pack(self, M._on_btn_fullscreen))
    UIUtil.set_active(self._btn_fullscreen, false)
  end
  if not_null(self._btn_season_codex) then
    self:bind_callback(self._btn_season_codex, pack(self, M._on_btn_season_codex))
  end
end

function M:_on_btn_season_codex()
  theme_season_module:open_season_codex_page()
end

function M:_on_btn_fullscreen()
  self:_close_search_panel()
end

function M:_on_search_field_state_changed(_is_open)
  if not_null(self._btn_fullscreen) then
    UIUtil.set_active(self._btn_fullscreen, false)
  end
end

function M:_close_search_panel(silent)
  search_mixin.close_search_panel(self, silent)
end

function M:_on_btn_score()
  if codex_module:has_total_score_progressed() and not codex_module:has_total_score_rewards() then
    self._score_btn_red_point_type = RedPointType.None
  end
  self._red_point_score:ShowRedPoint(self._score_btn_red_point_type)
  UIManagerInstance:open("UI/Codex/CodexScoreMainPage")
end

function M:_add_lua_evt_listener()
  self:add_lua_listener(lua_event_module.event_type.codex_total_reward_taken, pack(self, M._on_total_reward_taken))
  self:add_evt_listener(EventID.RefreshPhoneRed, pack(self, M._on_total_score_shown))
  self:add_lua_listener(lua_event_module.event_type.on_theme_season_data_changed, pack(self, M._refresh_season_codex_btn))
end

function M:_remove_lua_evt_listener()
end

function M:_on_total_reward_taken()
  self:_refresh_score_btn_red_point()
end

function M:_on_total_score_shown()
  self:_refresh_score_btn_red_point()
end

function M:_refresh_page()
  UIUtil.set_text_by_id(self._txt_title, "Codex_Name")
  self:_refresh_score_btn()
  self:_refresh_type_btns()
  self:_refresh_season_codex_btn()
end

function M:_refresh_season_codex_btn()
  if is_null(self._btn_season_codex) then
    return
  end
  local show = theme_season_module:is_season_active()
  UIUtil.set_active(self._btn_season_codex, show)
  if not show then
    return
  end
  if not_null(self._txt_option) then
    local season_name = theme_season_module:get_codex_season_name()
    if string.is_valid(season_name) then
      UIUtil.set_text(self._txt_option, season_name)
    end
  end
  local icon_path = theme_season_module:get_season_entry_icon_path()
  if is_null(self._img_story_icon) or not string.is_valid(icon_path) then
    return
  end
  UIUtil.set_image(self._img_story_icon.transform, icon_path, self:get_load_proxy())
end

function M:_refresh_score_btn()
  local curr_total_score = CsCodexModuleUtil.CodexTotalScoreData.TotalScore
  UIUtil.set_text(self._txt_score_num, curr_total_score)
  self:_refresh_score_btn_red_point()
end

function M:_refresh_score_btn_red_point()
  if codex_module:has_total_score_rewards() then
    self._score_btn_red_point_type = RedPointType.GiftRP
  elseif codex_module:has_total_score_progressed() then
    self._score_btn_red_point_type = RedPointType.NewRp
  else
    self._score_btn_red_point_type = RedPointType.None
  end
  self._red_point_score:ShowRedPoint(self._score_btn_red_point_type)
end

function M:_refresh_type_btns()
  local types = codex_module:get_types()
  for i = 1, #types do
    local type = types[i]
    local btn_obj = self._type_to_btn_obj_map[type]
    if btn_obj ~= nil then
      local ctl = self._type_btn_items[type]
      if ctl == nil then
        ctl = self:add_panel(type_btn_item_class, btn_obj)
        if ctl ~= nil then
          self._type_btn_items[type] = ctl
        else
          return false
        end
      end
      ctl:refresh({type = type})
    end
  end
  return true
end

function M:_preload_type_ctrl_data()
  if self._is_type_ctrl_preloaded then
    return
  end
  self._is_type_ctrl_preloaded = true
  CsCoroutineManagerUtil.InvokeNextFrame(function()
    if self._is_close then
      return
    end
    local types = codex_module:get_types()
    for i = 1, #types do
      local type = types[i]
      if codex_module:is_type_unlocked(type) then
        local type_ctrl = codex_module:get_type_ctrl(type)
        if type_ctrl then
          type_ctrl:get_all_sub_type_info()
        end
      end
    end
  end)
end

return M
