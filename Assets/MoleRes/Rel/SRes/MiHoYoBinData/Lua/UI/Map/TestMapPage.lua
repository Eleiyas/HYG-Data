local M = G.Class("TestMapPage", G.UIWindow)
local base = G.UIWindow
local map_panel_class_name = "UI/Map/TestMapPanel"
local map_task_track_panel_class_name = "UI/Map/MapTaskTrackPanel"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Map/TestMapPage"
  self.config.type = EUIType.Page
  self.config.input_lock_type = input_lock_type.lock_all
  self.config.player_ctrl_cfg = {
    ctrl_cfg = {
      move = false,
      camera = true,
      ability = false,
      right_ctrl = true
    }
  }
end

function M:check_3c_validate()
  return true
end

function M:on_create()
  base.on_create(self)
  self._map_panel = self:add_panel(map_panel_class_name, self._trans_map_panel)
  self._map_task_track_panel = self:add_panel(map_task_track_panel_class_name, self._trans_task_track_panel)
  self:bind_callbacks()
end

function M:on_enable()
  base.on_enable(self)
  self:_set_road_name()
  local extra_data = self:get_extra_data() or {}
  local select_guid = 0
  if extra_data.select_guid and 0 < extra_data.select_guid then
    select_guid = extra_data.select_guid
  end
  self._map_panel:set_extra_data({
    select_guid = select_guid,
    map_mode = extra_data.map_mode
  })
  self._toggle_enable_load.isOn = false
end

function M:_set_road_name()
  local main_land_name = CsGuideBoardLuaBridgeUtil.HostMainlandName
  if string.is_valid(main_land_name) then
    UIUtil.set_active(self._trans_title, true)
    UIUtil.set_text(self._txt_title, main_land_name)
  else
    UIUtil.set_active(self._trans_title, false)
  end
end

function M:on_close()
  base.on_close(self)
  if not CsMap3DManagerUtil.IsMapOpen then
    return
  end
  CsMap3DManagerUtil.OnMapUIClosed()
end

function M:_on_btn_return_click()
  self:close_self()
end

function M:_on_toggle_enable_load_click(is_on)
  if is_on then
    CsMap3DManagerUtil.ShowAllLoadBlocks()
  else
    CsMap3DManagerUtil.HideAllLoadBlocks()
  end
end

function M:close_self()
  if self._is_closing then
    return
  end
  if CsBlackScreenManagerUtil.IsShowing() then
    base.close_self(self)
    CsMap3DManagerUtil.OnMapUIClosed()
    EventCenter.Broadcast(EventID.Performance.OnMapClose, 1)
    return
  end
  self._is_closing = true
  CsBlackScreenManagerUtil.ShowBlackScreen(0.15, Color.black, function()
    self._is_closing = false
    base.close_self(self)
    CsMap3DManagerUtil.OnMapUIClosed()
    EventCenter.Broadcast(EventID.Performance.OnMapClose, 1)
    CsCoroutineManagerUtil.InvokeAfterFrames(5, function()
      CsBlackScreenManagerUtil.HideBlackScreen(0.15)
    end)
  end)
end

function M:clear_on_relogin()
  base.clear_on_relogin(self)
  CsMap3DManagerUtil.OnMapUIClosed()
  EventCenter.Broadcast(EventID.Performance.OnMapClose, 1)
end

function M:on_destroy()
  if self.is_active then
    CsMap3DManagerUtil.OnMapUIClosed()
    EventCenter.Broadcast(EventID.Performance.OnMapClose, 1)
  end
  CsAssetConfigManagerUtil.UnloadConfig("ScriptData/MapIconsConfig.asset")
  base.on_destroy(self)
end

function M:handle_back(action)
  action:handle()
  self:_on_btn_return_click()
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Map, self._btn_close)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:bind_callbacks()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_return_click))
  self:bind_callback(self._toggle_enable_load, pack(self, self._on_toggle_enable_load_click))
end

return M
