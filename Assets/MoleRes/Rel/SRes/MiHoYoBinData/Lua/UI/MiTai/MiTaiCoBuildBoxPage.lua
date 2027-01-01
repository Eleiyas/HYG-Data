local M = G.Class("MiTaiCoBuildBoxPage", G.UIWindow)
local base = G.UIWindow
local MiTaiUtil = require("UI/MiTai/MiTaiUtil")
local mitai_cobuild_submit_panel_class_name = "UI/MiTai/MiTaiCoBuildSubmitPanel"
local mitai_cobuild_record_panel_class_name = "UI/MiTai/MiTaiCoBuildRecordPanel"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/MiTai/MiTaiCoBuildBoxPage"
  self.config.type = EUIType.Page
end

function M:on_create()
  base.on_create(self)
  self._mitai_cobuild_submit_panel = self:add_panel(mitai_cobuild_submit_panel_class_name, self._trans_mitaicobuildsubmitpanel)
  self._mitai_cobuild_record_panel = self:add_panel(mitai_cobuild_record_panel_class_name, self._trans_record_panel)
  self._panels = {
    self._trans_pic_panel,
    self._trans_record_panel
  }
  self._anims = {
    enter = {
      [self._trans_record_panel] = "MitaiBuildBoxRecordEnterAnim"
    },
    exit = {
      [self._trans_record_panel] = "MitaiBuildBoxRecordExitAnim"
    }
  }
  self._is_tracking_current_order = false
  self:bind_callbacks()
end

function M:refresh_panels(order)
  self._mitai_cobuild_submit_panel:refresh_panel(order)
  self._mitai_cobuild_record_panel:refresh_panel(order)
  self:_refresh_track_button_state()
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaOnMiTaiOrderUpdateNotify, function()
    if self._order_id then
      self._order = CsMiTaiModuleUtil.GetOrderById(self._order_id)
    end
    if self._order then
      if self._order.CompletedOrder then
        self:close_self()
      else
        self:refresh_building_info()
        self:refresh_panels(self._order)
        self:show_pic_panel()
      end
    else
      self:_refresh_track_button_state()
    end
  end)
  self:add_evt_listener(EventID.LuaTrackingChange, function()
    if self._order then
      self:_refresh_track_button_state()
    end
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.Back, function()
    if self._current_panel == self._trans_record_panel then
      self:on_btn_record_back_clicked()
    else
      self:on_btn_close_clicked()
    end
  end)
end

function M:bind_callbacks()
  self:bind_callback(self._btn_close, pack(self, M.on_btn_close_clicked))
  self:bind_callback(self._btn_records, pack(self, M.on_btn_records_clicked))
  self:bind_callback(self._btn_record_back, pack(self, M.on_btn_record_back_clicked))
  self:bind_callback(self._btn_closearea, pack(self, M._on_btn_closearea_clicked))
  self:bind_callback(self._btn_track, pack(self, M.on_btn_track_clicked))
  self:bind_callback(self._btn_cancel_track, pack(self, M.on_btn_cancel_track_clicked))
end

function M:on_enable()
  base.on_enable(self)
  local extra_data = self:get_extra_data()
  if extra_data then
    self._order_id = extra_data
    if self._order_id then
      self._order = CsMiTaiModuleUtil.GetOrderById(self._order_id)
    end
  end
  if not self._order then
    self:_refresh_track_button_state()
    return
  end
  self._current_panel = nil
  self._is_closing = false
  UIUtil.set_active(self._trans_record_panel, false)
  UIUtil.set_active(self._trans_pic_panel, false)
  UIUtil.set_active(self._btn_closearea, false)
  self:refresh_building_info()
  self:refresh_panels(self._order)
  self:show_pic_panel()
end

function M:on_btn_close_clicked()
  self:close_self()
end

function M:close_self()
  if self._is_closing then
    return
  end
  self._is_closing = true
  EventCenter.Broadcast(EventID.Performance.OnMiTaiContributionBoxPageEnd, 0)
  base.close_self(self)
end

function M:on_btn_records_clicked()
  if self._current_panel == self._trans_pic_panel then
    self:show_record_panel()
  else
    self:show_pic_panel()
  end
end

function M:on_btn_record_back_clicked()
  self:switch_panel_with_anim(self._trans_pic_panel)
end

function M:_on_btn_closearea_clicked()
  UIUtil.set_active(self._btn_closearea, false)
end

function M:refresh_building_info()
  if self._order then
    local house_cfg = ExcelDataUtil.get_value(typeof(BHouseServerCfg), self._order.Id)
    if house_cfg then
      UIUtil.set_text(self._txt_building_name, house_cfg.name)
      local color_icon_path
      local color_table = ExcelDataUtil.get_table(typeof(BHouseColorCfg)) or {}
      if color_table then
        local colors = color_table[self._order.Id]
        if colors then
          local color_cfgs = list_to_table(colors)
          local selected_color_id = self._order.ColorId or 0
          if 0 < selected_color_id then
            for _, color in ipairs(color_cfgs) do
              if color.colorid == selected_color_id then
                color_icon_path = color.iconpath
                break
              end
            end
          end
        end
      end
      if string.is_valid(color_icon_path) then
        UIUtil.set_image(self._img_icon_building, color_icon_path, self:get_load_proxy())
      else
        MiTaiUtil.set_house_icon(self._img_icon_building, house_cfg, self:get_load_proxy())
      end
      MiTaiUtil.set_npc_icon(self._img_icon_npc, self._trans_npc_icon, self._order, self:get_load_proxy())
    end
  end
end

function M:set_panel_active(panel)
  for _, p in ipairs(self._panels) do
    p:set_active(p == panel)
  end
end

function M:show_pic_panel()
  self:switch_panel_with_anim(self._trans_pic_panel)
end

function M:show_record_panel()
  self:switch_panel_with_anim(self._trans_record_panel)
end

function M:switch_panel_with_anim(panel)
  if self._current_panel then
    self:play_panel_exit_anim(self._current_panel, function()
      self:play_panel_enter_anim(panel)
    end)
  else
    self:play_panel_enter_anim(panel)
  end
end

function M:play_panel_enter_anim(panel)
  UIUtil.set_active(panel, true)
  if not panel then
    return
  end
  self._current_panel = panel
  local anim = self._anims.enter[panel]
  if not anim then
    return
  end
  self.binder:PlayAnimation(anim, function()
  end)
end

function M:play_panel_exit_anim(panel, callback)
  if not panel then
    if callback then
      UIUtil.set_active(panel, false)
      callback()
    end
    return
  end
  local anim = self._anims.exit[panel]
  if not anim then
    if callback then
      UIUtil.set_active(panel, false)
      callback()
    end
    return
  end
  self.binder:PlayAnimation(anim, function()
    UIUtil.set_active(panel, false)
    if callback then
      UIUtil.set_active(panel, false)
      callback()
    end
  end)
end

function M:_refresh_track_button_state()
  if not self._btn_track or not self._state_track then
    return
  end
  if not self._order or not self._order.DepositingOrder then
    self._state_track:SetState(0)
    UIUtil.set_active(self._trans_btn, false)
    self._is_tracking_current_order = false
    return
  end
  local has_materials = CsMiTaiModuleUtil.HasMaterialsToTrack(self._order)
  if not has_materials then
    self._state_track:SetState(0)
    UIUtil.set_active(self._trans_btn, false)
    self._is_tracking_current_order = false
    if tracking_module:is_tracking_by_track_type(tracking_module.track_type.feature, tracking_module.data_source_type.mitaicobuild, self._order.Id) then
      tracking_module:set_tracking_by_track_type(tracking_module.track_type.feature, tracking_module.data_source_type.mitaicobuild, self._order.Id, false, false)
    end
    return
  end
  UIUtil.set_active(self._trans_btn, true)
  local is_tracking = tracking_module:is_tracking_by_track_type(tracking_module.track_type.feature, tracking_module.data_source_type.mitaicobuild, self._order.Id)
  self._is_tracking_current_order = is_tracking
  self._state_track:SetState(is_tracking and 1 or 0)
end

function M:on_btn_track_clicked()
  tracking_module:set_tracking_by_track_type(tracking_module.track_type.feature, tracking_module.data_source_type.mitaicobuild, self._order.Id, true, false)
  tracking_module:set_cur_track_type(tracking_module.track_type.feature)
end

function M:on_btn_cancel_track_clicked()
  tracking_module:set_tracking_by_track_type(tracking_module.track_type.feature, tracking_module.data_source_type.mitaicobuild, self._order.Id, false, false)
end

return M
