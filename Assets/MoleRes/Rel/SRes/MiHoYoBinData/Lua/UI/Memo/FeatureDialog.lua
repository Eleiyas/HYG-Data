local M = G.Class("FeatureDialog", G.UIWindow)
local base = G.UIWindow
local tracking_style_state = {
  txt = 0,
  item = 1,
  complete = 2
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Memo/FeatureDialog"
  self.config.type = EUIType.Dialog
  self._cur_tracking_data = nil
  self._source_cfg_ids = nil
  self._lst_source_item = {}
  self._last_source_num = 0
  self._is_complete = false
  self._is_show_mat_item = false
  self._lst_mat_items = nil
  self._lst_text_items = nil
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self:_refresh_data()
  self:_refresh_ui()
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.system_jump_by_source_item_click, function()
    self:close_self()
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_ui_listener()
  self:bind_close_btn(self._btn_close)
  self:bind_callback(self._btn_jump, pack(self, M._on_btn_jump_click))
  self:bind_callback(self._btn_close2, pack(self, M._on_btn_close2_click))
end

function M:_on_btn_jump_click()
  tracking_module:feature_jump_by_tracking_data(self._cur_tracking_data)
end

function M:_on_btn_close2_click()
  self:close_self()
end

function M:_refresh_data()
  self._cur_tracking_data = tracking_module:get_track_data_by_track_type(tracking_module.track_type.feature)
  local entries = list_to_table((LocalDataUtil.get_value(typeof(CS.JumpCfg), 1) or {}).sourceInfos)
  self._source_cfg_ids = {}
  local source_cfg, id
  for _, entry in ipairs(entries) do
    id = entry.sourceCfgId
    source_cfg = ExcelDataUtil.get_value(typeof(BSourceCfg), id)
    if not is_null(source_cfg) and entry:IsConditionPass() then
      if source_cfg.openstatecfgid > 0 then
        if CsOpenStateModuleUtil.GetConditionIsUnlock(source_cfg.openstatecfgid) then
          table.insert(self._source_cfg_ids, id)
        end
      else
        table.insert(self._source_cfg_ids, id)
      end
    end
  end
end

function M:_refresh_ui()
  self:_refresh_tracking_ui()
  self:_refresh_source_ui()
end

function M:_refresh_tracking_ui()
  local is_show = not is_null(self._cur_tracking_data)
  UIUtil.set_active(self._trans_tracking_ui, is_show)
  if not is_show then
    return
  end
  self:_refresh_title_ui()
  self:_refresh_tracking_style()
  if not self._is_complete then
    self:_refresh_condition_items()
  end
end

function M:_refresh_title_ui()
  local is_show_icon = tracking_module:set_tracking_ui_title(self._cur_tracking_data, self._img_tracking_icon, self._txt_tracking_title, self:get_load_proxy())
  if is_show_icon then
    self._ui_state_group_icon_show_state:SetState(1)
  else
    self._ui_state_group_icon_show_state:SetState(0)
  end
end

function M:_refresh_tracking_style()
  self._is_complete = true
  for _, info in ipairs(self._cur_tracking_data.tracking_tree.node_infos) do
    if not info:IsFinish() then
      self._is_complete = false
      break
    end
  end
  if self._is_complete then
    self._ui_state_group_tracking_style:SetState(tracking_style_state.complete)
    self._ui_state_group_tracking_complete:SetState(self._cur_tracking_data.source_type)
    return
  end
  self._is_show_mat_item = tracking_module:condition_style_is_item(self._cur_tracking_data)
  if self._is_show_mat_item then
    self._ui_state_group_tracking_style:SetState(tracking_style_state.item)
  else
    self._ui_state_group_tracking_style:SetState(tracking_style_state.txt)
  end
end

function M:_refresh_condition_items()
  if self._is_show_mat_item then
    self:_refresh_mat_items()
  else
    self:_refresh_text_items()
  end
end

function M:_refresh_mat_items()
  local node_infos = self._cur_tracking_data.tracking_tree.node_infos
  if self._lst_mat_items == nil then
    self._lst_mat_items = {}
  end
  local max_num = math.max(#self._lst_mat_items, #node_infos)
  for i = 1, max_num do
    local cls = self._lst_mat_items[i]
    local node_info = node_infos[i]
    if cls == nil then
      local trans = self._trans_mat_item_content:AddChildFromPrefab(self._trans_item_condition)
      cls = self:add_panel(item_module.tracking_mat_item_cls_name, trans)
      self._lst_mat_items[i] = cls
    end
    cls:refresh(node_info, i)
    cls:refresh_plan_data()
    cls:refresh_plan()
  end
end

function M:_refresh_text_items()
  local node_infos = self._cur_tracking_data.tracking_tree.node_infos
  local is_and = self._cur_tracking_data.tracking_tree.is_and
  if self._lst_text_items == nil then
    self._lst_text_items = {}
  end
  local max_num = math.max(#self._lst_text_items, #node_infos)
  for i = 1, max_num do
    local cls = self._lst_text_items[i]
    local node_info = node_infos[i]
    if cls == nil then
      local trans = self._trans_txt_item_content:AddChildFromPrefab(self._trans_txt_condition)
      cls = self:add_panel(memo_module.memo_page_condition_item_cls_name, trans)
      self._lst_text_items[i] = cls
    end
    cls:refresh(node_info, not is_and and i < #node_infos, i)
  end
end

function M:_refresh_source_ui()
  local num = #self._source_cfg_ids
  UIUtil.set_active(self._trans_source_parent, 0 < num)
  if num <= 0 then
    return
  end
  if self._lst_source_item == nil then
    self._lst_source_item = {}
  end
  local max_num = math.max(#self._lst_source_item, num)
  for i = 1, max_num do
    local source_id = self._source_cfg_ids[i]
    local cls = self._lst_source_item[i]
    if cls == nil then
      local trans = self._trans_source_parent:AddChildFromPrefab(self._trans_source_item)
      cls = self:add_panel(item_module.source_item_cls_name, trans)
      self._lst_source_item[i] = cls
    end
    cls:refresh(source_id)
  end
  if self._last_source_num ~= num then
    self:_refresh_source_ui_height()
    self._last_source_num = num
  end
end

function M:_refresh_source_ui_height()
  LayoutRebuilder.ForceRebuildLayoutImmediate(self._trans_source_parent)
  local height = self._trans_source_parent:GetHeight()
  self._trans_source_ui:SetSizeDeltaY(math.min(height, 302))
end

return M
