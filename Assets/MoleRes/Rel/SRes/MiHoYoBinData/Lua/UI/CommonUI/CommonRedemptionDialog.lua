local ITEM_CLS = "UI/CommonUI/CommonRedemptionItem"
local coin_item_view_cls = common_ui_module.common_coin_item_view_cls
local FALLBACK_ITEM_ID = curio_emporium_module.top_up_currency_id
local M = G.Class("CommonRedemptionDialog", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/CommonUI/CommonRedemptionDialog"
  self.config.type = EUIType.Dialog
  self._item_datas = {}
  self._items = {}
  self._fallback_index = 0
  self._query_seq = 0
  self._currency_items = {}
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self:_build_item_datas()
  self:_refresh_items()
  self:_start_query()
  self:_refresh_currency_item()
end

function M:on_disable()
  base.on_disable(self)
  self._query_seq = self._query_seq + 1
end

function M:on_destroy()
  self._item_datas = {}
  self._items = {}
  base.on_destroy(self)
end

function M:_add_ui_listener()
  self:bind_close_btn(self._btn_close)
  self:bind_close_btn(self._btn_bg, true)
end

function M:_build_item_datas()
  local ctx = self:get_extra_data() or {}
  
  local function on_jump()
    self:close_self()
    if ctx.on_jump_callback then
      ctx.on_jump_callback()
    end
  end
  
  UIUtil.set_text_with_dynamic_sprite(self._txt_prompt, ctx.title_desc or "")
  self._item_datas = {}
  for _, data in ipairs(ctx.items or {}) do
    table.insert(self._item_datas, {
      item_id = data.item_id,
      item_desc = data.item_desc,
      on_jump_click = data.on_jump_click,
      on_jump = on_jump
    })
  end
  if not ctx.hide_fallback then
    table.insert(self._item_datas, self:_make_fallback_item_data(on_jump))
    self._fallback_index = #self._item_datas
  else
    self._fallback_index = 0
  end
end

function M:_make_fallback_item_data(on_jump)
  return {
    item_id = FALLBACK_ITEM_ID,
    item_desc = UIUtil.get_text_by_id("Gacha_FTC_Desc_5"),
    on_jump_click = function()
      return curio_emporium_module:open_curio_emporium_page(curio_emporium_module.entrance_tag_type.top_up_mall)
    end,
    on_jump = on_jump
  }
end

function M:_refresh_items()
  for index = 1, #self._item_datas do
    local item = self._items[index]
    if item == nil then
      item = self:_create_item()
      self._items[index] = item
    end
    if item ~= nil then
      item:set_active(true)
      item:set_data(self._item_datas[index])
    end
  end
  for i = #self._item_datas + 1, #self._items do
    local item = self._items[i]
    if item ~= nil then
      item:set_active(false)
    end
  end
end

function M:_create_item()
  if is_null(self._layout_group_list) then
    return nil
  end
  local obj = self._layout_group_list:AddItem(0)
  if is_null(obj) then
    return nil
  end
  return self:add_panel(ITEM_CLS, obj)
end

function M:_start_query()
  self._query_seq = self._query_seq + 1
  if self._fallback_index <= 0 then
    return
  end
  local seq = self._query_seq
  curio_emporium_module:query_virtual_currency_goods(function(success, goods_dict)
    self:_on_query_finish(seq, success, goods_dict)
  end)
end

function M:_on_query_finish(seq, success, goods_dict)
  if seq ~= self._query_seq or is_null(self.game_obj) then
    return
  end
  if not success or is_null(goods_dict) then
    return
  end
  if not self:_has_first_charge_double(goods_dict) then
    return
  end
  local data = self._item_datas[self._fallback_index]
  if data == nil then
    return
  end
  data.show_double = true
  local item = self._items[self._fallback_index]
  if item ~= nil then
    item:set_double_tips(true)
  end
end

function M:_has_first_charge_double(goods_dict)
  local cfgs = curio_emporium_module:get_all_top_up_cfg()
  if not cfgs then
    return false
  end
  for _, cfg in pairs(cfgs) do
    if not cfg:goodsid_is_empty() then
      local ok, goods_data = goods_dict:TryGetValue(cfg.goodsid)
      if ok and goods_data and not is_null(goods_data.virtualCurrency) then
        local vc = goods_data.virtualCurrency
        if vc.bonusOnceEligible and vc.countBonus > 0 then
          return true
        end
      end
    end
  end
  return false
end

function M:_refresh_currency_item()
  local currency_types = {}
  if self._extra_data.currency_types then
    for _, currency_type in ipairs(self._extra_data.currency_types) do
      table.insert(currency_types, currency_type)
    end
  end
  if not self._extra_data.hide_fallback then
    table.insert(currency_types, FALLBACK_ITEM_ID)
  end
  local is_show_currency = currency_types and 0 < #currency_types
  UIUtil.set_active(self._right_layout_trans, is_show_currency)
  if not is_show_currency then
    return
  end
  local cur_currency_num = math.max(#self._currency_items, #currency_types)
  for i = 1, cur_currency_num do
    if currency_types[i] then
      if self._currency_items[i] == nil then
        self._currency_items[i] = self:_create_currency_item()
      end
      self._currency_items[i]:set_coin_id(currency_types[i])
      self._currency_items[i]:set_active(true)
    elseif self._currency_items[i] then
      self._currency_items[i]:set_active(false)
    end
  end
end

function M:_create_currency_item()
  local obj = UIUtil.load_prefab_set_parent(self._obj_coin_item, self._right_layout_trans, coin_item_view_cls)
  local coin_item = self:add_panel(coin_item_view_cls, obj, {auto_update = true, show_detail = true})
  return coin_item
end

return M
