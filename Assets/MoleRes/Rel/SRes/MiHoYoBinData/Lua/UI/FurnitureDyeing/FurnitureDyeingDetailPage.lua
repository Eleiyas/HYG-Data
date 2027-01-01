local M = G.Class("FurnitureDyeingDetailPage", G.UIWindow)
local base = G.UIWindow
local coin_item_view_cls = common_ui_module.common_coin_item_view_cls
local color_panel_class_name = "UI/FurnitureDyeing/FurnitureDyeingColorPanel"
local ramp_lerp_duration = 1

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/FurnitureDyeing/FurnitureDyeingDetailPanel"
  self.config.type = EUIType.Page
  self.config.scene_prefab_path = "Scene/Map/4_UI/SceneMap_UI_FurnitureDyeing"
  self._cur_cam_state = "FurnitureDyeingPage"
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self._color_panel = self:add_panel(color_panel_class_name, self._trans_color_panel)
  self._coin_view = self:add_panel(coin_item_view_cls, self._obj_coin_item)
  self._time_to_anim_data = {
    [furniture_dyeing_module.daily_time.morning] = {
      ramp_from_value = 0,
      ramp_to_value = 0.333,
      anim_trigger = "trans_1"
    },
    [furniture_dyeing_module.daily_time.afternoon] = {
      ramp_from_value = 0.333,
      ramp_to_value = 0.667,
      anim_trigger = "trans_2"
    },
    [furniture_dyeing_module.daily_time.night] = {
      ramp_from_value = 0.667,
      ramp_to_value = 1,
      anim_trigger = "trans_3"
    }
  }
end

function M:on_enable()
  base.on_enable(self)
  self._is_dyeing = false
  self:_refresh_scene_root()
  self._item_id = self._extra_data.config_id
  self._orig_guid = self._extra_data.guid
  self._preview_ready = false
  self._preview_guid = furniture_dyeing_module:create_preview_model(self._item_id, function(_)
    self._preview_ready = true
    ModelPreviewManagerIns:show_entity_by_guid(self._rect_raw, self._preview_guid, self._item_id, nil, false)
    furniture_dyeing_module:reset_preview_model_color(self._orig_guid)
  end)
  self:_refresh_data()
  self:_refresh_ui()
  self:change_time(self._cur_time)
  CsGameplayUtilitiesCameraUtil.PushStateAndSetTargetByTransform(self._cur_cam_state, self._follow_target, self._look_target)
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if not self._is_ramp_lerping then
    return
  end
  local lerp_time = self._ramp_lerp_time / ramp_lerp_duration
  local ramp_value = self:_lerp(self._ramp_from_value, self._ramp_to_value, lerp_time)
  CsDyeingModuleUtil.SetFurnitureDyeingBackgroundRamp(ramp_value)
  self._ramp_lerp_time = self._ramp_lerp_time + deltaTime
  if self._ramp_lerp_time >= ramp_lerp_duration then
    self:_reset_ramp_lerp()
  end
end

function M:change_time(to_time)
  local trigger_name = ""
  if to_time ~= self._cur_time then
    self._is_ramp_lerping = true
    self._ramp_from_value = self._time_to_anim_data[self._cur_time].ramp_from_value
    self._ramp_to_value = self._time_to_anim_data[self._cur_time].ramp_to_value
    self._ramp_lerp_time = 0
    trigger_name = self._time_to_anim_data[self._cur_time].anim_trigger
  else
    if to_time == furniture_dyeing_module.daily_time.morning then
      trigger_name = "day"
    elseif to_time == furniture_dyeing_module.daily_time.afternoon then
      trigger_name = "afternoon"
    elseif to_time == furniture_dyeing_module.daily_time.night then
      trigger_name = "night"
    end
    CsDyeingModuleUtil.SetFurnitureDyeingBackgroundRamp(self._time_to_anim_data[self._cur_time].ramp_from_value)
  end
  if string.is_valid(trigger_name) then
    self._animator_time:SetTrigger(trigger_name)
  end
  CsDyeingModuleUtil.ChangeFurnitureDyeingTime(to_time)
  self._cur_time = to_time
end

function M:_refresh_data()
  local dyeing_price_cfg = furniture_dyeing_module:get_dyeing_price_cfg(self._item_id)
  self._coin_id = dyeing_price_cfg.dyeconsumptionid
  self._cur_time = furniture_dyeing_module.daily_time.morning
  if self._coin_view then
    self._coin_view:set_data({
      coin_id = self._coin_id,
      auto_update = true,
      extra_events = {
        EventID.LuaChangePacket
      },
      on_coin_click = function(coin_id, _)
        item_module:open_item_info_dialog(coin_id, back_bag_module:get_coin_or_item_num(coin_id))
      end
    })
  end
  self:_reset_ramp_lerp()
end

function M:_refresh_ui()
  self._color_panel:refresh(self._orig_guid, self._item_id)
  local item_name = item_module:get_item_name_by_id(self._item_id)
  UIUtil.set_text(self._txt_furniture_name, item_name)
end

function M:on_disable()
  CsDyeingModuleUtil.SetFurnitureDyeingBackgroundRamp(0)
  CsDyeingModuleUtil.ChangeFurnitureDyeingTime(furniture_dyeing_module.daily_time.morning)
  base.on_disable(self)
  CsGameplayUtilitiesCameraUtil.PopState(self._cur_cam_state)
  CsDyeingModuleUtil.ClearFurnitureDyeingEnvCache()
end

function M:_destroy_preview_model()
  if self._preview_ready then
    ModelPreviewManagerIns:hide()
    furniture_dyeing_module:destroy_preview_model(true)
  else
    furniture_dyeing_module:destroy_preview_model(false)
  end
  self._preview_ready = false
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_refresh_scene_root()
  CsDyeingModuleUtil.InitFurnitureDyeingEnv(self.ui_scene_obj.transform)
  self._follow_target = UIUtil.find_trans(self.ui_scene_obj, "Art/FollowTarget")
  self._look_target = UIUtil.find_trans(self.ui_scene_obj, "Art/LookTarget")
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close))
  self:bind_callback(self._btn_time, pack(self, M._on_btn_time))
  self:bind_callback(self._btn_save_dyeing, pack(self, M._on_btn_save_dyeing))
  self:bind_callback(self._btn_disable_save_dyeing, pack(self, M._on_btn_save_dyeing))
  self.binder:BindViewCallback(self._trans_model_area, EventTriggerType.PointerDown, pack(self, M._on_pointer_down))
  self.binder:BindViewCallback(self._trans_model_area, EventTriggerType.PointerUp, pack(self, M._on_pointer_up))
  self.binder:BindViewCallback(self._trans_model_area, EventTriggerType.Drag, pack(self, M._on_drag))
end

function M:_on_btn_time()
  if self._cur_time == furniture_dyeing_module.daily_time.morning then
    self:change_time(furniture_dyeing_module.daily_time.afternoon)
  elseif self._cur_time == furniture_dyeing_module.daily_time.afternoon then
    self:change_time(furniture_dyeing_module.daily_time.night)
  elseif self._cur_time == furniture_dyeing_module.daily_time.night then
    self:change_time(furniture_dyeing_module.daily_time.morning)
  end
end

function M:_on_btn_close()
  if self._is_dyeing then
    return
  end
  local has_dyed = self._color_panel:has_dyed()
  if not has_dyed then
    self:_close()
    return
  end
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id("Dyeing_Furniture_UI_13"), UIUtil.get_text_by_id("Dyeing_Furniture_UI_15"), UIUtil.get_text_by_id("Dyeing_Furniture_UI_14"), nil)
  popup:set_callbacks(function()
    self:_close()
  end)
  popup:show()
end

function M:_close()
  self:_destroy_preview_model()
  self:close_self()
  back_bag_module:open_packet_page({
    back_bag_module.bag_show_type.furniture_dyeing,
    back_bag_module.bag_main_type.normal
  })
end

function M:_on_btn_save_dyeing()
  if self._is_dyeing then
    return
  end
  if not self._color_panel:has_dyed() then
    UIUtil.show_tips_by_text_id("Dyeing_Furniture_Tips_1")
    return
  end
  if not self:_check_consume_num() then
    UIUtil.show_tips_by_text_id("Dyeing_Furniture_Tips_2")
    return
  end
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id("Dyeing_Furniture_UI_10", tostring(self._color_panel:get_cur_consume_coin())), UIUtil.get_text_by_id("Dyeing_Furniture_UI_12"), UIUtil.get_text_by_id("Dyeing_Furniture_UI_11"), UIUtil.get_text_by_id("Dyeing_Furniture_UI_09"))
  popup:set_callbacks(function()
    self:_dyeing()
  end)
  popup:show()
end

function M:_dyeing()
  self._is_dyeing = true
  local cur_color_ids = self._color_panel:get_cur_color_ids()
  local item_id = self._item_id
  furniture_dyeing_module:set_delay_apply_data(self._orig_guid, cur_color_ids)
  furniture_dyeing_module:apply_dyeing()
  local entity_guid = CsUIUtil.TryCreateFurnitureDyeingEntityByConfigId(item_id)
  self:_destroy_preview_model()
  BGSceneManagerIns:hide()
  BGSceneManagerIns:preload_scene()
  local cover_color = Color.black
  
  local function on_cs_play()
    CsBlackScreenManagerUtil.CloseBlackScreen()
  end
  
  local function dyeing_action()
    BGSceneManagerIns:show()
    self:close_self()
    CsUIUtil.DyeFurnitureEntityByGuid(entity_guid, cur_color_ids)
    UIManagerInstance:open("UI/FurnitureDyeing/FurnitureDyeingFinishPage", {item_id = item_id, guid = entity_guid})
  end
  
  cover_color.a = 1
  CsBlackScreenManagerUtil.ShowBlackScreen(0, cover_color)
  CsUIUtil.ShowToolTableCutscene(dyeing_action, true, on_cs_play)
end

function M:_check_consume_num()
  local coin_num = back_bag_module:get_coin_or_item_num(self._coin_id)
  local consume_num = self._color_panel:get_cur_consume_coin()
  if 0 < consume_num and coin_num < consume_num then
    return false
  end
  return true
end

function M:_on_pointer_down(evt)
  ModelPreviewManagerIns:on_pointer_down_on_model(evt)
end

function M:_on_pointer_up(evt)
  ModelPreviewManagerIns:on_pointer_up_on_model(evt)
end

function M:_on_drag(evt)
  ModelPreviewManagerIns:on_drag_model(evt)
end

function M:_reset_ramp_lerp()
  self._is_ramp_lerping = false
  self._ramp_lerp_time = 0
  self._ramp_to_value = 0
  self._ramp_from_value = 0
end

function M:_lerp(a, b, t)
  return a + (b - a) * t
end

return M
