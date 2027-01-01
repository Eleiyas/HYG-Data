local M = G.Class("GalacticBazaarBulletinPage", G.UIWindow)
local base = G.UIWindow
local coin_item_view_cls = common_ui_module.common_coin_item_view_cls
local bulletin_type = galactic_bazaar_module.bulletin_type
local sub_01_panel_cls = "UI/GalacticBazaar/GalacticBazaarSub01Panel"
local sub_02_panel_cls = "UI/GalacticBazaar/GalacticBazaarSub02Panel"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/GalacticBazaar/GalacticBazaarBulletinPage"
  self.config.type = EUIType.Page
  self._is_close = false
end

function M:on_prepare()
  self._prepare_loading_count = self._prepare_loading_count + 1
  base.on_prepare(self)
  self._panels = self._panels or {}
  self:add_panel_async(sub_01_panel_cls, nil, nil, function(panel)
    self._panels.sub_01_panel = panel
    if panel then
      panel:change_state(EUIState.Hide)
    end
    self:_try_attach_sub_01_panel(panel)
    self._prepare_loading_count = self._prepare_loading_count - 1
    if self._prepare_loading_count == 0 then
      self._state_machine:on_state_ready(EUIState.Ready)
    end
  end)
end

function M:on_create()
  base.on_create(self)
  galactic_bazaar_module:set_is_first_galactic_bazaar_board()
  self:_add_btn_listener()
  self._panels_trans = {
    title_panel = self._trans_title_panel,
    detail_panel = self._trans_detail_panel
  }
  self._panels_cls = {
    title_panel = "UI/GalacticBazaar/GalacticBazaarBulletinTitlePanel",
    detail_panel = "UI/GalacticBazaar/GalacticBazaarBulletinDetailPanel"
  }
  local preloaded_sub_01 = self._panels and self._panels.sub_01_panel
  self._panels = {}
  self._sub_01_panel_parent = self._trans_node_sub_panel
  self._panels.sub_01_panel = preloaded_sub_01
  self._panels.sub_02_panel = nil
  self._sub_01_panel_pending_callback = nil
  self._sub_02_panel_pending_callback = nil
  self:_try_attach_sub_01_panel(preloaded_sub_01)
  for panel_name, trans in pairs(self._panels_trans) do
    self._panels[panel_name] = self:add_panel(self._panels_cls[panel_name], trans)
    if self._panels[panel_name] then
      self._panels[panel_name]:set_active(false)
    end
  end
  self._coin_view = self:add_panel(coin_item_view_cls, self._obj_coin_item, {
    coin_id = back_bag_module.coin_type.galactic_bazaar,
    auto_update = true,
    extra_events = {
      EventID.SceneActivity.OnBazzarShopDataUpdate
    }
  })
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  self._panels.detail_panel:set_active(false)
  self._panels.title_panel:set_active(true)
  self._panels.title_panel:refresh_view()
  self:_refresh_coin_info()
end

function M:on_disable()
  self:_set_sub_01_panel_state(false)
  self:_set_sub_02_panel_state(false)
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.on_galactic_bazaar_bulletin_select, function(id)
    self:_on_bulletin_select(id)
  end)
  self:add_evt_listener(EventID.SceneActivity.OnBazzarShopDataUpdate, function()
    self:_refresh_coin_info()
  end)
  self:add_evt_listener(EventID.UpdateCoinData, function(virtual_item)
    if virtual_item.ConFigID == back_bag_module.coin_type.galactic_bazaar then
      self:_refresh_coin_info()
    end
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_close, function()
    self:close_self()
  end)
  self:bind_callback(self._btn_info, function()
  end)
end

function M:_try_attach_sub_01_panel(panel)
  local parent = self._sub_01_panel_parent or self._trans_node_sub_panel
  if not panel or is_null(panel.trans) or is_null(parent) then
    return
  end
  panel.parent_trans = parent
  panel.trans:SetParent(parent, false)
  panel.trans:SetLocalPosition(0, 0, 0)
  panel.trans:SetLocalScale(1, 1, 1)
end

function M:_load_sub_01_panel(cfg, callback)
  if self._panels.sub_01_panel then
    self._panels.sub_01_panel:set_extra_data(cfg)
    self:_try_attach_sub_01_panel(self._panels.sub_01_panel)
    if callback then
      callback(self._panels.sub_01_panel)
    end
  elseif self._sub_01_panel_pending_callback ~= nil then
    self._sub_01_panel_pending_callback = callback
  else
    self._sub_01_panel_pending_callback = callback or false
    self:add_panel_async(sub_01_panel_cls, cfg, self._sub_01_panel_parent, function(panel)
      self._panels.sub_01_panel = panel
      if panel then
        panel:change_state(EUIState.Hide)
      end
      local pending_callback = self._sub_01_panel_pending_callback
      self._sub_01_panel_pending_callback = nil
      if pending_callback and pending_callback ~= false then
        pending_callback(panel)
      end
    end)
  end
end

function M:_set_sub_01_panel_state(show)
  if self._panels.sub_01_panel then
    if show then
      self._panels.sub_01_panel:change_state(EUIState.Show)
    else
      self._panels.sub_01_panel:change_state(EUIState.Hide)
    end
  end
end

function M:_load_sub_02_panel(cfg, callback)
  if self._panels.sub_02_panel then
    self._panels.sub_02_panel:set_extra_data(cfg)
    if callback then
      callback(self._panels.sub_02_panel)
    end
  elseif self._sub_02_panel_pending_callback ~= nil then
    self._sub_02_panel_pending_callback = callback
  else
    self._sub_02_panel_pending_callback = callback or false
    self:add_panel_async(sub_02_panel_cls, cfg, self._sub_01_panel_parent, function(panel)
      self._panels.sub_02_panel = panel
      panel:change_state(EUIState.Hide)
      local pending_callback = self._sub_02_panel_pending_callback
      self._sub_02_panel_pending_callback = nil
      if pending_callback and pending_callback ~= false then
        pending_callback(panel)
      end
    end)
  end
end

function M:_set_sub_02_panel_state(show)
  if self._panels.sub_02_panel then
    if show then
      self._panels.sub_02_panel:change_state(EUIState.Show)
    else
      self._panels.sub_02_panel:change_state(EUIState.Hide)
    end
  end
end

function M:_show_sub_01_panel(cfg)
  if self._panels.detail_panel then
    self._panels.detail_panel:set_active(false)
  end
  self:_set_sub_02_panel_state(false)
  self:_load_sub_01_panel(cfg, function(panel)
    if self._current_selected_id == cfg.id then
      panel:change_state(EUIState.Show)
    end
  end)
end

function M:_show_sub_02_panel(cfg)
  if self._panels.detail_panel then
    self._panels.detail_panel:set_active(false)
  end
  self:_set_sub_01_panel_state(false)
  self:_load_sub_02_panel(cfg, function(panel)
    if self._current_selected_id == cfg.id then
      panel:change_state(EUIState.Show)
    end
  end)
end

function M:_on_bulletin_select(id)
  if is_null(id) then
    return
  end
  local cfg = ExcelDataUtil.get_value(typeof(CS.miHoYo.HYG.ExcelData.BMarketBulletinCfg), id)
  if is_null(cfg) then
    return
  end
  self._current_selected_id = cfg.id
  if cfg.type == bulletin_type.sub_01_panel then
    self:_show_sub_01_panel(cfg)
    return
  end
  if cfg.type == bulletin_type.sub_02_panel or id == 2 then
    self:_show_sub_02_panel(cfg)
    return
  end
  local is_detail_type = cfg.type == bulletin_type.task or cfg.type == bulletin_type.notice
  if not is_detail_type then
    self:_set_sub_01_panel_state(false)
    self:_set_sub_02_panel_state(false)
    return
  end
  self:_set_sub_01_panel_state(false)
  self:_set_sub_02_panel_state(false)
  self._panels.detail_panel:set_active(true)
  self._panels.detail_panel:refresh_view(cfg)
end

function M:_refresh_coin_info()
  local coin_limit = ExcelDataUtil.get_value(typeof(BRhythmShowStageCfg), 2).value
  local limit_txt = UIUtil.get_text_by_id("Bizarre_92upgrade_max") .. string.format("%s/%s", TextMapFormatUtil.FormatInteger(CsSceneActivityModuleUtil.BazzarTodayCoinGet()), TextMapFormatUtil.FormatInteger(coin_limit))
  UIUtil.set_text(self._text_maxlimit, limit_txt)
end

return M
