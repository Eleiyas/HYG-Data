local M = G.Class("GMPropertyPage", G.UIWindow)
local base = G.UIWindow
local property_item_cls = "UI/GMPage/GMPropertyItem"
local show_type = {
  slider = 1,
  input_field = 2,
  dropdown = 3,
  toggle = 4
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/GM/GMPropertyPage"
  self.config.type = EUIType.Top
  self.config.handle_input = true
  self._toggle_properties = {}
  self._slider_properties = {}
  self._input_properties = {}
  self._dropdown_properties = {}
end

function M:on_create()
  base.on_create(self)
  self:bind_callback(self._close_btn, pack(self, M.close_self))
  self:bind_callback(self._background_btn, pack(self, M.close_self))
  self._player_id_input = self:_add_input_property("账号Id(非sdk账号)", "新建账号", function(val)
    local num = CsLocalSaveDataUtil.GetInt(LocalSaveID.PlayerID)
    if num then
      CsLocalSaveDataUtil.SetInt(LocalSaveID.MutilPlayerID2, num)
      num = num + math.random(1, 50)
      CsLocalSaveDataUtil.SetInt(LocalSaveID.PlayerID, num)
      self._player_id_input:set_input_field(tostring(num))
    end
  end, function(input_field)
    input_field:set_input_field(CsLocalSaveDataUtil.GetInt(LocalSaveID.PlayerID))
  end)
  self:_add_slider_property("时间流逝速度", 1, 1000, function(val)
    DayTimeUtil.Instance:SetSpeed(val)
  end, function(slider)
    slider:set_slider(1)
  end)
  self:_add_toggle_property("打印点击到的物体", function(val)
    CsGameManagerUtil.LogTouchedUI = val
  end, function(toggle)
    toggle:set_toggle(CsGameManagerUtil.LogTouchedUI)
  end)
  self:_add_toggle_property("跳过教程", function(val)
    CsGameManagerUtil.skipTutorial = val
    CsLocalSaveDataUtil.SetBool(LocalSaveID.skipTutorial, val)
  end, function(toggle)
    toggle:set_toggle(CsGameManagerUtil.skipTutorial)
  end)
  self:_add_toggle_property("跳过教程全局完成条件", function(val)
    CsTutorialManagerUtil.skipGlobalFinishCondition = val
    CsLocalSaveDataUtil.SetBool(LocalSaveID.SkipTutorialGlobalFinishCondition, val)
  end, function(toggle)
    toggle:set_toggle(CsTutorialManagerUtil.skipGlobalFinishCondition)
  end)
  self:_add_toggle_property("没有图文教程的计时", function(val)
    CsGameManagerUtil.noGraphicTutorialTime = val
    CsLocalSaveDataUtil.SetBool(LocalSaveID.noGraphicTutorialTime, val)
  end, function(toggle)
    toggle:set_toggle(CsGameManagerUtil.noGraphicTutorialTime)
  end)
  self:_add_toggle_property("UI状态机Debug Log", function(val)
    Config.enable_ui_state_log = val
  end, function(toggle)
    toggle:set_toggle(Config.enable_ui_state_log)
  end)
  self:_add_toggle_property("玩家控制器相机旋转链路Log", function(val)
    Config.enable_player_ctrl_log = val
  end, function(toggle)
    toggle:set_toggle(Config.enable_player_ctrl_log)
  end)
  self:_add_toggle_property("TryRotateCamera C#侧Log", function(val)
    CsGameplayUtilitiesCameraUtil.SetEnableTryRotateCameraLog(val)
  end, function(toggle)
    toggle:set_toggle(CsGameplayUtilitiesCameraUtil.GetEnableTryRotateCameraLog())
  end)
  self:_add_toggle_property("同帧多键冲突Log", function(val)
    Config.enable_input_conflict_log = val
  end, function(toggle)
    toggle:set_toggle(Config.enable_input_conflict_log)
  end)
  self:_add_toggle_property("SDK登录", function(val)
    CsGameManagerUtil.useSDKLogin = val
    CsLocalSaveDataUtil.SetBool(LocalSaveID.UseSDKLogin, val)
  end, function(toggle)
    toggle:set_toggle(CsGameManagerUtil.useSDKLogin)
  end)
  self.dispatch_list = {
    [0] = {
      type = DispatchType.CNDebug,
      title = "国内测试"
    },
    [1] = {
      type = DispatchType.CNRelease,
      title = "国内正式"
    },
    [2] = {
      type = DispatchType.OSDebug,
      title = "海外测试"
    },
    [3] = {
      type = DispatchType.OSRelease,
      title = "海外正式"
    }
  }
  self:_add_dropdown_property("Dispatch配置选择", function(index)
    CsGameManagerUtil.dispatchType = self.dispatch_list[index].type
    CsLocalSaveDataUtil.SetInt(LocalSaveID.dispatchType, CsGameManagerUtil.dispatchType)
  end, function(dropdown)
    dropdown:clear_drop_item()
    local cur_select = 0
    for i = 0, 3 do
      local data = self.dispatch_list[i]
      dropdown:add_drop_item(data.title)
      if data.type == CsGameManagerUtil.dispatchType then
        cur_select = i
      end
    end
    dropdown:set_drop_val(cur_select)
  end)
  self.all_languages = {}
  local all_languages = LocManagerIns:get_all_lan_config()
  if all_languages then
    for i, val in pairs(all_languages) do
      table.insert(self.all_languages, {
        type = val.type,
        title = val.languageName
      })
    end
  end
  self:_add_dropdown_property("语言", function(index)
    local language = self.all_languages[index + 1].type
    LocManagerIns:change_language(language)
  end, function(dropdown)
    dropdown:clear_drop_item()
    local current = LocManagerIns:get_cur_lan_type()
    local cur_select = 1
    for i, data in ipairs(self.all_languages) do
      dropdown:add_drop_item(data.title)
      if data.type == current then
        cur_select = i
      end
    end
    dropdown:set_drop_val(cur_select - 1)
  end)
  self:_add_toggle_property("根据输入设备切换布局", function(val)
    CsGameManagerUtil.autoChangeLayout = val
    CsLocalSaveDataUtil.SetBool(LocalSaveID.autoChangeLayout, val)
  end, function(toggle)
    toggle:set_toggle(CsGameManagerUtil.autoChangeLayout)
  end)
  self:_add_toggle_property("切换操控设备时，只切换操作UI", function(val)
    CsGameManagerUtil.changeControllerWithoutLayout = val
    CsLocalSaveDataUtil.SetBool(LocalSaveID.changeControllerWithoutLayout, val)
  end, function(toggle)
    toggle:set_toggle(CsGameManagerUtil.changeControllerWithoutLayout)
  end)
  self:_add_toggle_property("AssetBundleDebug", function(val)
    ResourcesUtil.assetBundleDebug = val
    CsLocalSaveDataUtil.SetBool(LocalSaveID.assetBundleDebug, val)
  end, function(toggle)
    toggle:set_toggle(ResourcesUtil.assetBundleDebug)
  end)
  self.ctrl_mode = {
    [0] = {
      type = ActionType.ControlModeType.KeyboardWithMouse,
      title = "键鼠操控"
    },
    [1] = {
      type = ActionType.ControlModeType.TouchScreen,
      title = "触摸操控"
    },
    [2] = {
      type = ActionType.ControlModeType.Joypad,
      title = "手柄"
    }
  }
  self:_add_dropdown_property("操控模式选择", function(index)
    local ctrl_mode = self.ctrl_mode[index].type
    local cur_ctrl_mode = CsInputManagerUtil.GetControlModeType()
    if cur_ctrl_mode == ctrl_mode then
      return
    end
    InputManagerIns:change_mode_type_by_gm(ctrl_mode)
    CsGameManagerUtil.autoChangeLayout = false
    CsLocalSaveDataUtil.SetBool(LocalSaveID.autoChangeLayout, false)
  end, function(dropdown)
    dropdown:clear_drop_item()
    local cur_ctrl_mode = CsInputManagerUtil.GetControlModeType()
    local cur_select = 0
    for i = 0, 2 do
      local data = self.ctrl_mode[i]
      dropdown:add_drop_item(data.title)
      if data.type == cur_ctrl_mode then
        cur_select = i
      end
    end
    dropdown:set_drop_val(cur_select)
  end)
  self:_add_toggle_property("开启lua delegate追踪", function(val)
    CsLocalSaveDataUtil.SetBool(LocalSaveID.LuaDisposeDebug, val)
  end, function(toggle)
    toggle:set_toggle(CsLocalSaveDataUtil.GetBool(LocalSaveID.LuaDisposeDebug))
  end)
  self:_add_toggle_property("是否自动隐藏gm", function(val)
    CsGameManagerUtil.autoHideGm = val
    CsLocalSaveDataUtil.SetBool(LocalSaveID.autoHideGm, val)
  end, function(toggle)
    toggle:set_toggle(CsGameManagerUtil.autoHideGm)
  end)
  self:_add_toggle_property("是否允许GM按钮拖拽", function(val)
    CsLocalSaveDataUtil.SetBool(LocalSaveID.LuaDragGMBtn, val)
    local gm_btn_page = UIManagerInstance:is_show("UI/GMPage/GMBtnPage")
    if gm_btn_page then
      gm_btn_page:refresh_drag_switch()
    end
  end, function(toggle)
    toggle:set_toggle(CsLocalSaveDataUtil.GetBool(LocalSaveID.LuaDragGMBtn))
  end)
  self:_add_toggle_property("跳过网络检测", function(val)
    CsGameManagerUtil.skipNetCheck = val
    CsLocalSaveDataUtil.SetBool(LocalSaveID.skipNetCheck, val)
  end, function(toggle)
    toggle:set_toggle(CsGameManagerUtil.skipNetCheck)
  end)
  self:_add_toggle_property("取消重连", function(val)
    CsGameManagerUtil.ignoreNetError = val
    CsLocalSaveDataUtil.SetBool(LocalSaveID.ignoreNetError, val)
  end, function(toggle)
    toggle:set_toggle(CsGameManagerUtil.ignoreNetError)
  end)
  self:_add_toggle_property("网络包log", function(val)
    CsGameManagerUtil.netPacketLog = val
    CsLocalSaveDataUtil.SetBool(LocalSaveID.netPacketLog, val)
  end, function(toggle)
    toggle:set_toggle(CsGameManagerUtil.netPacketLog)
  end)
  self.video_platform_list = {
    [0] = {
      type = 0,
      title = "VideoAssets (PC/默认)"
    },
    [1] = {
      type = 1,
      title = "IOSVideoAssets (iOS)"
    },
    [2] = {
      type = 2,
      title = "AndroidVideoAssets (Android)"
    },
    [3] = {
      type = 3,
      title = "NS2VideoAssets (NS2)"
    },
    [4] = {
      type = 4,
      title = "PS5VideoAssets (PS5)"
    }
  }
  self:_add_dropdown_property("视频平台目录选择", function(index)
    local dir_type = self.video_platform_list[index].type
    CsVideoManagerUtil.usePlatformVideoDir = dir_type
    CsLocalSaveDataUtil.SetInt(LocalSaveID.usePlatformVideoDir, dir_type)
  end, function(dropdown)
    dropdown:clear_drop_item()
    local cur_type = CsVideoManagerUtil.usePlatformVideoDir
    local cur_select = 0
    for i = 0, 4 do
      local data = self.video_platform_list[i]
      dropdown:add_drop_item(data.title)
      if data.type == cur_type then
        cur_select = i
      end
    end
    dropdown:set_drop_val(cur_select)
  end)
  self:_add_toggle_property("右键旋转模式", function(val)
    CsCameraManagerUtil.AllowRotateMode = val
  end, function(toggle)
    toggle:set_toggle(CsCameraManagerUtil.AllowRotateMode)
  end)
  self:_add_toggle_property("开启Hint Error", function(val)
    CsGameManagerUtil.openHintError = val
    CsLocalSaveDataUtil.SetBool(LocalSaveID.openHintError, val)
  end, function(toggle)
    toggle:set_toggle(CsGameManagerUtil.openHintError)
  end)
  self:_add_toggle_property("多语言Debug", function(val)
    CsGameManagerUtil.textMapDebug = val
  end, function(toggle)
    toggle:set_toggle(CsGameManagerUtil.textMapDebug)
  end)
  self:_add_toggle_property("Log Info", function(val)
    CsLogUtil.enableLogInfo = val
  end, function(toggle)
    toggle:set_toggle(CsLogUtil.enableLogInfo)
  end)
  self:_add_toggle_property("Log Warning", function(val)
    CsLogUtil.enableLogWarning = val
  end, function(toggle)
    toggle:set_toggle(CsLogUtil.enableLogWarning)
  end)
  self:_add_toggle_property("Log Error", function(val)
    CsLogUtil.enableLogError = val
  end, function(toggle)
    toggle:set_toggle(CsLogUtil.enableLogError)
  end)
  self:_add_toggle_property("Enable URP Stats", function(val)
    CsGameManagerUtil.enableURPStats = val
  end, function(toggle)
    toggle:set_toggle(CsGameManagerUtil.enableURPStats)
  end)
  self:_add_toggle_property("Show FPS", function(val)
    CsGameManagerUtil.showFPS = val
  end, function(toggle)
    toggle:set_toggle(CsGameManagerUtil.showFPS)
  end)
  self:_add_toggle_property("Show MoveStats", function(val)
    CsGameManagerUtil.ShowMoveStats = val
  end, function(toggle)
    toggle:set_toggle(CsGameManagerUtil.ShowMoveStats)
  end)
  self:_add_toggle_property("Show MoveEffect", function(val)
    CsGameManagerUtil.ShowMoveEffect = val
  end, function(toggle)
    toggle:set_toggle(CsGameManagerUtil.ShowMoveEffect)
  end)
  self:_add_toggle_property("是否显示演员准备状态", function(val)
    CsLocalSaveDataUtil.SetBool(LocalSaveID.ShowActorStandbyState, val)
  end, function(toggle)
    toggle:set_toggle(CsLocalSaveDataUtil.GetBool(LocalSaveID.ShowActorStandbyState))
  end)
  self:_add_toggle_property("是否打开加载加速功能", function(val)
    CsLocalSaveDataUtil.SetBool(LocalSaveID.LoadingAcceleratorEnable, val)
  end, function(toggle)
    toggle:set_toggle(CsLocalSaveDataUtil.GetBool(LocalSaveID.LoadingAcceleratorEnable))
  end)
  self:_add_toggle_property("是否启用无缝主岛加载", function(val)
    CsLocalSaveDataUtil.SetInt(LocalSaveID.SeamlessMainLandLoadingEnable, val and 1 or 0)
  end, function(toggle)
    local val = CsLocalSaveDataUtil.GetInt(LocalSaveID.SeamlessMainLandLoadingEnable, -1)
    toggle:set_toggle(val ~= 0)
  end)
  self:_add_toggle_property("DoTweenDebug", function(val)
    CsLocalSaveDataUtil.SetBool(LocalSaveID.DoTweenDebug, val)
  end, function(toggle)
    toggle:set_toggle(CsLocalSaveDataUtil.GetBool(LocalSaveID.DoTweenDebug))
  end)
end

function M:on_enable()
  base.on_enable(self)
  for i = 1, #self._toggle_properties do
    if self._toggle_properties[i].on_init then
      self._toggle_properties[i].on_init(self._toggle_properties[i].toggle)
    end
  end
  for i = 1, #self._slider_properties do
    if self._slider_properties[i].on_init then
      self._slider_properties[i].on_init(self._slider_properties[i].slider)
    end
  end
  for i = 1, #self._input_properties do
    if self._input_properties[i].on_init then
      self._input_properties[i].on_init(self._input_properties[i].input_field)
    end
  end
  for i = 1, #self._dropdown_properties do
    if self._dropdown_properties[i].on_init then
      self._dropdown_properties[i].on_init(self._dropdown_properties[i].dropdown)
    end
  end
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
end

function M:unregister_events()
  base.unregister_events(self)
end

function M:_add_toggle_property(des, on_val_change, on_init)
  local obj = UIUtil.load_prefab_set_parent(self._item, self._item.transform.parent)
  local toggle = self:add_panel(property_item_cls, obj, on_val_change)
  toggle:set_content(des)
  toggle:set_show_type(show_type.toggle)
  local property = {toggle = toggle, on_init = on_init}
  table.insert(self._toggle_properties, property)
  return toggle
end

function M:_add_slider_property(des, min_val, max_val, on_val_change, on_init)
  local obj = UIUtil.load_prefab_set_parent(self._item, self._item.transform.parent)
  local slider = self:add_panel(property_item_cls, obj, on_val_change)
  slider:set_content(des)
  slider:set_slider_data(min_val, max_val)
  slider:set_show_type(show_type.slider)
  local property = {slider = slider, on_init = on_init}
  table.insert(self._slider_properties, property)
  return slider
end

function M:_add_input_property(des, btn_text, on_val_change, on_init)
  local obj = UIUtil.load_prefab_set_parent(self._item, self._item.transform.parent)
  local input_field = self:add_panel(property_item_cls, obj, on_val_change)
  input_field:set_content(des)
  input_field:set_show_type(show_type.input_field)
  input_field:set_btn_text(btn_text)
  local property = {input_field = input_field, on_init = on_init}
  table.insert(self._input_properties, property)
  return input_field
end

function M:_add_dropdown_property(des, on_val_change, on_init)
  local obj = UIUtil.load_prefab_set_parent(self._item, self._item.transform.parent)
  local dropdown = self:add_panel(property_item_cls, obj, on_val_change)
  dropdown:set_content(des)
  dropdown:set_show_type(show_type.dropdown)
  local property = {dropdown = dropdown, on_init = on_init}
  table.insert(self._dropdown_properties, property)
  return dropdown
end

return M
