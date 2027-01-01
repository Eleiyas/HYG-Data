local M = G.Class("TVShoppingListGroupPanel", G.UIPanel)
local base = G.UIPanel
local item_cls_name = "UI/TVShopping/TVShoppingCardItem"

function M:init()
  base.init(self)
  self._items = {}
end

function M:on_create()
  base.on_create(self)
  UIUtil.set_active(self._item_tmp_obj, false)
  self:_add_btn_listener()
end

function M:on_enable()
  base.on_enable(self)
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

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_btn_listener()
end

function M:refresh(group_goods, load_proxy, select_item_callback, page_id, tab_type, bg_style)
  self._bg_style = bg_style or 0
  if not is_null(self._ui_state_group_state_cell_bg_style) then
    self._ui_state_group_state_cell_bg_style:SetState(self._bg_style)
  end
  local cfg = group_goods.cfg
  local title = group_goods.title or cfg and cfg.tabname or ""
  local show_title = title ~= nil and title ~= ""
  if not is_null(self._trans_title) then
    UIUtil.set_active(self._trans_title, show_title)
  end
  if not is_null(self._txt_title) and show_title then
    UIUtil.set_text(self._txt_title, title)
  end
  self:_refresh_help_btn(group_goods.introduction_id)
  local goods = group_goods.goods
  local tracking_data = tracking_module:get_track_data_by_track_type(tracking_module:get_manager_cur_track_type())
  local sort_keys = {}
  for _, v in ipairs(goods) do
    local store_cfg = ExcelDataUtil.get_value(typeof(BStoreCfg), v.GoodsId)
    sort_keys[v] = {
      is_sold_out = CsShopModuleUtil.shopData:IsTVShopGoodsSoldOut(v),
      is_tracking = tracking_module:is_show_tracking_point_by_item_id(v.ItemConfigId, tracking_data) and true or false,
      group_id = store_cfg and store_cfg.groupid or 0,
      index = store_cfg and store_cfg.index or 0
    }
  end
  shop_module.sort_sold_out_to_bottom(goods, function(g)
    return sort_keys[g].is_sold_out
  end, function(a, b)
    local ka, kb = sort_keys[a], sort_keys[b]
    if ka.is_tracking ~= kb.is_tracking then
      return ka.is_tracking
    end
    if ka.group_id ~= kb.group_id then
      return ka.group_id < kb.group_id
    end
    return ka.index < kb.index
  end)
  local total_slots
  if page_id == -1 then
    total_slots = math.max(#goods, tvshop_module:get_favorite_limit())
  else
    local cols = self:_get_columns_per_row()
    local remainder = 0 < cols and #goods % cols or 0
    total_slots = remainder == 0 and #goods or #goods + cols - remainder
  end
  for i = 1, total_slots do
    if self._items[i] == nil then
      local extra_data = {}
      extra_data.load_proxy = load_proxy
      extra_data.select_item_callback = select_item_callback
      self._items[i] = self:add_panel(item_cls_name, GameObject.Instantiate(self._item_tmp_obj, self._item_root_trans), extra_data)
    end
    self._items[i]:set_active(true)
    if i <= #goods then
      local item_data = {
        raw_data = goods[i]
      }
      if page_id == -1 then
        item_data.raw_data.IsFavorite = true
      end
      self._items[i]:refresh(item_data, tab_type, page_id, i)
    else
      local empty_style = self._bg_style == 1 and 2 or 1
      self._items[i]:set_empty(empty_style)
    end
  end
  for i = total_slots + 1, #self._items do
    self._items[i]:set_active(false)
  end
end

function M:_refresh_help_btn(introduction_id)
  if self._btn_help == nil and not is_null(self._txt_title) then
    self._btn_help = UIUtil.find_button(self._txt_title, "Btn_Help_Dark_S")
    if not_null(self._btn_help) then
      self:bind_callback(self._btn_help, pack(self, M._on_click_help))
    end
  end
  self._introduction_id = introduction_id
  if not_null(self._btn_help) then
    UIUtil.set_active(self._btn_help, 0 < (introduction_id or 0))
  end
end

function M:_on_click_help()
  if self._introduction_id ~= nil and self._introduction_id > 0 then
    UIManagerInstance:open("UI/CommonUI/IntroductionDialog", self._introduction_id)
  end
end

function M:_get_columns_per_row()
  if self._columns_cache and self._columns_cache > 0 then
    return self._columns_cache
  end
  local grid = self._item_root_trans:GetComponent(typeof(CS.UnityEngine.UI.GridLayoutGroup))
  if not_null(grid) then
    if grid.constraint == CS.UnityEngine.UI.GridLayoutGroup.Constraint.FixedColumnCount then
      self._columns_cache = grid.constraintCount
      return self._columns_cache
    end
    local container_width = self._item_root_trans.rect.width - grid.padding.left - grid.padding.right
    local cell_width = grid.cellSize.x + grid.spacing.x
    if 0 < cell_width and 0 < container_width then
      local cols = math.floor((container_width + grid.spacing.x) / cell_width)
      if 0 < cols then
        self._columns_cache = cols
        return self._columns_cache
      end
    end
  end
  return 3
end

function M:find_item(good_id)
  for i, item in ipairs(self._items) do
    if item._raw_data and item._raw_data.GoodsId == good_id then
      return item
    end
  end
  return nil
end

function M:get_first()
  return self._items[1]
end

function M:refresh_items_in_place(tab_type, page_id, fresh_map)
  for _, item in pairs(self._items) do
    if item.is_active and item._raw_data then
      local fresh = fresh_map and fresh_map[item._raw_data.GoodsId] or item._raw_data
      local item_data = {raw_data = fresh}
      if page_id == -1 then
        item_data.raw_data.IsFavorite = true
      end
      item:refresh(item_data, tab_type, page_id)
    end
  end
end

function M:refresh_tracking_point_state(change_data)
  if self._is_close then
    return
  end
  for _, cls in pairs(self._items) do
    if cls.is_active then
      cls:refresh_tracking_point_state()
    end
  end
end

return M
