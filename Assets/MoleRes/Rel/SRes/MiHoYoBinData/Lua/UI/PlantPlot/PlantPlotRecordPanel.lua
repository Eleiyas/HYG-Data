local M = G.Class("PlantPlotRecordPanel", G.UIPanel)
local base = G.UIPanel
local plant_plot_item_info_panel_class_name = "UI/PlantPlot/PlantPlotRecordItem"

function M:init()
  base.init(self)
  self._record_items = {}
  self._record_item_pool = {}
  self._npc_cfg_id = 0
end

function M:on_create()
  base.on_create(self)
end

function M:on_enable()
  base.on_enable(self)
end

function M:refresh_view()
  self._npc_cfg_id = 1010
  if self._npc_cfg_id == 0 then
    return
  end
  self:_refresh_record_list()
end

function M:_empty_state()
  UIUtil.set_active(self._trans_empty, true)
  UIUtil.set_active(self._trans_viewpoint, false)
end

function M:_normal_state()
  UIUtil.set_active(self._trans_empty, false)
  UIUtil.set_active(self._trans_viewpoint, true)
end

function M:_refresh_record_list()
  local strawman_data = CsNPCSpecialActivityModuleUtil.GetNpcSpecialEntityDataListByEntityGuid(self._extra_data.guid)
  if is_null(strawman_data) or strawman_data.Count == 0 then
    self:_clear_and_recycle_entries()
    self:_empty_state()
    return
  end
  self:_normal_state()
  local plant_log_list = list_to_table(strawman_data)
  local log_list = {}
  for i = 1, #plant_log_list do
    table.insert(log_list, plant_log_list[i])
  end
  table.sort(log_list, function(a, b)
    return a.Timestamp > b.Timestamp
  end)
  local need_count = #log_list
  while need_count > #self._record_items do
    local item = self:_add_entry()
    local cls = self:add_panel(plant_plot_item_info_panel_class_name, item)
    table.insert(self._record_items, cls)
  end
  for i = need_count + 1, #self._record_items do
    self._record_items[i]:set_active(false)
  end
  local last_date_str
  for i = 1, need_count do
    local log_data = log_list[i]
    local item_cls = self._record_items[i]
    local date_str = self:_format_timestamp(log_data.Timestamp)
    local show_time = date_str ~= last_date_str
    self:_refresh_record_item(item_cls, log_data, show_time)
    last_date_str = date_str
  end
end

function M:_add_entry()
  local entry
  if #self._record_item_pool > 0 then
    entry = table.remove(self._record_item_pool)
  else
    entry = #self._record_items == 0 and self._trans_item or UIUtil.load_prefab_set_parent(self._trans_item, self._trans_content)
  end
  return entry
end

function M:_clear_and_recycle_entries()
  for _, entry in ipairs(self._record_items) do
    if entry ~= nil then
      entry:set_active(false)
    end
  end
end

function M:_refresh_record_item(item, log_data, show_time)
  local date_str = self:_format_timestamp(log_data.Timestamp)
  local detail_str = self:_format_log_detail(log_data)
  item:refresh_view({
    date = date_str,
    detail = detail_str,
    show_time = show_time
  })
  item:set_active(true)
end

function M:_format_timestamp(timestamp)
  if timestamp == nil or timestamp == 0 then
    return ""
  end
  local date_time = TimeUtil.GetUtcDateTimeFromUnixTimeSeconds(timestamp):ToLocalTime()
  return TextMapFormatUtil.FormatDateYMD(date_time)
end

function M:_format_log_detail(log_data)
  if is_null(log_data) or self._npc_cfg_id == 0 then
    return ""
  end
  local record_type = log_data.DataType
  local cfg_table = ExcelDataUtil.get_table(typeof(BPlantingRecordCfg)) or {}
  local cfg_list = cfg_table[self._npc_cfg_id]
  if cfg_list == nil then
    return ""
  end
  local matched_cfgs = {}
  for _, cfg in pairs(list_to_table(cfg_list)) do
    if not_null(cfg) and cfg.recordtype == record_type then
      table.insert(matched_cfgs, cfg)
    end
  end
  if #matched_cfgs == 0 then
    return ""
  end
  local random_index = math.random(1, #matched_cfgs)
  local selected_cfg = matched_cfgs[random_index]
  local id_list = self:_get_log_data_cfg_id_list(log_data)
  local config_count = id_list ~= nil and #id_list or 0
  local record_text
  if 2 < config_count then
    record_text = selected_cfg.recordmultitext
  else
    record_text = selected_cfg.recordsintext
  end
  record_text = self:_replace_text(record_text, log_data)
  return record_text
end

function M:_replace_text(text, log_data)
  local crop_name = self:_get_crop_name_from_log_data(log_data)
  if crop_name ~= nil then
    text = string.gsub(text, "{作物名字替换}", crop_name)
  end
  return text
end

function M:_get_crop_name_from_log_data(log_data)
  if not_null(log_data.NewPlant) then
    local config_id_list = list_to_table(log_data.NewPlant.ConfigIdList)
    if config_id_list ~= nil and 0 < #config_id_list then
      return self:_get_fruit_name_by_seed_id(config_id_list[1])
    end
  end
  if not_null(log_data.Harvestable) then
    local config_id_list = list_to_table(log_data.Harvestable.ConfigIdList)
    if config_id_list ~= nil and 0 < #config_id_list then
      return self:_get_fruit_name_by_seed_id(config_id_list[1])
    end
  end
  if not_null(log_data.Giant) then
    local config_id_list = list_to_table(log_data.Giant.ConfigIdList)
    if config_id_list ~= nil and 0 < #config_id_list then
      return self:_get_fruit_name_by_plant_id(config_id_list[1])
    end
  end
  return nil
end

function M:_get_fruit_name_by_plant_id(plant_id)
  local fruit_cfg = ExcelDataUtil.get_value(typeof(BCropFruitCfg), plant_id)
  if not_null(fruit_cfg) and not_null(fruit_cfg.fruititemid) then
    local id_cfg = ExcelDataUtil.get_value(typeof(BIdCfg), fruit_cfg.fruititemid)
    if not_null(id_cfg) then
      return id_cfg.name
    end
    return nil
  end
  return nil
end

function M:_get_fruit_name_by_seed_id(seed_id)
  local crop_cfg = ExcelDataUtil.get_value(typeof(BCropPlantCfg), seed_id)
  if not_null(crop_cfg) then
    return crop_cfg.name
  end
  return nil
end

function M:_get_log_data_cfg_id_list(log_data)
  if not_null(log_data.NewPlant) then
    return list_to_table(log_data.NewPlant.ConfigIdList)
  end
  if not_null(log_data.Harvestable) then
    return list_to_table(log_data.Harvestable.ConfigIdList)
  end
  if not_null(log_data.Giant) then
    return list_to_table(log_data.Giant.ConfigIdList)
  end
  return nil
end

function M:_get_seed_id_by_fruit_plant_id(fruit_plant_id)
  local crop_plant_cfg_table = ExcelDataUtil.get_table(typeof(BCropPlantCfg)) or {}
  for _, cfg in pairs(crop_plant_cfg_table) do
    if not_null(cfg) and not_null(cfg.fruitplantidlist) then
      for j = 0, cfg.fruitplantidlist.Count - 1 do
        if cfg.fruitplantidlist[j] == fruit_plant_id then
          return cfg.seedid
        end
      end
    end
  end
  return nil
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnMainSceneCropDataUpdate, function()
    self:_refresh_record_list()
  end)
end

return M
