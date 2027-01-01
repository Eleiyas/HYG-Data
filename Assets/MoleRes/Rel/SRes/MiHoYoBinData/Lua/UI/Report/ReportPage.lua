local M = G.Class("ReportPage", G.UIWindow)
local base = G.UIWindow

local function _sort_report_cfgs_by_display_order(list, display_order)
  if display_order == nil then
    return list
  end
  local order_index = {}
  for i, id in ipairs(display_order) do
    order_index[id] = i
  end
  local sorted = {}
  for _, item in ipairs(list) do
    table.insert(sorted, item)
  end
  table.sort(sorted, function(a, b)
    local ia = order_index[a.id]
    local ib = order_index[b.id]
    if ia ~= nil and ib ~= nil then
      return ia < ib
    elseif ia ~= nil then
      return true
    elseif ib ~= nil then
      return false
    else
      return a.id < b.id
    end
  end)
  return sorted
end

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Report/ReportPage"
  self.config.type = EUIType.Dialog
  self._toggle_group = {}
  self._screenshot_cd_time = 0
  self._screenshot_loaded = false
  self._screenshot_sprite = nil
end

function M:on_create()
  base.on_create(self)
  self:bind_callbacks()
  self:_prepare_toggle_panel_data()
  self:_init_ui()
end

function M:on_enable()
  base.on_enable(self)
  self._target = self._extra_data.target
  self._screenshot_loaded = false
  self._screenshot_cd_time = 0
  self._tog_screenshot.isOn = false
  UIUtil.set_active(self._trans_screenshot_node, false)
  for _, data in pairs(self._toggle_panel_data) do
    for _, panel in pairs(data.loaded_panel) do
      panel:reset_toggle()
    end
  end
  self._input_field.text = ""
  local config = report_module.report_target_config[self._target]
  if config == nil then
    return
  end
  if config.report_type ~= nil then
    if 0 < config.report_type then
      report_module:set_report_type(config.report_type)
    end
    self._state_change_group:SetState(2)
    local reason_title = self._toggle_panel_data[report_module.reason_group].title
    UIUtil.set_text(self._txt_report_title, reason_title)
  else
    self._state_change_group:SetState(0)
    local type_title = self._toggle_panel_data[report_module.type_group].title
    UIUtil.set_text(self._txt_report_title, type_title)
    local name = self._extra_data.player_name
    if name ~= nil then
      UIUtil.set_text(self._txt_target_name, name)
      UIUtil.set_text(self._txt_target_name_2, name)
    end
  end
  self:_refresh_screenshot_visibility()
  self._btn_next_step.interactable = false
  self._btn_confirm_report.interactable = false
end

function M:_prepare_toggle_panel_data()
  self._toggle_panel_data = {
    [report_module.type_group] = {
      loaded_panel = {},
      parent_trans = self._trans_report_type_root,
      go_toggle = self._obj_report_type_toggle,
      class_name = "UI/Report/ReportTogglePanel",
      title = report_module:get_report_group_cfg(report_module.type_group).grouptext
    },
    [report_module.reason_group] = {
      loaded_panel = {},
      parent_trans = self._trans_report_reason_root,
      go_toggle = self._obj_report_reason_toggle,
      class_name = "UI/Report/ReportTogglePanel",
      title = report_module:get_report_group_cfg(report_module.reason_group).grouptext
    }
  }
end

function M:_init_ui()
  local cfgs = report_module:get_all_report_cfgs()
  for group_id, report_group_cfg in ipairs(cfgs) do
    local toggle_data = self._toggle_panel_data[group_id]
    if toggle_data ~= nil then
      local report_cfgs = dic_to_list_table(report_group_cfg)
      if group_id == report_module.type_group then
        report_cfgs = _sort_report_cfgs_by_display_order(report_cfgs, report_module.type_display_order)
      end
      for _, report_cfg in ipairs(report_cfgs) do
        local report_id = report_cfg.id
        if report_cfg.show == 1 then
          do
            local go = UIUtil.load_prefab_set_parent(toggle_data.go_toggle, toggle_data.parent_trans)
            local panel = self:add_panel(toggle_data.class_name, go, {
              group_id = group_id,
              report_id = report_id,
              report_data = report_cfg
            })
            panel:refresh_view()
            self:bind_callback(panel:get_toggle(), function(is_on)
              if is_on then
                if group_id == report_module.type_group then
                  report_module:set_report_type(report_id)
                  self._btn_next_step.interactable = true
                elseif group_id == report_module.reason_group then
                  report_module:set_report_reason(report_id)
                  self._btn_confirm_report.interactable = true
                end
              end
            end)
            toggle_data.loaded_panel[report_id] = panel
          end
        end
      end
    end
  end
end

function M:on_disable()
  base.on_disable(self)
  self:_clear_screenshot_sprite()
  report_module:destroy_snapshot()
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_on_btn_close_click()
  report_module:destroy_snapshot()
  self:close_self()
end

function M:_on_btn_next_step_click()
  local config = report_module.report_target_config[self._target]
  if config and config.report_type == nil then
    self._state_change_group:SetState(1)
    local reason_title = self._toggle_panel_data[report_module.reason_group].title
    UIUtil.set_text(self._txt_report_title, reason_title)
    self:_refresh_screenshot_visibility()
    self._tog_screenshot.isOn = false
  end
end

function M:_on_btn_last_step_click()
  local config = report_module.report_target_config[self._target]
  if config and config.report_type == nil then
    local reason_panels = self._toggle_panel_data[report_module.reason_group].loaded_panel
    for _, panel in pairs(reason_panels) do
      panel:reset_toggle()
    end
    self._state_change_group:SetState(0)
    self._input_field.text = ""
    report_module:set_report_text("")
    self._btn_confirm_report.interactable = false
    report_module:set_snapshot_enabled(false)
    self:_refresh_screenshot_visibility()
    local type_title = self._toggle_panel_data[report_module.type_group].title
    UIUtil.set_text(self._txt_report_title, type_title)
  end
end

function M:_on_btn_confirm_report_click()
  self._btn_confirm_report.interactable = false
  local send = report_module:resolve_send(self._target)
  if send then
    send()
  end
  self:_on_btn_close_click()
end

function M:bind_callbacks()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  self:bind_callback(self._btn_return, pack(self, M._on_btn_close_click))
  self:bind_callback(self._btn_next_step, pack(self, M._on_btn_next_step_click))
  self:bind_callback(self._btn_last_step, pack(self, M._on_btn_last_step_click))
  self:bind_callback(self._btn_confirm_report, pack(self, M._on_btn_confirm_report_click))
  self:bind_callback(self._input_field, function(text)
    report_module:set_report_text(text or "")
  end)
  self:bind_callback(self._tog_screenshot, function(is_on)
    self:_on_screenshot_toggle_changed(is_on)
  end)
  self:bind_callback(self._btn_view_screenshot, pack(self, M._on_btn_view_screenshot_click))
end

function M:_refresh_screenshot_visibility()
  local type_id = report_module:get_report_type() or 0
  local show = report_module:is_screenshot_supported(type_id)
  if self._state_group_message then
    self._state_group_message:SetState(show and 0 or 1)
  end
  if not show then
    self._tog_screenshot.isOn = false
    self._screenshot_loaded = false
  end
end

function M:_on_screenshot_toggle_changed(is_on)
  report_module:set_snapshot_enabled(is_on)
  UIUtil.set_active(self._trans_screenshot_node, is_on)
  if is_on then
    self:_try_capture_or_reuse()
  end
end

function M:_try_capture_or_reuse()
  local now = tonumber(LogicTime.UtcTimeSeconds) or os.time()
  local has_old = CsReportModuleUtil.GetLastSnapshotTexture() ~= nil
  local cd_passed = self._screenshot_cd_time <= 0 or now - self._screenshot_cd_time >= report_module.screenshot_cd
  self:_update_screenshot_display()
  if has_old and not cd_passed then
    self._screenshot_loaded = true
    self:_show_screenshot_loading(false)
    return
  end
  self:_show_screenshot_loading(true)
  self._screenshot_loaded = false
  self._screenshot_cd_time = now
  local report_uid = self._extra_data.target_uid or 0
  CsReportModuleUtil.CaptureSnapshot(report_uid, function(success)
    if not self.is_active then
      return
    end
    if success then
      self._screenshot_loaded = true
      self:_show_screenshot_loading(false)
      self:_update_screenshot_display()
    else
      self:_show_screenshot_loading(false)
    end
  end)
end

function M:_show_screenshot_loading(is_loading)
  report_module:set_snapshot_loading(is_loading)
  self._btn_view_screenshot.interactable = not is_loading
  self._canvas_screenshot_node.alpha = is_loading and 0.5 or 1
end

function M:_update_screenshot_display()
  if self._screenshot_loaded then
    local tex = CsReportModuleUtil.GetLastSnapshotTexture()
    if not_null(tex) then
      self:_clear_screenshot_sprite()
      local sprite = CS.UnityEngine.Sprite.Create(tex, CS.UnityEngine.Rect(0, 0, tex.width, tex.height), Vector2(0.5, 0.5))
      if not_null(sprite) then
        self._screenshot_sprite = sprite
        self._img_screenshot.sprite = sprite
      end
    end
  end
end

function M:_clear_screenshot_sprite()
  if not_null(self._screenshot_sprite) then
    CS.UnityEngine.Object.Destroy(self._screenshot_sprite)
    self._screenshot_sprite = nil
  end
end

function M:_on_btn_view_screenshot_click()
  if not self._screenshot_loaded then
    return
  end
  if report_module:is_snapshot_loading() then
    return
  end
  common_ui_module:show_photo_view({
    texture = CsReportModuleUtil.GetLastSnapshotTexture()
  })
end

return M
