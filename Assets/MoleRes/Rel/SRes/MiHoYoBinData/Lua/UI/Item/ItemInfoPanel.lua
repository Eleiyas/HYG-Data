local M = G.Class("ItemInfoPanel", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Item/ItemInfoPanel"
  self._is_close = false
  self._item_info_type = item_module.item_info_type.none
  self._item_data = nil
  self._item_cfg = nil
  self._rota_speed = 0
end

function M:on_create()
  base.on_create(self)
  if not is_null(self._raw_item_icon) then
    UIUtil.set_active(self._raw_item_icon, false)
  end
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  if not is_null(self._model_bg) then
    UIUtil.set_active(self._model_bg, false)
  end
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
end

function M:show(data)
  self:_refresh_data(data)
  self:_refresh_ui()
  self:set_active(true)
end

function M:_refresh_data(data)
  if data == nil then
    return
  end
  self._item_data = data.item_data
  self._item_info_type = data.item_info_type
  if data.item_info_type == item_module.item_info_type.shop then
    self._item_cfg = item_module:get_cfg_by_id(self._item_data.ItemID)
  elseif data.item_info_type == item_module.item_info_type.depot then
    self._item_cfg = item_module:get_cfg_by_id(self._item_data.ConFigID)
  elseif data.item_info_type == item_module.item_info_type.tool_table then
    self._item_cfg = data.cfg
  else
    self._item_cfg = self._item_data.cfg
  end
end

function M:_refresh_ui()
  local str_des = ""
  if self._item_info_type ~= item_module.item_info_type.tool_table then
    str_des = self._item_cfg.getpath
  end
  if not is_null(self._txt_des) then
    UIUtil.set_text(self._txt_des, str_des)
  end
  if not is_null(self._txt_item_name) then
    UIUtil.set_text(self._txt_item_name, self:_get_name())
  end
  if not is_null(self._img_item_bg) then
    local quality = item_module:get_item_quality_by_id(self._item_data.ItemID)
    UIUtil.set_image(self._img_item_bg, shop_module:get_select_bg_path_by_quality(quality), self:get_load_proxy())
  end
  if not is_null(self._txt_have_num) then
    UIUtil.set_text(self._txt_have_num, TextMapFormatUtil.FormatInteger(back_bag_module:get_item_num(self._item_cfg.id) or 0))
  end
  if not is_null(self._txt_depot_num) then
    UIUtil.set_text(self._txt_depot_num, TextMapFormatUtil.FormatInteger(self._item_data.Count or 0))
  end
  self:_refresh_item_size_ui()
  self:_refresh_price_ui()
  if not is_null(self._raw_item_icon) then
    self:_load_madel()
  end
end

function M:_refresh_price_ui()
  if is_null(self._trans_discount) then
    return
  end
  local price = self._item_data.Price
  local discount = self._item_data.Discount * 0.01
  if discount <= 0 then
    discount = 1
  end
  UIUtil.set_active(self._trans_discount, discount < 1)
  UIUtil.set_active(self._trans_before_discount, discount < 1)
  if discount < 1 then
    UIUtil.set_text(self._txt_discount, "-" .. TextMapFormatUtil.FormatInteger(math.ceil(100 * (1 - discount))))
    UIUtil.set_text(self._txt_before_price, TextMapFormatUtil.FormatInteger(price))
  end
  UIUtil.set_text(self._txt_price, TextMapFormatUtil.FormatInteger(math.floor(math.ceil(price * discount))))
  local is_limit = 0 <= self._item_data.ItemCount
  UIUtil.set_active(self._trans_limit, is_limit)
end

function M:_get_name()
  local name = ""
  if self._item_data ~= nil then
    if self._item_info_type == item_module.item_info_type.shop and self._item_data.CItemtype == 1 then
      local recipe_cfg = recipe_module:get_recipe_cfg_by_item_id(self._item_data.CP1)
      name = recipe_cfg.name
    elseif item_module:item_is_recipe(self._item_cfg.id) then
      local recipe_cfg = recipe_module:get_recipe_cfg_by_id(self._item_cfg.id)
      name = recipe_cfg.name
    else
      name = item_module:get_item_name_by_id(self._item_cfg.id, self._item_data)
    end
  elseif self._item_cfg ~= nil then
    name = self._item_cfg.name
  end
  return name
end

function M:_refresh_item_size_ui()
  local size_x, size_z = 0, 0
  local entity_cfg = self._item_cfg.idCfg.entityCfg
  if entity_cfg then
    size_x = math.min(entity_cfg.sizex, 2.0)
    size_z = math.min(entity_cfg.sizez, 2.0)
  end
  UIUtil.set_text(self._txt_area, string.format("%s%s%s", TextMapFormatUtil.FormatDecimal(size_x, 1), TextMapFormatUtil.GetMultiplySign(), TextMapFormatUtil.FormatDecimal(size_z, 1)))
  self._trans_balk:SetLocalScale(size_x, size_z, 1)
end

function M:_refresh_sell_title_ui()
  if is_null(self._obj_sell_title) then
    return
  end
  UIUtil.set_active(self._obj_sell_title, self._item_info_type == item_module.item_info_type.sell)
  if self._item_info_type == item_module.item_info_type.sell then
    UIUtil.set_text(self._txt_sell_price, TextMapFormatUtil.FormatInteger(self._item_cfg.price))
  end
end

function M:_load_madel()
  local asset_path = ""
  local item_id
  if item_module:item_is_recipe(self._item_cfg.id) then
    local recipe_id = -1
    if self._item_data then
      recipe_id = self._item_cfg.id
    end
    if recipe_id and -1 < recipe_id then
      local recipe_cfg = recipe_module:get_recipe_cfg_by_id(recipe_id)
      item_id = recipe_cfg.itemid
    end
  else
    item_id = self._item_cfg.id
  end
  if item_id == 20003 then
    asset_path = "Item/1_Tool/20003_Item_1tool_fishploeDrop"
  else
    asset_path = item_module:get_item_model_path(item_id)
  end
  if asset_path == nil or asset_path == "" then
    return
  end
  ModelPreviewManagerIns:show_item_by_id(UIUtil.find_rect_trans(self._raw_item_icon), item_id, nil, {
    view_name = self.__cname
  })
end

function M:_set_cam(item_info_pos_data)
  if item_info_pos_data then
    local offset_vec3 = Vector3(item_info_pos_data.posOffset[0], item_info_pos_data.posOffset[1], item_info_pos_data.posOffset[2])
    local obj_rotate = Vector3(item_info_pos_data.objRotate[0], item_info_pos_data.objRotate[1], item_info_pos_data.objRotate[2])
    RTManagerInstance:set_cam(item_info_pos_data.dis, offset_vec3, item_info_pos_data.angle, obj_rotate, item_info_pos_data.useObjCenter, nil)
  end
end

function M:hide()
  if self._is_close then
    return
  end
  self._is_close = true
  self:set_active(false)
  ModelPreviewManagerIns:hide()
end

return M
