item_module = item_module or {}

function item_module:set_item_icon_sprite(img, img_path, proxy, img_prismatic)
  if not string.is_valid(img_path) then
    return
  end
  if is_null(proxy) then
    Logger.LogError("item icon sprite load proxy is null!")
    return
  end
  local sprite = proxy:LoadSprite(img_path)
  if is_null(sprite) then
    return
  end
  if not is_null(img) then
    img.sprite = sprite
  end
  if not is_null(img_prismatic) then
    img_prismatic.sprite = sprite
  end
end

function item_module:set_item_icon_with_prismatic(img, item_id, item_cfg, server_data, proxy, img_prismatic)
  local img_path = ""
  if item_cfg then
    img_path = item_cfg.icon
  else
    local cfg = item_module:get_cfg_by_id(item_id)
    if cfg == nil or cfg.icon == nil or cfg.icon == "" then
      Logger.LogError("item id:" .. tostring(item_id) .. ",icon is null!")
      return
    end
    img_path = cfg.icon
  end
  if item_module:is_npc_photo_by_server_data(server_data) then
    img_path = self:get_npc_photo_img_path(server_data)
  end
  item_module:set_item_icon_sprite(img, img_path, proxy, img_prismatic)
end

function item_module:set_item_big_icon_with_prismatic(img, item_id, item_cfg, proxy, img_prismatic)
  local cfg = item_cfg or item_module:get_cfg_by_id(item_id)
  if is_null(cfg) then
    return
  end
  item_module:set_item_icon_sprite(img, cfg.tooltableicon, proxy, img_prismatic)
end

function item_module:set_item_icon(img, item_id, item_cfg, server_data, proxy)
  local img_path = ""
  if item_cfg then
    img_path = item_cfg.icon
  else
    local cfg = item_module:get_cfg_by_id(item_id)
    if cfg.icon == nil or cfg.icon == "" then
      Logger.LogError("item id:" .. item_id .. ",icon is null!")
      return
    end
    img_path = cfg.icon
  end
  if item_module:is_npc_photo_by_server_data(server_data) then
    img_path = self:get_npc_photo_img_path(server_data)
  end
  UIUtil.set_image(img, img_path, proxy)
end

function item_module:set_item_icon_no_server_data(img, item_id, item_cfg, proxy)
  local img_path = ""
  if item_cfg then
    img_path = item_cfg.icon
  else
    local cfg = item_module:get_cfg_by_id(item_id)
    if cfg.icon == nil or cfg.icon == "" then
      Logger.LogError("item id:" .. item_id .. ",icon is null!")
      return
    end
    img_path = cfg.icon
  end
  UIUtil.set_image(img, img_path, proxy)
end

function item_module:get_item_icon(item_id)
  if not item_id or item_id == 0 then
    return nil
  end
  local cfg = item_module:get_cfg_by_id(item_id)
  if cfg.icon == nil or cfg.icon == "" then
    Logger.LogError("item id:" .. item_id .. ",icon is null!")
    return
  end
  return cfg.icon
end

function item_module:get_item_big_icon(item_id)
  if not item_id and item_id == 0 then
    return nil
  end
  local cfg = item_module:get_cfg_by_id(item_id)
  if cfg.tooltableicon == nil or cfg.tooltableicon == "" then
    Logger.LogError("item id:" .. item_id .. ",tooltableicon is null!")
    return
  end
  return cfg.tooltableicon
end

function item_module:get_npc_photo_img_path(server_data)
  if is_null(server_data) then
    return ""
  end
  if is_null(server_data.Photo) then
    return ""
  end
  local photo_cfg
  if not is_null(photo_cfg) then
    return photo_cfg.iconpath
  end
  return ""
end

function item_module:set_item_name(txt, item_id, server_data, color)
  if is_null(txt) then
    Logger.LogError("item id:" .. item_id .. ",txt is null!")
    return
  end
  local item_name = item_module:get_item_name_by_id(item_id, server_data)
  UIUtil.set_text(txt, item_name, color)
end

function item_module:set_item_name_and_color(txt, item_id, server_data, mode)
  if is_null(txt) then
    Logger.LogError("item id:" .. item_id .. ",txt is null!")
    return
  end
  local item_name = item_module:get_item_name_by_id(item_id, server_data)
  local quality = item_module:get_item_quality_by_id(item_id) or 0
  local color = ColorUtil.get_item_quality_color(quality, mode)
  UIUtil.set_text(txt, item_name, color)
end

function item_module:set_item_color(txt, item_id, rainbow_group, mode)
  if is_null(txt) then
    Logger.LogError("item id:" .. item_id .. ",txt is null!")
    return
  end
  local quality = item_module:get_item_quality_by_id(item_id) or 0
  local color = ColorUtil.get_item_quality_color(quality, mode)
  local is_rainbow = quality == item_module.item_quality.rainbow
  if not_null(rainbow_group) then
    rainbow_group:SetState(is_rainbow and 1 or 0)
  end
  if is_rainbow then
    color = ColorUtil.C.default
  end
  UIUtil.set_text_color(txt, color)
end

function item_module:set_item_big_icon(img, item_id, item_cfg, proxy)
  if item_cfg then
    UIUtil.set_image(img, item_cfg.tooltableicon, proxy)
    return
  end
  local cfg = item_module:get_cfg_by_id(item_id)
  if cfg.tooltableicon == nil or cfg.tooltableicon == "" then
    Logger.LogError("item id:" .. item_id .. ",tooltableicon is null!")
    return
  end
  UIUtil.set_image(img, cfg.tooltableicon, proxy)
end

function item_module:set_item_big_icon_or_icon(img, item_id, proxy)
  if is_null(img) then
    return
  end
  local cfg = item_module:get_cfg_by_id(item_id)
  if is_null(cfg) then
    Logger.LogError("item id:" .. tostring(item_id) .. ",cfg is null!")
    return
  end
  local img_path = string.is_valid(cfg.tooltableicon) and cfg.tooltableicon or cfg.icon
  if not string.is_valid(img_path) then
    Logger.LogError("item id:" .. tostring(item_id) .. ",tooltableicon and icon are null!")
    return
  end
  UIUtil.set_image(img, img_path, proxy)
end

function item_module:set_cooking_recipe_card(img, cfg_id, load_proxy)
end

function item_module:set_recipe_card(img, cfg_id, load_proxy)
  local recipe_cfg = recipe_module:get_recipe_cfg_by_id(cfg_id)
  if is_null(recipe_cfg) then
    Logger.LogError("配方数据错误, 无效配方ID! id = " .. cfg_id)
    return
  else
    local group_cfg = recipe_module:get_group_cfg_by_recipe_cfg(recipe_cfg)
    local card_path = not is_null(group_cfg) and string.is_valid(group_cfg.itemcardpath) and group_cfg.itemcardpath or recipe_cfg.itemcardpath
    UIUtil.set_image(img, card_path, load_proxy)
  end
end

function item_module:set_appearance_unlock_card(img, cfg_id, load_proxy)
  local unlock_cfg = ExcelDataUtil.get_value(typeof(BColorUnlockCfg), cfg_id)
  if is_null(unlock_cfg) then
    Logger.LogError("换装解锁数据错误, 无效ID! id = " .. cfg_id)
    return
  elseif string.is_valid(unlock_cfg.unlockcardasset) then
    UIUtil.set_image(img, string.format("UISprite/Load/Appearance/%s", unlock_cfg.unlockcardasset), load_proxy)
  end
end

function item_module:set_appearance_unlock_icon(img, item_id, load_proxy)
  if item_module:is_appearance_color_unlock_card(item_id) then
    item_module:set_appearance_unlock_image_and_color(img, item_id, load_proxy)
    return false
  end
  return true
end

function item_module:set_appearance_unlock_image_and_color(img, cfg_id, load_proxy)
  if not_null(img) then
    UIUtil.set_image(img, "UISprite/Load/Appearance/Icon_Appearance_Unlock_ColorCard_Inner", load_proxy)
    self:set_appearance_unlock_color(img, cfg_id)
  end
end

function item_module:set_appearance_unlock_color(img, cfg_id)
  local unlock_color_cfg = ExcelDataUtil.get_value(typeof(BColorUnlockCfg), cfg_id)
  if is_null(unlock_color_cfg) then
    Logger.LogError("颜色解锁数据错误, 无效ID! id = " .. cfg_id)
    UIUtil.set_image_color(img, Color(1, 1, 1, 1))
    return
  end
  if string.is_valid(unlock_color_cfg.colorgroupid) then
    local group_id = tonumber(unlock_color_cfg.colorgroupid)
    local color_block_id_lst = CsDyeingModuleUtil.GetColorBlockIdsByGroupId(group_id)
    local color_block_id_tb = list_to_table(color_block_id_lst)
    if color_block_id_tb[1] ~= nil then
      local color = CsDyeingModuleUtil.GetDisplayColorByColorBlockId(color_block_id_tb[1])
      UIUtil.set_image_color(img, color)
      return
    end
  end
  UIUtil.set_image_color(img, Color(1, 1, 1, 1))
end

function item_module:get_item_photo_image_path(cfg_id)
  if not cfg_id or cfg_id == 0 then
    return ""
  end
  local pic_cfg = ExcelDataUtil.get_value(typeof(BPictureItemPathCfg), cfg_id)
  if is_null(pic_cfg) then
    return ""
  end
  return pic_cfg.picpath or ""
end

function item_module:open_photo_look_page(sprite)
  UIManagerInstance:open("UI/Photography/PhotoLookPage", sprite)
end

function item_module:open_leaflet_page()
  UIManagerInstance:open("UI/Item/LeafletPage")
end

function item_module:set_tool_icon_mat_by_durable(img, make_id, proxy)
  if is_null(img) then
    Logger.LogError("image组件为空!!!  make_id = " .. make_id)
    return
  end
  local durable = back_bag_module:get_item_durable_by_make_id(make_id)
  local mat
  if durable == 0 and 0 < make_id then
    mat = UIUtil.get_material("Materials/UIMaterials/mat_ui_tool_damage", proxy)
  else
    mat = nil
  end
  UIUtil.set_image_material(img, mat)
end

function item_module:set_item_icon_by_cls(cls, item_id, load_proxy, item_data, is_big)
  if is_null(cls) then
    return
  end
  local cfg = item_module:get_cfg_by_id(item_id)
  if cfg == nil then
    return
  end
  local icon_style = 0
  local set_icon = true
  if item_module:item_is_recipe(item_id) then
    icon_style = 1
    item_module:set_recipe_card(cls._img_bg, item_id, load_proxy)
  elseif item_module:item_is_cooking_recipe(item_id) then
    icon_style = 2
    item_module:set_cooking_recipe_card(cls._img_bg, item_id, load_proxy)
  elseif item_module:is_unlock_appearance_card(item_id) then
    icon_style = 3
    item_module:set_appearance_unlock_card(cls._img_bg, item_id, load_proxy)
    set_icon = item_module:set_appearance_unlock_icon(cls._img_icon, item_id, load_proxy)
  end
  cls._ui_change_group_icon:SetState(icon_style)
  if set_icon then
    if is_big then
      UIUtil.set_image_color(cls._img_icon, Color(1, 1, 1, 1))
      item_module:set_item_big_icon(cls._img_icon, 0, cfg, load_proxy)
    else
      UIUtil.set_image_color(cls._img_icon, Color(1, 1, 1, 1))
      item_module:set_item_icon(cls._img_icon, 0, cfg, item_data, load_proxy)
    end
  end
end

function item_module:init_item_cls(trans, quality_ui_type)
  local cls
  if is_null(trans) then
    Logger.LogError("初始化itemCls失败, prefab为空")
    return cls
  end
  cls = {
    trans = trans,
    go_crown_level = UIUtil.find_gameobject(trans, "img_crown_level"),
    obj_star = UIUtil.find_gameobject(trans, "obj_star"),
    trans_odd = UIUtil.find_rect_trans(trans, "obj_star/odd_star"),
    trans_even = UIUtil.find_rect_trans(trans, "obj_star/even_star"),
    img_quality = UIUtil.find_image(trans, "img_quality"),
    ui_state_group_quality = UIUtil.find_ui_state_group(trans, "ui_state_group_quality"),
    ui_state_group_num = UIUtil.find_ui_state_group(trans, "ui_state_group_num"),
    ui_state_group_npc_cloth = UIUtil.find_ui_state_group(trans, "ui_state_group_npc"),
    ui_state_group_lustrous = UIUtil.find_ui_state_group(trans, "ui_state_group_lustrous"),
    txt_num = UIUtil.find_text(trans, "Quality_Multiple/txt_num"),
    obj_countdown = UIUtil.find_gameobject(trans, "obj_countdown"),
    rect = UIUtil.find_rect_trans(trans),
    btn = UIUtil.find_button(trans),
    quality_ui_type = quality_ui_type or item_module.quality_ui_type.def
  }
  local trans_icon_mask = UIUtil.find_trans(trans, "img_icon_mask")
  if is_null(trans_icon_mask) then
    cls.img_icon = UIUtil.find_image(trans, "img_icon")
    cls.img_recipe_icon = UIUtil.find_image(trans, "img_recipe_icon")
    cls.img_recipe_bg = UIUtil.find_image(trans, "img_recipe_bg")
    cls.img_cooking_icon = UIUtil.find_image(trans, "img_cooking_icon")
    cls.img_cooking_bg = UIUtil.find_image(trans, "img_cooking_bg")
    cls.img_unlock_card_icon = UIUtil.find_image(trans, "img_unlock_card_icon")
    cls.img_unlock_card_bg = UIUtil.find_image(trans, "img_unlock_card_bg")
  else
    cls.img_icon = UIUtil.find_image(trans_icon_mask, "img_icon")
    cls.img_recipe_icon = UIUtil.find_image(trans_icon_mask, "img_recipe_icon")
    cls.img_recipe_bg = UIUtil.find_image(trans_icon_mask, "img_recipe_bg")
    cls.img_cooking_icon = UIUtil.find_image(trans_icon_mask, "img_cooking_icon")
    cls.img_cooking_bg = UIUtil.find_image(trans_icon_mask, "img_cooking_bg")
    cls.img_unlock_card_icon = UIUtil.find_image(trans_icon_mask, "img_unlock_card_icon")
    cls.img_unlock_card_bg = UIUtil.find_image(trans_icon_mask, "img_unlock_card_bg")
  end
  if not is_null(cls.trans_odd) then
    cls.odd_star = {}
    cls.even_star = {}
    local odd_star_num = cls.trans_odd.childCount
    local even_star_num = cls.trans_even.childCount
    local max_num = math.max(odd_star_num, even_star_num)
    for i = 1, max_num do
      if i <= odd_star_num then
        table.insert(cls.odd_star, cls.trans_odd:GetChild(i - 1))
      end
      if i <= even_star_num then
        table.insert(cls.even_star, cls.trans_even:GetChild(i - 1))
      end
    end
  end
  return cls
end

function item_module:set_item_cls(cls, cfg_id, num, load_proxy, item_data, is_big)
  UIUtil.set_active(cls.trans, cfg_id and 0 < cfg_id)
  if cfg_id == nil or cfg_id <= 0 then
    return
  end
  local cfg = item_module:get_cfg_by_id(cfg_id)
  if cfg == nil then
    return
  end
  local icon_ui
  local is_show_recipe_ui = not is_null(cls.img_recipe_icon) and item_module:item_is_recipe(cfg_id)
  local is_show_cooking_ui = not is_null(cls.img_cooking_icon) and item_module:item_is_cooking_recipe(cfg_id)
  local is_show_unlock_card_ui = not is_null(cls.img_unlock_card_icon) and item_module:is_appearance_color_unlock_card(cfg_id)
  if is_show_recipe_ui then
    icon_ui = cls.img_recipe_icon
    item_module:set_recipe_card(cls.img_recipe_bg, cfg_id, load_proxy)
  elseif is_show_cooking_ui then
    icon_ui = cls.img_cooking_icon
    item_module:set_cooking_recipe_card(cls.img_cooking_bg, cfg_id, load_proxy)
  elseif is_show_unlock_card_ui then
    icon_ui = cls.img_icon
    item_module:set_appearance_unlock_card(cls.img_unlock_card_bg, cfg_id, load_proxy)
    item_module:set_appearance_unlock_color(cls.img_unlock_card_icon, cfg_id)
  else
    icon_ui = cls.img_icon
  end
  if not is_null(cls.img_recipe_icon) then
    UIUtil.set_active(cls.img_recipe_icon, is_show_recipe_ui)
    UIUtil.set_active(cls.img_recipe_bg, is_show_recipe_ui)
  end
  if not is_null(cls.img_cooking_icon) then
    UIUtil.set_active(cls.img_cooking_icon, is_show_cooking_ui)
    UIUtil.set_active(cls.img_cooking_bg, is_show_cooking_ui)
  end
  if not is_null(cls.img_unlock_card_icon) then
    UIUtil.set_active(cls.img_unlock_card_bg, is_show_unlock_card_ui)
    UIUtil.set_active(cls.img_unlock_card_icon, is_show_unlock_card_ui)
  end
  UIUtil.set_active(cls.img_icon, not is_show_recipe_ui and not is_show_cooking_ui and not is_show_unlock_card_ui)
  if is_big then
    item_module:set_item_big_icon(icon_ui, 0, cfg, load_proxy)
  else
    item_module:set_item_icon(icon_ui, 0, cfg, item_data, load_proxy)
  end
  if not is_null(cls.img_quality) then
    item_module:set_item_quality_by_id(cls.img_quality, cfg_id, load_proxy, cls.quality_ui_type)
  end
  if not is_null(cls.ui_state_group_quality) then
    cls.ui_state_group_quality:SetState(cfg.rank)
  end
  if not_null(cls.obj_countdown) then
    local is_activity_limit = not_null(item_data) and item_data.ActivityId ~= nil and 0 < item_data.ActivityId
    local is_show_countdown = is_activity_limit or item_module:is_time_limit_item(0, cfg)
    UIUtil.set_active(cls.obj_countdown, is_show_countdown)
  end
  if not_null(cls.ui_state_group_npc_cloth) then
    local is_npc_cloth = item_module:is_npc_cloth(cfg_id)
    cls.ui_state_group_npc_cloth:SetState(is_npc_cloth and 1 or 0)
  end
  if not_null(cls.ui_state_group_lustrous) then
    cls.ui_state_group_lustrous:SetState(item_module:is_lustrous(item_data) and 1 or 0)
  end
  item_module:set_item_server_ui(cls, item_data)
  item_module:set_cls_num_ui(cls, num)
end

function item_module:set_item_cls_no_server_data(cls, cfg_id, num, load_proxy, is_big)
  UIUtil.set_active(cls.trans, cfg_id and 0 < cfg_id)
  if cfg_id == nil or cfg_id <= 0 then
    return
  end
  local cfg = item_module:get_cfg_by_id(cfg_id)
  if cfg == nil then
    return
  end
  local icon_ui
  local is_show_recipe_ui = not is_null(cls.img_recipe_icon) and item_module:item_is_recipe(cfg_id)
  local is_show_cooking_ui = not is_null(cls.img_cooking_icon) and item_module:item_is_cooking_recipe(cfg_id)
  local is_show_unlock_card_ui = not is_null(cls.img_unlock_card_icon) and item_module:is_appearance_color_unlock_card(cfg_id)
  if is_show_recipe_ui then
    icon_ui = cls.img_recipe_icon
    item_module:set_recipe_card(cls.img_recipe_bg, cfg_id, load_proxy)
  elseif is_show_cooking_ui then
    icon_ui = cls.img_cooking_icon
    item_module:set_cooking_recipe_card(cls.img_cooking_bg, cfg_id, load_proxy)
  elseif is_show_unlock_card_ui then
    icon_ui = cls.img_icon
    item_module:set_appearance_unlock_card(cls.img_unlock_card_bg, cfg_id, load_proxy)
    item_module:set_appearance_unlock_color(cls.img_unlock_card_icon, cfg_id)
  else
    icon_ui = cls.img_icon
  end
  if not is_null(cls.img_recipe_icon) then
    UIUtil.set_active(cls.img_recipe_icon, is_show_recipe_ui)
    UIUtil.set_active(cls.img_recipe_bg, is_show_recipe_ui)
  end
  if not is_null(cls.img_cooking_icon) then
    UIUtil.set_active(cls.img_cooking_icon, is_show_cooking_ui)
    UIUtil.set_active(cls.img_cooking_bg, is_show_cooking_ui)
  end
  if not is_null(cls.img_unlock_card_icon) then
    UIUtil.set_active(cls.img_unlock_card_bg, is_show_unlock_card_ui)
    UIUtil.set_active(cls.img_unlock_card_icon, is_show_unlock_card_ui)
  end
  UIUtil.set_active(cls.img_icon, not is_show_recipe_ui and not is_show_cooking_ui and not is_show_unlock_card_ui)
  if is_big then
    item_module:set_item_big_icon(icon_ui, 0, cfg, load_proxy)
  else
    item_module:set_item_icon_no_server_data(icon_ui, 0, cfg, load_proxy)
  end
  if not is_null(cls.img_quality) then
    item_module:set_item_quality_by_id(cls.img_quality, cfg_id, load_proxy, cls.quality_ui_type)
  end
  if not is_null(cls.ui_state_group_quality) then
    cls.ui_state_group_quality:SetState(cfg.rank)
  end
  item_module:set_cls_num_ui(cls, num)
end

function item_module:set_cls_num_ui(cls, min_num, max_num, is_show_num)
  min_num = min_num or 0
  max_num = max_num or 0
  is_show_num = is_show_num or false
  if not is_null(cls.ui_state_group_num) then
    if 1 < min_num or min_num < max_num or is_show_num then
      cls.ui_state_group_num:SetState(0)
    else
      cls.ui_state_group_num:SetState(1)
    end
  end
  if not is_show_num then
    if is_null(cls.txt_num) then
      return
    elseif min_num <= 1 and max_num <= 1 then
      UIUtil.set_active(cls.txt_num, false)
      return
    end
  end
  min_num = math.modf(min_num)
  max_num = math.modf(max_num)
  if min_num >= max_num then
    UIUtil.set_text(cls.txt_num, item_module:get_item_num_str(min_num))
  else
    UIUtil.set_text(cls.txt_num, string.format("%s~%s", item_module:get_item_num_str(min_num), item_module:get_item_num_str(max_num)))
  end
  UIUtil.set_active(cls.txt_num, true)
end

function item_module:get_item_num_str(num)
  num = math.modf(num or 0)
  return TextMapFormatUtil.FormatAbbreviation(num)
end

function item_module:set_item_quality_by_id(img, cfg_id, proxy, quality_ui_type)
  if cfg_id == nil or cfg_id <= 0 then
    return
  end
  local cfg = item_module:get_cfg_by_id(cfg_id)
  if cfg == nil then
    return
  end
  if quality_ui_type == item_module.quality_ui_type.shop then
    item_module:set_shop_item_quality(img, cfg.rank, proxy)
  elseif quality_ui_type == item_module.quality_ui_type.tv_shopping then
  elseif quality_ui_type == item_module.quality_ui_type.diy_handbook then
    item_module:set_diy_handbook_item_quality(img, cfg.rank, proxy)
  elseif quality_ui_type == item_module.quality_ui_type.cooking then
    item_module:set_cooking_quality(img, cfg.rank, proxy)
  else
    item_module:set_def_quality(img, cfg.rank, proxy)
  end
end

function item_module:set_def_quality(img, quality, proxy)
  if is_null(img) then
    Logger.LogError("品质背景不存在!!!")
    return
  end
  quality = quality or 0
  quality = quality + 1
  local path = item_module.def_item_quality_sprite[quality]
  if path == nil then
    path = item_module.def_item_quality_sprite[1]
  end
  UIUtil.set_image(img, path, proxy)
end

function item_module:set_diy_handbook_item_quality(img, quality, proxy)
  if is_null(img) then
    Logger.LogError("品质背景不存在!!!")
    return
  end
  quality = quality or 0
  quality = quality + 1
  local path = item_module.diy_handbook_item_quality_sprite[quality]
  if path == nil then
    path = item_module.diy_handbook_item_quality_sprite[1]
  end
  UIUtil.set_image(img, path, proxy)
end

function item_module:set_shop_item_quality(img, quality, proxy)
  if is_null(img) then
    Logger.LogError("品质背景不存在!!!")
    return
  end
  quality = quality or 0
  quality = quality + 1
  local path = item_module.shop_item_quality_sprite[quality]
  if path == nil then
    path = item_module.shop_item_quality_sprite[1]
  end
  UIUtil.set_image(img, path, proxy)
end

function item_module:set_cooking_quality(img, quality, proxy)
  if is_null(img) then
    Logger.LogError("品质背景不存在!!!")
    return
  end
  quality = quality or 0
  quality = quality + 1
  local path = item_module.cooking_bg_quality_sprite[quality]
  if path == nil then
    path = item_module.cooking_bg_quality_sprite[1]
  end
  UIUtil.set_image(img, path, proxy)
end

function item_module:set_item_server_ui(cls, item_data)
  if is_null(cls) or is_null(item_data) then
    return
  end
  local star_level = item_data.StarLevel
  if is_null(star_level) then
    return
  end
  local is_show_crown = item_module:is_show_crown(item_data.GUID, item_data)
  if not is_null(cls.go_crown_level) then
    UIUtil.set_active(cls.go_crown_level, is_show_crown)
  end
  local is_show_star = item_module:is_show_star(item_data.GUID, item_data)
  item_module:set_item_star_ui(cls, is_show_star and star_level or 0)
end

function item_module:set_item_star_ui(cls, star_level)
  if is_null(cls.trans_odd) then
    return
  end
  local show = star_level ~= nil and 0 < star_level
  local is_even = show and star_level % 2 == 0
  UIUtil.set_active(cls.trans_odd, show and not is_even)
  UIUtil.set_active(cls.trans_even, show and is_even)
  UIUtil.set_active(cls.obj_star, show)
  if show then
    local star_ui = is_even and cls.even_star or cls.odd_star
    for i, v in ipairs(star_ui) do
      UIUtil.set_active(v, i <= star_level)
    end
  end
end

function item_module:init_sort_item(trans)
  local cls = {
    trans = trans,
    trans_select_bg = UIUtil.find_trans(trans, "trans_select_bg"),
    txt_name = UIUtil.find_text(trans, "txt_name"),
    btn = UIUtil.find_button_ex(trans),
    toggle = UIUtil.find_toggle(trans)
  }
  return cls
end

function item_module:set_sort_item(cls, name_txt)
  UIUtil.set_text(cls.txt_name, name_txt)
end

function item_module:init_recipe_mat_item(trans)
  local cls = {
    trans = trans,
    item = item_module:init_item_cls(UIUtil.find_trans(trans, "trans_item/content"), item_module.quality_ui_type.def),
    txt_mat_name = UIUtil.find_text(trans, "txt_mat_name"),
    txt_need_num = UIUtil.find_text(trans, "txt_mat_neet_num")
  }
  return cls
end

function item_module:set_recipe_mat_item(cls, cfg, need_num, proxy)
  if cfg == nil then
    return
  end
  item_module:set_item_cls(cls.item, cfg.id, 0, proxy)
  UIUtil.set_text(cls.txt_mat_name, cfg.name)
  UIUtil.set_text(cls.txt_need_num, string.format("%s/%s", TextMapFormatUtil.FormatInteger(back_bag_module:get_item_num(cfg.id) or 0), TextMapFormatUtil.FormatInteger(need_num)))
end

function item_module:init_star_cls(trans)
  local cls = {
    trans = trans,
    trans_star = UIUtil.find_rect_trans(trans, "trans_star_parent"),
    trans_crown = UIUtil.find_rect_trans(trans, "obj_crown_level"),
    lst_stars = {}
  }
  for i = 1, cls.trans_star.childCount do
    table.insert(cls.lst_stars, cls.trans_star:GetChild(i - 1))
  end
  return cls
end

function item_module:set_star_cls(cls, item_data)
  local star_level = item_data.StarLevel
  if is_null(star_level) then
    return
  end
  local is_show_star = item_module:is_show_star(item_data.GUID, item_data)
  local is_show_crown = item_module:is_show_crown(item_data.GUID, item_data)
  UIUtil.set_active(cls.trans, is_show_star or is_show_crown)
  if cls.trans_crown then
    UIUtil.set_active(cls.trans_crown, is_show_crown)
  end
  UIUtil.set_active(cls.trans_star, is_show_star)
  if is_show_star then
    for i, v in ipairs(cls.lst_stars) do
      UIUtil.set_active(v, i <= star_level)
    end
  end
end

function item_module:_open_high_learn_info(item_id)
  UIManagerInstance:open("UI/Item/RecipeHighLearnInfo")
end

function item_module:_open_make_item_finish_info(item_id)
  recipe_module:close_recipe_info_page()
  item_module:set_cur_make_item_id(item_id)
  UIManagerInstance:open("UI/Item/MakeItemFinishInfo")
end

function item_module:_open_get_item_common_dialog(items)
  items = list_to_table(items)
  if #items <= 0 then
    return
  end
  item_module:open_get_item_common_dialog(items)
end

function item_module:_open_get_item_common_dialog_wait_close(items)
  items = list_to_table(items)
  if #items <= 0 then
    EventCenter.Broadcast(EventID.OnGetItemCommonDialogClosed)
    lua_event_module:send_event(lua_event_module.event_type.on_get_item_common_dialog_wait_close_closed)
    return
  end
  item_module:open_get_item_common_dialog(items, {
    after_close_callback = function()
      EventCenter.Broadcast(EventID.OnGetItemCommonDialogClosed)
      lua_event_module:send_event(lua_event_module.event_type.on_get_item_common_dialog_wait_close_closed)
    end
  })
end

function item_module:_open_npc_gift_reward_dialog(data)
  if is_null(data) then
    return
  end
  local npc_id = data.value2 or 0
  local reward_items = {}
  if not is_null(data.value1) then
    local proto_items = list_to_table(data.value1)
    for i = 1, #proto_items do
      local it = proto_items[i]
      table.insert(reward_items, {
        id = it.ConFigID,
        num = it.Count
      })
    end
  end
  if #reward_items <= 0 then
    return
  end
  local title, icon
  local npc_cfg = 0 < npc_id and npc_module:get_npc_cfg(npc_id) or nil
  if not is_null(npc_cfg) then
    title = npc_cfg.name
    if string.is_valid(npc_cfg.iconnamesmall) then
      icon = npc_cfg.iconnamesmall
    end
  end
  common_ui_module:show_reward_dialog(title, icon, reward_items)
end

function item_module:open_item_num_dialog(data)
  item_module:set_item_num_data(data)
  UIManagerInstance:open("UI/Item/ItemNumDialog")
end

function item_module:_can_show_item_info(cfg_id)
  if cfg_id == nil or cfg_id <= 0 then
    return false
  end
  return not_null(item_module:get_cfg_by_id(cfg_id))
end

function item_module:open_item_info_dialog(cfg_id, num, server_data, owner_info)
  if not item_module:_can_show_item_info(cfg_id) then
    return
  end
  local data = {
    cfg_id = cfg_id,
    num = num,
    server_data = server_data,
    owner_info = owner_info
  }
  local guid, target = UIManagerInstance:open("UI/Item/ItemInfoDialog", data)
  target:set_is_expire_item(false)
  return target
end

local GIFT_DETAILS_DIALOG_PATH = "UI/ConfirmView/CommonGiftDetailsDialog"
local TEXT_ID_SELECT_GIFT_PACK_PREVIEW = "CustomGiftPack_Preview"

function item_module:open_n_choose_k_box_preview(box_id, server_data)
  if box_id == nil or box_id <= 0 then
    return
  end
  local _, choose_k = item_module:get_n_choose_k_box_cfg(box_id)
  UIManagerInstance:open(GIFT_DETAILS_DIALOG_PATH, {
    items = item_module:get_n_choose_k_box_candidates(box_id),
    gift_item_id = box_id,
    title = item_module:get_item_name_by_id(box_id, server_data),
    content_desc = UIUtil.get_text_by_id(TEXT_ID_SELECT_GIFT_PACK_PREVIEW, choose_k),
    is_obtained_func = function(config_id)
      return item_module:is_item_obtain_once_obtained(config_id)
    end,
    view_only = true
  })
end

function item_module:get_random_box_items(use_cfg)
  local items = {}
  local pool_id = use_cfg ~= nil and tonumber(use_cfg.effectparams) or nil
  if pool_id == nil or pool_id <= 0 then
    return items
  end
  local pool_list = (ExcelDataUtil.get_table(typeof(BRandomPoolCfg)) or {})[pool_id]
  if pool_list == nil then
    Logger.LogWarning("[ItemUI] 随机池 " .. tostring(pool_id) .. " 在 BRandomPoolCfg 里找不到")
    return items
  end
  for _, cfg in ipairs(pool_list) do
    if item_module:get_cfg_by_id(cfg.configid) ~= nil then
      items[#items + 1] = {
        config_id = cfg.configid,
        num = cfg.num
      }
    end
  end
  table.sort(items, function(a, b)
    return item_module:get_cfg_by_id(a.config_id).rank > item_module:get_cfg_by_id(b.config_id).rank
  end)
  return items
end

function item_module:open_random_box_preview(box_id, use_cfg, server_data)
  UIManagerInstance:open(GIFT_DETAILS_DIALOG_PATH, {
    items = item_module:get_random_box_items(use_cfg),
    gift_item_id = box_id,
    title = item_module:get_item_name_by_id(box_id, server_data),
    content_desc = UIUtil.get_text_by_id("TVShopping_gift_random_desc"),
    view_only = true
  })
end

function item_module:open_gift_box_dialog(cfg_id, server_data)
  if cfg_id == nil or cfg_id <= 0 then
    return
  end
  local use_cfg = ExcelDataUtil.get_value(typeof(BItemUseCfg), cfg_id)
  if use_cfg ~= nil and use_cfg.effecttype == item_module.N_CHOOSE_K_EFFECT_TYPE then
    item_module:open_n_choose_k_box_preview(cfg_id, server_data)
    return
  end
  if use_cfg ~= nil and use_cfg.effecttype == item_module.RANDOM_BOX_EFFECT_TYPE then
    item_module:open_random_box_preview(cfg_id, use_cfg, server_data)
    return
  end
  UIManagerInstance:open("UI/GachaGiftBox/GachaGiftBoxDialog", {box_id = cfg_id})
end

function item_module:open_item_or_gift_info_dialog(cfg_id, num, server_data, owner_info)
  if cfg_id == nil or cfg_id <= 0 then
    return
  end
  if item_module:is_gift(cfg_id) then
    item_module:open_gift_box_dialog(cfg_id, server_data)
    return
  end
  return item_module:open_item_info_dialog(cfg_id, num, server_data, owner_info)
end

function item_module:open_item_info_dialog_by_data(data)
  if data == nil or not item_module:_can_show_item_info(data.cfg_id) then
    return
  end
  local guid, target = UIManagerInstance:open("UI/Item/ItemInfoDialog", data)
  target:set_is_expire_item(false)
  return target
end

function item_module:open_item_info_dialog_list(data_list, current_id)
  if data_list == nil or #data_list <= 0 then
    return
  end
  local valid_list = {}
  local added_cfg_ids = {}
  for _, data in ipairs(data_list) do
    if data ~= nil and not added_cfg_ids[data.cfg_id] and item_module:_can_show_item_info(data.cfg_id) then
      added_cfg_ids[data.cfg_id] = true
      valid_list[#valid_list + 1] = data
    end
  end
  if #valid_list <= 0 then
    return
  end
  if #valid_list == 1 then
    return item_module:open_item_info_dialog_by_data(valid_list[1])
  end
  local cur_index = 1
  if current_id ~= nil and 0 < current_id then
    for i, data in ipairs(valid_list) do
      if data.cfg_id == current_id then
        cur_index = i
        break
      end
    end
  end
  local cur_data = valid_list[cur_index]
  local data = {
    cfg_id = cur_data.cfg_id,
    num = cur_data.num,
    server_data = cur_data.server_data,
    owner_info = cur_data.owner_info,
    item_list = valid_list,
    cur_item_index = cur_index
  }
  local guid, target = UIManagerInstance:open("UI/Item/ItemInfoDialog", data)
  target:set_is_expire_item(false)
  return target
end

function item_module:open_bag_item_num_dialog(btn_yes_str, max_num, callback)
  local data = {
    max_num = max_num,
    callback = callback,
    btn_yes_str = btn_yes_str
  }
  UIManagerInstance:open("UI/Item/BagItemNumDialog", data)
end

function item_module:open_learn_recipe_finish_page()
  UIManagerInstance:open("UI/PacketView/LearnRecipeFinishDialog")
end

function item_module:open_item_info(data)
  UIManagerInstance:open("UI/Item/ItemInfo", data)
end

function item_module:open_get_item_common_dialog(items, options)
  options = options or {}
  local data = {
    items = items or {},
    title = options.title,
    title_text_id = options.title_text_id,
    icon = options.icon,
    tip = options.tip,
    tip_text_id = options.tip_text_id,
    callback = options.callback,
    after_close_callback = options.after_close_callback
  }
  return UIManagerInstance:open("UI/Item/GetItemCommonDialog", data)
end

function item_module:hide_item_info_by_trans(trans)
  lua_event_module:send_event(lua_event_module.event_type.hide_item_info, trans)
end

function item_module:init_lite_item_cls(trans)
  local cls = {
    trans = trans,
    img_bg = UIUtil.find_image(trans, "img_bg"),
    ui_state_group_quality = UIUtil.find_ui_state_group(trans, "state_group_quality"),
    state_group_interactable = UIUtil.find_ui_state_group(trans, "state_group_interactable"),
    state_group_npc_cloth = UIUtil.find_ui_state_group(trans, "state_group_npc"),
    img_icon = UIUtil.find_image(trans, "img_icon"),
    txt_num = UIUtil.find_text(trans, "txt_num"),
    img_recipe_icon = UIUtil.find_image(trans, "img_recipe_icon"),
    img_recipe_bg = UIUtil.find_image(trans, "img_recipe_bg")
  }
  return cls
end

function item_module:get_buffs_by_item(item)
  if is_null(item) or is_null(item.FoodExtension) then
    return ""
  end
  local all_recovery = item.FoodExtension and item.FoodExtension.AddStamina
  all_recovery = all_recovery or item_module:get_cfg_by_id(item.ConFigID).powerrecovery
  local effect_str = string.format(UIUtil.get_text_by_id("Cook_FoodEffect1"), math.floor(all_recovery))
  local buff_ids = list_to_table(item.FoodExtension.SelectedBuffIdList)
  for _, buff_id in ipairs(buff_ids) do
    local txt = player_module:get_buff_effect_text(buff_id)
    if string.is_valid(txt) then
      effect_str = string.format([[
%s
%s]], effect_str, txt)
    end
  end
  return effect_str
end

function item_module:get_buff_str_by_cook_recipe_id(cfg_id, cook_recipe_cfg, str)
  if is_null(cook_recipe_cfg) then
    cook_recipe_cfg = ExcelDataUtil.get_value(typeof(BCookRecipeCfg), cfg_id)
  end
  if is_null(cook_recipe_cfg) then
    return ""
  end
  local item_cfg = item_module:get_cfg_by_id(cook_recipe_cfg.itemid)
  local effect_str = string.format(UIUtil.get_text_by_id("Cook_FoodEffect1"), item_cfg.powerrecovery)
  local buff_ids = list_to_table(cook_recipe_cfg.BuffIds)
  if 0 < #buff_ids then
    if string.is_valid(str) then
      local first_buff_id = buff_ids[1]
      local buff_cfg = CsGameplayUtilitiesBuffUtil.GetBuffConfig(first_buff_id)
      if not_null(buff_cfg) and string.is_valid(buff_cfg.BuffName) then
        effect_str = string.format([[
%s
%s]], effect_str, string.format(str, buff_cfg.BuffName))
      end
    end
    for _, buff_id in ipairs(buff_ids) do
      if 0 < buff_id then
        local txt = player_module:get_buff_effect_text(buff_id)
        if string.is_valid(txt) then
          effect_str = string.format([[
%s
%s]], effect_str, txt)
        end
      end
    end
  end
  return effect_str
end

return item_module or {}
