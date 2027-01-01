local M = G.Class("AvatarInfoPage", G.UIWindow)
local base = G.UIWindow
local title_container_cls = "UI/Social/PlayerTitleContainer"
local planet_rotate_speed = 0.2
local combined_title_text_color = "#FEF9D9CC"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Social/AvatarInfoPage"
  self.config.scene_prefab_path = "Scene/Map/4_UI/SceneMap_405_HaoYouZhanShi"
  self.config.type = EUIType.Page
  self._passerby_follow_target = nil
  self._passerby_look_target = nil
end

function M:on_prepare()
  base.on_prepare(self)
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  if not_null(self._trans_star_friend_title_parent) then
    self._title_item = self:add_panel(title_container_cls, self._trans_star_friend_title_parent)
  end
  self._editor_panel = self:add_panel_async("UI/MiniPlanetDIY/AvatarInfoEditorPanel", {
    on_exit = function()
      self:_exit_planet_diy()
    end
  }, self.trans)
end

function M:on_enable()
  base.on_enable(self)
  self:_init_scene_data()
  self:_load_player_star_with_diy()
  self._ui_state_group_tod:SetState(1)
  CsGameplayUtilitiesWeatherUtil.SuppressUIWindWithCurrentWeather()
  self:_refresh_view()
end

function M:on_disable()
  base.on_disable(self)
  self._diy_req_token = (self._diy_req_token or 0) + 1
  self:_exit_planet_diy()
  star_friend_social_module:exit_star_friend_info_page(true)
  star_friend_social_module:exit_star_friend_info_camera()
  CsGameplayUtilitiesWeatherUtil.ClearUIWeather()
end

function M:on_destroy()
  self._title_item = nil
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.change_name_succ, pack(self, M._refresh_avatar_info))
  self:add_lua_listener(lua_event_module.event_type.change_signature_succ, pack(self, M._refresh_avatar_info))
  self:add_lua_listener(lua_event_module.event_type.main_star_name_changed, pack(self, M._refresh_plant_info))
  self:add_evt_listener(EventID.LuaOnPlayerTitleChange, pack(self, M._refresh_title))
  self:add_lua_listener(lua_event_module.event_type.on_player_avatar_change, pack(self, M._refresh_avatar_info))
  self:add_evt_listener(EventID.onGenderPreferenceChange, pack(self, M._on_gender_pref_change))
  self:add_evt_listener(EventID.LuaOpenStateNotify, pack(self, M._refresh_planet_diy_entry))
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  self:bind_callback(self._btn_build, pack(self, M._on_btn_build_click))
  self:bind_callback(self._btn_edit, pack(self, M._on_btn_edit_click))
  self:bind_callback(self._btn_planet_diy, pack(self, M._on_btn_planet_diy_click))
  self._scroll_drag:SetDragCallback(pack(self, M._on_drag), nil, nil)
end

function M:_on_btn_close_click()
  if self._is_play_anim then
    return
  end
  self:close_self()
end

function M:_on_btn_build_click()
end

function M:_on_btn_planet_diy_click()
  if self._is_in_planet_diy then
    return
  end
  if not avatar_info_editor_module.is_diy_unlocked() then
    return
  end
  if avatar_info_editor_module.try_block_diy_with_tip() then
    return
  end
  if is_null(self.ui_scene_obj) then
    return
  end
  local planet_info = star_friend_social_module:get_info_star_info(player_module:get_player_uid())
  if planet_info == nil or not planet_info:IsValid() then
    return
  end
  if not CsFriendPlanetManagerUtil.PlanetATLIsEnterFinished() then
    return
  end
  local editor = CS.miHoYo.HYG.MiniPlanetDIYPlanetFactory.BeginEditOnDisplayPlanet(self.ui_scene_obj, planet_info)
  if is_null(editor) then
    Logger.LogError("AvatarInfoPage: BeginEditOnDisplayPlanet failed.")
    return
  end
  local edit_handler = editor.EditHandler
  local init_rotation = star_friend_social_module:get_info_star_init_rotation()
  if not is_null(edit_handler) and init_rotation ~= nil then
    edit_handler:SetHomeViewRotation(init_rotation)
  end
  self._is_in_planet_diy = true
  self._mini_planet_editor = editor
  self:_set_page_content_visible(false)
  self:_set_scene_ui_active(false)
  if self._editor_panel ~= nil then
    self._editor_panel:change_state(EUIState.Show)
  end
end

function M:_set_page_content_visible(is_visible)
  UIUtil.set_active(self._trans_page_content, is_visible)
  UIUtil.set_active(self._trans_page_top, is_visible)
end

function M:_set_scene_ui_active(is_active)
  lua_event_module:send_event(lua_event_module.event_type.set_click_scene_active, is_active)
  if is_active then
    local saved = self._saved_scene_hint_config
    self._saved_scene_hint_config = nil
    if saved ~= nil then
      scene_ui_manager:apply_scene_visibility_config(saved)
    end
    return
  end
  local saved = {}
  for scene_type, scene_path in pairs(scene_ui_manager.scene_paths) do
    if scene_ui_manager:is_scene_active(scene_type) then
      saved[scene_path] = true
    end
  end
  self._saved_scene_hint_config = saved
  scene_ui_manager:apply_scene_visibility_config({})
end

function M:_exit_planet_diy()
  if not self._is_in_planet_diy then
    return
  end
  self._is_in_planet_diy = false
  local has_unsaved_changes = self:_has_unsaved_diy_changes()
  if self._editor_panel ~= nil then
    self._editor_panel:change_state(EUIState.Hide)
  end
  CS.miHoYo.HYG.MiniPlanetDIYPlanetFactory.EndEditOnDisplayPlanet(self._mini_planet_editor)
  self._mini_planet_editor = nil
  self:_set_page_content_visible(true)
  self:_set_scene_ui_active(true)
  if has_unsaved_changes then
    self:_revert_diy_display()
  end
end

function M:_has_unsaved_diy_changes()
  if is_null(self._mini_planet_editor) then
    return false
  end
  local edit_handler = self._mini_planet_editor.EditHandler
  if is_null(edit_handler) or edit_handler.CanSave == nil then
    return false
  end
  return edit_handler:CanSave()
end

function M:_revert_diy_display()
  self:_send_diy_get(function(rsp)
    if is_null(rsp) or rsp.Retcode ~= 0 then
      return
    end
    local uid = player_module:get_player_uid()
    local planet_info = star_friend_social_module:get_info_star_info(uid)
    if planet_info == nil or not planet_info:IsValid() then
      return
    end
    CS.miHoYo.HYG.MiniPlanetDIYPlanetFactory.RebuildDisplayDecorations(planet_info, uid, rsp.EntityList)
  end)
end

function M:_on_btn_edit_click()
  local pos = CsUIUtil.CalculateCanvasLocalPosition(self._btn_edit.transform, UIManagerInstance.canvas_rect, 0.5, 1)
  local menus_data = {
    show_position = pos,
    state = 1,
    menus = {
      {
        desc = UIUtil.get_text_by_id("PLAYER_INFO_1"),
        valid = true,
        close = true,
        call_back_action = function()
          UIManagerInstance:open("UI/Avatar/AvatarPage")
        end
      },
      {
        desc = UIUtil.get_text_by_id("PLAYER_INFO_2"),
        valid = true,
        close = true,
        call_back_action = function()
          if CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseRename) then
            CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
            return
          end
          if SettingComplianceUtil.IsOverseasMinor() then
            UIUtil.show_tips_by_text_id("WeiChengNianHeGui_NiCheng_1")
            return
          end
          UIManagerInstance:open("UI/Social/AvatarInfoEditDialog", {show_mode = 0})
        end
      },
      {
        desc = UIUtil.get_text_by_id("PLAYER_INFO_3"),
        valid = true,
        close = true,
        call_back_action = function()
          if CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseSignature) then
            CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
            return
          end
          UIManagerInstance:open("UI/Social/AvatarInfoEditDialog", {show_mode = 1})
        end
      },
      {
        desc = UIUtil.get_text_by_id("PLAYER_INFO_4"),
        valid = true,
        close = true,
        call_back_action = function()
          UIManagerInstance:open("UI/Social/TitlePage")
        end
      }
    }
  }
  if OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateMainlandRename) then
    table.insert(menus_data.menus, {
      desc = UIUtil.get_text_by_id("ChangeStarNameDialog_txt_title_1"),
      valid = true,
      close = true,
      call_back_action = function()
        UIManagerInstance:open("UI/MainStarName/ChangeStarNameDialog")
      end
    })
  end
  UIManagerInstance:open("UI/Social/CommonMenuDialog", menus_data)
end

function M:_on_drag(delta)
  star_friend_social_module:rotate_planet(-(delta * planet_rotate_speed))
end

function M:_refresh_view()
  self:_refresh_avatar_info()
  self:_refresh_title()
  self:_refresh_plant_info()
  self:_refresh_planet_diy_entry()
  self:_refresh_lucky_bag_up_icon()
end

function M:_refresh_lucky_bag_up_icon()
  local unlocked = spring_festival_gate_module:is_drop_rate_up_activity_unlocked() and spring_festival_gate_module:is_tracker_8010_pass()
  if not unlocked then
    UIUtil.set_active(self._trans_icon, false)
    return
  end
  UIUtil.set_active(self._trans_icon, true)
  local item_id = tonumber(CsSpringFestivalModuleUtil.DailyUpLuckyBagId) or 0
  local has_data = 0 < item_id
  self._ui_state_online:SetState(has_data and 1 or 0)
  if not has_data or is_null(self._img_icon) then
    return
  end
  UIUtil.set_image(self._img_icon, item_module:get_item_icon(item_id), self:get_load_proxy())
end

function M:_refresh_planet_diy_entry()
  UIUtil.set_active(self._btn_planet_diy, avatar_info_editor_module.is_diy_unlocked())
end

function M:_refresh_avatar_info()
  local player_name = player_module:get_player_name()
  local signature = player_module:get_player_data().Signature
  UIUtil.set_text(self._txt_name, player_name)
  UIUtil.set_text(self._txt_signature, signature)
  local server_data = player_module:get_player_data().playerServerData
  local avatar_id = server_data.AvatarID
  local avatar_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), avatar_id)
  if avatar_cfg and avatar_cfg.respath then
    UIUtil.set_image(self._img_head, avatar_cfg.respath, self:get_load_proxy())
  end
end

function M:_refresh_title()
  if not self._title_item then
    return
  end
  local title_list = list_to_table(CsSocialModuleUtil.CurTitleIdList)
  local display_title = social_module:get_self_display_title()
  local pre_title_id = tonumber(title_list[1]) or 0
  local after_title_id = tonumber(title_list[2]) or 0
  local is_combined_title = 0 < pre_title_id and 0 < after_title_id
  self._title_item:set_text_color(is_combined_title and combined_title_text_color or nil)
  self._title_item:refresh(title_list, display_title)
end

function M:_on_gender_pref_change(arg)
  self:_refresh_title()
end

function M:_refresh_plant_info()
  local server_data = player_module:get_player_data().playerServerData
  local main_land_name = server_data.MainLandName .. UIUtil.get_text_by_id("MainStarName_Road")
  UIUtil.set_text(self._txt_planet_name, main_land_name)
  local galaxy_type = server_data.GalaxyType
  local galaxy_cfg = ExcelDataUtil.get_value(typeof(BRegionIconCfg), galaxy_type)
  if galaxy_cfg then
    UIUtil.set_image(self._img_planet, galaxy_cfg.bigicon, self:get_load_proxy())
    UIUtil.set_text(self._txt_galaxy_name, galaxy_cfg.regionname)
  end
end

function M:_load_player_star_with_diy()
  self:_send_diy_get(function(rsp)
    if is_null(rsp) or rsp.Retcode ~= 0 then
      star_friend_social_module:load_player_star()
      return
    end
    star_friend_social_module:load_player_star(rsp.EntityList)
  end)
end

function M:_send_diy_get(on_rsp)
  self._diy_req_token = (self._diy_req_token or 0) + 1
  local token = self._diy_req_token
  local req = CS.Proto.LittlePlanetDiyGetReq()
  req.TargetUid = player_module:get_player_uid()
  NetHandlerIns.net_handler:Send(req, function(rsp)
    if token ~= self._diy_req_token then
      return
    end
    on_rsp(rsp)
  end, typeof(CS.Proto.LittlePlanetDiyGetRsp), false)
end

function M:_init_scene_data()
  local ctrl_comp = UIUtil.find_cmpt(self.ui_scene_obj, nil, typeof(CS.GameModules.CompanionStar.CompanionStarCtrl))
  self._passerby_follow_target = UIUtil.find_trans(self.ui_scene_obj, "PasserbyFollowTarget")
  self._passerby_look_target = UIUtil.find_trans(self.ui_scene_obj, "PasserbyLookTarget")
  self._ui_state_group_tod = UIUtil.find_cmpt(self.ui_scene_obj, "state_group_tod", typeof(UIStateChangeGroup))
  star_friend_social_module:_init_friend_attributes(ctrl_comp)
end

return M
