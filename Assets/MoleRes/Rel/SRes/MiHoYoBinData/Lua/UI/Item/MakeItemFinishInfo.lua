local M = G.Class("MakeItemFinishInfo", G.UIWindow)
local base = G.UIWindow
local time_lime_play_def_speed = 1
local time_lime_play_add_speed = 1.6
local add_speed_cd = 0.5
local handbook_page_cls = "UI/Recipe/DIYHandbookNewPage"
local quality_state = {
  Grey = 0,
  Green = 1,
  Purple = 2,
  Gold = 3
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Item/MakeItemFinishInfo"
  self.config.type = EUIType.Page
  self.config.scene_prefab_path = "Scene/Map/4_UI/SceneMap_UI_Recipe"
  self._is_close = false
  self._rota_speed = 0
  self._cur_speed_cd = 0
  self._cur_speed = time_lime_play_def_speed
  self._is_btn_close_click = false
  self._is_change_time = false
  self._finish_ui_revealed = false
  self._pending_reveal_after_cutscene = false
  self._is_hide_close_listener = false
  self._finish_sfx_played = false
  self._bg_prewarmed = false
  self._bg_scene_ready = false
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  if self._finish_ui_revealed then
    self._img_mask.raycastTarget = false
    if not is_null(self._canvas_group) then
      self._canvas_group.alpha = 1
    end
    return
  end
  local mid = item_module:get_cur_make_item_id()
  if mid ~= nil and 0 < mid then
    self._item_id = mid
  end
  if self._item_id ~= nil and 0 < self._item_id then
    self._img_mask.raycastTarget = true
    self._canvas_group.alpha = 0
    if self._pending_reveal_after_cutscene or mid == nil or mid <= 0 then
      self._pending_reveal_after_cutscene = false
      self:try_reveal_after_cutscene()
    end
  else
    self:_refresh_ui()
  end
end

function M:on_disable()
  base.on_disable(self)
  item_module:set_cur_make_item_id(0)
  InputManagerIns:unlock_input(input_lock_from.Common)
end

function M:update(deltaTime)
  if self._cur_speed_cd > 0 then
    self._cur_speed_cd = self._cur_speed_cd - deltaTime
    if self._cur_speed_cd <= 0 then
      self._cur_speed = time_lime_play_def_speed
      CsCutsceneManagerUtil.SetSpeed(self._cur_speed)
    end
  end
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.CloseMakeItemFinishInfo, function()
    self:_close()
  end)
  self:add_evt_listener(EventID.LuaSetTimeLineTimeChangeState, function()
    self:_set_time_change_state(not self._is_change_time)
  end)
  self:add_evt_listener(EventID.OnCutscenePlaying, function(is_play)
    if is_play then
      return
    end
    self:try_reveal_after_cutscene()
  end)
end

function M:try_reveal_after_cutscene()
  if self._is_close then
    return
  end
  if self._finish_ui_revealed then
    return
  end
  if self._item_id == nil or self._item_id <= 0 then
    local mid = item_module:get_cur_make_item_id()
    if mid ~= nil and 0 < mid then
      self._item_id = mid
    else
      return
    end
  end
  self:_prewarm_bg_scene()
  if not self.is_active then
    self._pending_reveal_after_cutscene = true
    return
  end
  if not is_null(self._canvas_group) and self._canvas_group.alpha > 0.01 then
    self._finish_ui_revealed = true
    self._img_mask.raycastTarget = false
    return
  end
  self:_refresh_ui()
end

function M:_prewarm_bg_scene()
  if self._bg_prewarmed then
    return
  end
  if self._item_id == nil or self._item_id <= 0 then
    return
  end
  if not self.is_active then
    self._pending_reveal_after_cutscene = true
    return
  end
  self._bg_prewarmed = true
  ModelPreviewManagerIns:hide()
  ModelPreviewManagerIns:show_item_by_id(self._rect_raw, self._item_id, nil, {
    view_name = self.__cname
  })
  self._bg_scene_ready = true
end

function M:_reveal_ui()
  if self._is_close or self._finish_ui_revealed then
    return
  end
  if not self.is_active then
    self._pending_reveal_after_cutscene = true
    return
  end
  self._finish_ui_revealed = true
  self._pending_reveal_after_cutscene = false
  self._img_mask.raycastTarget = false
  self:_set_time_change_state(false)
  self._canvas_group.alpha = 1
  self.binder:PlayAnimation("MakeItemFinishInfoShowAnim")
  CsBlackScreenManagerUtil.CloseBlackScreen()
end

function M:_set_time_change_state(state)
  if self._is_change_time == state then
    return
  end
  self._is_change_time = state
  if not self._is_change_time then
    self._cur_speed_cd = 0
    self._cur_speed = time_lime_play_def_speed
    CsCutsceneManagerUtil.SetSpeed(self._cur_speed)
  end
end

function M:_cleanup_preview_scene()
  if ModelPreviewManagerIns ~= nil then
    ModelPreviewManagerIns:hide()
  end
end

function M:clear_on_relogin()
  base.clear_on_relogin(self)
  self._is_close = true
  self._finish_ui_revealed = false
  self._pending_reveal_after_cutscene = false
  self._finish_sfx_played = false
  self._bg_prewarmed = false
  self._bg_scene_ready = false
  self:_set_time_change_state(false)
  self:_cleanup_preview_scene()
  item_module:set_cur_make_item_id(0)
end

function M:_close()
  if self._is_close then
    return
  end
  self._is_close = true
  self._finish_ui_revealed = false
  self._pending_reveal_after_cutscene = false
  self._finish_sfx_played = false
  self._bg_prewarmed = false
  self._bg_scene_ready = false
  self:_cleanup_preview_scene()
  UIManagerInstance:close(self.guid)
end

function M:on_animation_event(key_tag)
  base.on_animation_event(self, key_tag)
  if key_tag == "exit" and self._is_btn_close_click then
    self._is_btn_close_click = false
  end
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, not_null(self._btn_again) and self._btn_again or self._btn_close)
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_mask, function()
    self:_on_btn_mask_click()
  end)
  if not_null(self._btn_again) then
    self:bind_callback(self._btn_again, function()
      self:_on_btn_again_click()
    end)
  end
  self:bind_callback(self._btn_close, function()
    self:_on_btn_close_click()
  end)
  self.binder:BindViewCallback(self._rect_raw, EventTriggerType.PointerDown, pack(self, M._on_pointer_down))
  self.binder:BindViewCallback(self._rect_raw, EventTriggerType.PointerUp, pack(self, M._on_pointer_up))
  self.binder:BindViewCallback(self._rect_raw, EventTriggerType.Drag, pack(self, M._on_drag))
end

function M:_on_btn_mask_click()
  if not self._is_change_time then
    return
  end
  self._cur_speed_cd = add_speed_cd
  if self._cur_speed ~= time_lime_play_add_speed then
    self._cur_speed = time_lime_play_add_speed
    CsCutsceneManagerUtil.SetSpeed(self._cur_speed)
  end
end

function M:_on_btn_again_click()
  if self._is_close then
    return
  end
  if self:_check_first_make_fishing_rod() then
    self._is_btn_close_click = true
    self:_close()
    return
  end
  self:_close()
  if UIManagerInstance:get_window_by_class(handbook_page_cls) == nil then
    EventCenter.Broadcast(EventID.LuaOpenToolTableView, nil)
  end
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self:_check_first_make_fishing_rod()
  self._is_btn_close_click = true
  self:_close()
  local handbook = UIManagerInstance:get_window_by_class(handbook_page_cls)
  if handbook ~= nil then
    handbook:close_page()
  end
end

function M:_on_pointer_down(evt)
  ModelPreviewManagerIns:on_pointer_down_on_model(evt)
end

function M:_on_drag(evt)
  ModelPreviewManagerIns:on_drag_model(evt)
end

function M:_on_pointer_up(evt)
  ModelPreviewManagerIns:on_pointer_up_on_model(evt)
end

function M:_refresh_ui()
  if self._item_id <= 0 then
    return
  end
  if not is_null(self._ui_state_quality) then
    local rank = item_module:get_item_quality_by_id(self._item_id) or 0
    self._ui_state_quality:SetState(math.min(rank, quality_state.Gold))
  end
  if not self._finish_sfx_played then
    self._finish_sfx_played = true
    AudioManagerIns:post_event(WType.event.Play_ui_menu_tooltable_finish_on)
  end
  Logger.Log("MakeItemFinishInfo-->> TimeLine播放完毕")
  self:_prewarm_bg_scene()
  if self._bg_scene_ready then
    self:_reveal_ui()
  end
  UIUtil.set_text(self._txt_num, UIUtil.get_text_by_id("multiplication_sign") .. tostring(item_module:get_cur_make_item_num()))
  UIUtil.set_text(self._txt_name, item_module:get_item_name_by_id(self._item_id))
  local recipe_cfg = recipe_module:get_recipe_cfg_by_item_id(self._item_id)
  local set_cfg = recipe_module:get_group_item_cfg_by_id(recipe_module:get_group_id_by_recipe_cfg(recipe_cfg))
  UIUtil.set_text(self._txt_group, set_cfg ~= nil and set_cfg.name or "")
end

function M:_check_first_make_fishing_rod()
  local is_has, save_value = CsMemoryManagerUtil.TryGetGlobalBoolValue(562949953421671)
  if not save_value then
    if self._item_id == 20003 then
      CsCoroutineManagerUtil.InvokeNextFrame(function()
        self:_show_first_make_fishing_rod_performance()
      end)
      CsMemoryManagerUtil.TrySetGlobalBoolValue(562949953421671, true)
      return true
    else
      return false
    end
  end
  return false
end

function M:_show_first_make_fishing_rod_performance()
  CsPerformanceManagerUtil.ShowPerformance(201902)
end

return M
