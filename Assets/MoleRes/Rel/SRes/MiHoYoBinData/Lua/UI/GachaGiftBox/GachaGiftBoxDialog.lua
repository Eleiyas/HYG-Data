local M = G.Class("GachaGiftBoxDialog", G.UIWindow)
local base = G.UIWindow
local gacha_gift_box_item_path = "UI/GachaGiftBox/GachaGiftBoxItem"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/GachaGiftBox/GachaGiftBoxDialog"
  self.config.type = EUIType.Dialog
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self._all_items = {}
  self._initialized = false
  self._data = self:get_extra_data()
  self._box_id = 22010
  if self._data ~= nil and self._data.box_id ~= nil then
    self._box_id = self._data.box_id
  end
  self._box_cfg = self:_get_box_cfg(self._box_id)
  self._items_cfg_lst = self:_load_items_cfg_lst()
  self:_refresh_items(self._items_cfg_lst)
  self:_setup_static_ui()
  self._lst_items.anchoredPosition = Vector2(0, 0)
end

function M:on_disable()
  base.on_disable(self)
  if self._last_selected_item_id ~= nil then
    local last_selected_item = self._all_items[self._last_selected_item_id]
    last_selected_item:set_select_state(false)
    self._last_selected_item_id = nil
  end
end

function M:_load_items_cfg_lst()
  if self._box_cfg == nil then
    Logger.LogWarning(string.format("[GachaGiftBoxDialog] 礼盒 %s 没有 itemusecfg 行", tostring(self._box_id)))
    return {}
  end
  return self:_get_items_cfg_lst(tonumber(self._box_cfg.effectparams))
end

function M:_setup_static_ui()
  local item_cfg = item_module:get_cfg_by_id(self._box_id)
  UIUtil.set_text(self._txt_gacha_name, item_cfg and item_cfg.name or "")
  local id_cfg = ExcelDataUtil.get_value(typeof(BIdCfg), self._box_id)
  UIUtil.set_active(self._trans_detail, id_cfg ~= nil and id_cfg.subtype ~= 1)
end

function M:_refresh_items(items_cfg_lst)
  self._all_items = {}
  self._grid_scroller:Init(pack(self, M._refresh_item), #items_cfg_lst)
end

function M:_refresh_item(trans, index)
  index = index + 1
  local item_id = trans:GetInstanceID()
  local item_cfg = self._items_cfg_lst[index]
  local extra_data = {
    item_id = item_id,
    cfg_id = item_cfg.configid,
    cfg_name = item_cfg.configname,
    cfg_num = item_cfg.num,
    on_btn = pack(self, self._on_item_btn)
  }
  local item = self:add_panel(gacha_gift_box_item_path, trans, extra_data)
  self._all_items[item_id] = item
  item:refresh()
  if index == 1 and not self._initialized then
    self:_init_big_pic(item)
    self._initialized = true
  end
end

function M:_get_box_cfg(box_id)
  return ExcelDataUtil.get_value(typeof(BItemUseCfg), box_id)
end

function M:_get_items_cfg_lst(cfg_id)
  local cfg_lst = {}
  if cfg_id == nil or cfg_id <= 0 then
    Logger.LogWarning(string.format("[GachaGiftBoxDialog] 礼盒 %s 解析不出随机池id(effecttype=%s, effectparams=%s),它可能不该走随机礼盒弹窗", tostring(self._box_id), tostring(self._box_cfg and self._box_cfg.effecttype), tostring(self._box_cfg and self._box_cfg.effectparams)))
    return cfg_lst
  end
  local all_table = ExcelDataUtil.get_table(typeof(BRandomPoolCfg)) or {}
  local cs_cfg_lst = all_table[cfg_id]
  if cs_cfg_lst == nil then
    Logger.LogWarning(string.format("[GachaGiftBoxDialog] 随机池 %s 在 BRandomPoolCfg 里找不到(本地 Excel 数据是否已同步?)", tostring(cfg_id)))
    return cfg_lst
  end
  for _, cfg in ipairs(cs_cfg_lst) do
    if item_module:get_cfg_by_id(cfg.configid) == nil then
      Logger.LogWarning(string.format("[GachaGiftBoxDialog] 随机池 %s 的节点 configid=%s 查不到物品配置,已跳过", tostring(cfg_id), tostring(cfg.configid)))
    else
      table.insert(cfg_lst, cfg)
    end
  end
  table.sort(cfg_lst, function(a, b)
    return item_module:get_cfg_by_id(a.configid).rank > item_module:get_cfg_by_id(b.configid).rank
  end)
  return cfg_lst
end

function M:_set_big_pic(item_cfg)
  local item_cfg_data = item_module:get_cfg_by_id(item_cfg.cfg_id)
  if item_cfg_data == nil then
    return
  end
  item_module:set_item_big_icon(self._img_big_icon, item_cfg.cfg_id, nil, self:get_load_proxy())
  item_module:set_item_name(self._txt_name, item_cfg.cfg_id)
  self._state_chg_grp:SetState(item_cfg_data.rank)
end

function M:_init_big_pic(item)
  local item_cfg = item:get_extra_data()
  self:_set_big_pic(item_cfg)
  item:set_select_state(true)
  self._last_selected_item_id = item_cfg.item_id
end

function M:_add_ui_listener()
  self:bind_close_btn(self._btn_close)
end

function M:_on_item_btn(item_cfg)
  if self._last_selected_item_id ~= nil and self._last_selected_item_id ~= item_cfg.item_id then
    local last_selected_item = self._all_items[self._last_selected_item_id]
    last_selected_item:set_select_state(false)
    self._last_selected_item_id = item_cfg.item_id
  end
  local new_item = self._all_items[item_cfg.item_id]
  if self._last_selected_item_id == nil then
    self._last_selected_item_id = item_cfg.item_id
  end
  new_item:set_select_state(true)
  self:_set_big_pic(item_cfg)
end

return M
