local M = {}
local service_type_titles = {
  [1] = "MiTai_ServiceType_1",
  [2] = "MiTai_ServiceType_2"
}
M._instantiated_objects = {}
M.housetype_titles = {
  [1] = "MiTai_HouseType_PlayerHouse",
  [2] = "MiTai_HouseType_NpcHouse",
  [3] = "MiTai_HouseType_PublicBuilding"
}
local arabic_to_chinese = {
  [0] = "零",
  [1] = "一",
  [2] = "二",
  [3] = "三",
  [4] = "四",
  [5] = "五",
  [6] = "六",
  [7] = "七",
  [8] = "八",
  [9] = "九"
}
local units = {
  "",
  "十",
  "百",
  "千",
  "万",
  "亿"
}

function M.set_discount_visibility(trans_discount, img_discount, house_order, load_proxy)
  local discount_cfg_table = ExcelDataUtil.get_table(typeof(BHouseDiscountCfg)) or {}
  local discount_cfg
  if discount_cfg_table then
    for _, cfg in pairs(discount_cfg_table) do
      if cfg.serverid == house_order.Id then
        discount_cfg = cfg
        break
      end
    end
  end
  if house_order.ReleasedOrder == nil and discount_cfg then
    UIUtil.set_active(trans_discount, true)
    UIUtil.set_image(img_discount, discount_cfg.discounticon, load_proxy)
  else
    UIUtil.set_active(trans_discount, false)
  end
end

function M.get_discount_id(house_order)
  local discount_id = 0
  if house_order.ReleasedOrder then
    discount_id = house_order.ReleasedOrder.DiscountId
  elseif house_order.UnlockOrder then
    discount_id = house_order.UnlockOrder.DiscountId
  elseif house_order.DepositingOrder then
    discount_id = house_order.DepositingOrder.DiscountId
  end
  return discount_id
end

function M.parse_material(house_order, use_order_cost)
  local house_cfg = ExcelDataUtil.get_value(typeof(BHouseServerCfg), house_order.Id)
  if not house_cfg then
    return {}
  end
  local material_pool_id = use_order_cost and house_cfg.ordercostmaterialpoolid or house_cfg.materialpoolid
  local discount_id = use_order_cost and M.get_discount_id(house_order) or 0
  return M.parse_material_by_pool_id(material_pool_id, discount_id)
end

function M.parse_material_by_pool_id(material_pool_id, discount_id)
  local materials = {}
  local material_pool_cfg = ExcelDataUtil.get_value(typeof(BMaterialRequirementCfg), material_pool_id)
  local original_materials = {}
  if material_pool_cfg then
    for _, mat in ipairs(list_to_table(material_pool_cfg)) do
      table.insert(original_materials, {
        mat_id = mat.itemconfigid,
        original_num = mat.min,
        discounted_num = nil
      })
    end
  end
  if discount_id and 0 < discount_id then
    local discount_material_pool_cfg = ExcelDataUtil.get_value(typeof(BMaterialRequirementCfg), discount_id)
    if discount_material_pool_cfg then
      for _, mat in ipairs(list_to_table(discount_material_pool_cfg)) do
        for _, material in ipairs(original_materials) do
          if material.mat_id == mat.itemconfigid then
            material.discounted_num = material.original_num - mat.min
            break
          end
        end
      end
    end
  end
  return original_materials
end

function M.update_material_entries(pools, active_entries, order, trans_mat_item, trans_mat_parent, with_max_num, show_discount, load_proxy, bind_add_btn_callback, name_tip_btn_binder, use_order_cost, item_big_pools, item_big_entries, trans_item_big, trans_item_big_parent, btn_closearea)
  M.clear_and_recycle_entries(pools, active_entries)
  if item_big_pools and item_big_entries then
    M.clear_and_recycle_entries(item_big_pools, item_big_entries)
  end
  local materials = M.parse_material(order, use_order_cost)
  local currency_materials = {}
  local non_currency_materials = {}
  for _, material in ipairs(materials) do
    if item_module:is_virtual_item(material.mat_id) then
      table.insert(currency_materials, material)
    else
      table.insert(non_currency_materials, material)
    end
  end
  local sorted_materials = {}
  for _, material in ipairs(non_currency_materials) do
    table.insert(sorted_materials, material)
  end
  for _, material in ipairs(currency_materials) do
    table.insert(sorted_materials, material)
  end
  UIUtil.set_active(trans_mat_parent, 0 < #sorted_materials)
  if #sorted_materials == 0 then
    return
  end
  local house_cfg = ExcelDataUtil.get_value(typeof(BHouseServerCfg), order.Id)
  local deposit_mat_dic = {}
  if with_max_num then
    if order.DepositingOrder then
      deposit_mat_dic = dic_to_table(order.DepositingOrder.DepositMaterialsMap)
    elseif order.UnlockOrder and order.UnlockOrder.PurchaseSavedItemMap then
      deposit_mat_dic = dic_to_table(order.UnlockOrder.PurchaseSavedItemMap)
      if house_cfg and house_cfg.housetype == 2 then
        for _, material in ipairs(sorted_materials) do
          local saved_amount = deposit_mat_dic[material.mat_id] or 0
          local player_amount = M.get_player_material_count(material.mat_id)
          deposit_mat_dic[material.mat_id] = saved_amount + player_amount
        end
      end
    end
  end
  for _, material in ipairs(sorted_materials) do
    local item_cfg = ExcelDataUtil.get_value(typeof(BItemCfg), material.mat_id)
    if item_cfg then
      do
        local item_entry
        if not item_module:is_virtual_item(material.mat_id) and item_big_pools and item_big_entries and trans_item_big and trans_item_big_parent then
          item_entry = M.add_entry(item_big_pools, item_big_entries, trans_item_big, trans_item_big_parent)
        else
          item_entry = M.add_entry(pools, active_entries, trans_mat_item, trans_mat_parent)
        end
        local item_binder = UIUtil.get_mono_binder_field(item_entry)
        local real_num = material.discounted_num and material.discounted_num or material.original_num
        if with_max_num then
          local deposited_num = deposit_mat_dic[material.mat_id] or 0
          local is_satisfied = deposited_num == real_num
          UIUtil.set_active(item_binder._txt_num, not is_satisfied)
          UIUtil.set_active(item_binder._txt_max_num, not is_satisfied)
          UIUtil.set_active(item_binder._txt_num_satisfied, is_satisfied)
          UIUtil.set_active(item_binder._txt_max_num_satisfied, is_satisfied)
          if show_discount and material.discounted_num then
            if is_satisfied then
              UIUtil.set_text(item_binder._txt_num_satisfied, tostring(deposited_num))
              UIUtil.set_text(item_binder._txt_max_num_satisfied, string.format("/<s>%d</s> %d", material.original_num, material.discounted_num))
            else
              UIUtil.set_text(item_binder._txt_num, tostring(deposited_num))
              UIUtil.set_text(item_binder._txt_max_num, string.format("/<s>%d</s> %d", material.original_num, material.discounted_num))
            end
          elseif is_satisfied then
            UIUtil.set_text(item_binder._txt_num_satisfied, tostring(deposited_num))
            UIUtil.set_text(item_binder._txt_max_num_satisfied, "/" .. tostring(real_num))
          else
            UIUtil.set_text(item_binder._txt_num, tostring(deposited_num))
            UIUtil.set_text(item_binder._txt_max_num, "/" .. tostring(real_num))
          end
          if bind_add_btn_callback then
            UIUtil.set_active(item_binder._trans_btn_add, real_num > deposited_num)
            if real_num > deposited_num then
              bind_add_btn_callback(item_binder._btn_add, material.mat_id, real_num - deposited_num)
            end
          end
        elseif show_discount and material.discounted_num then
          UIUtil.set_text(item_binder._txt_num, string.format("<s>%d</s> %d", material.original_num, material.discounted_num))
        else
          UIUtil.set_text(item_binder._txt_num, tostring(real_num))
        end
        UIUtil.set_image(item_binder._img_icon, item_cfg.icon, load_proxy)
        if name_tip_btn_binder then
          local close_area = btn_closearea or item_binder._btn_closearea
          UIUtil.set_active(item_binder._trans_name_tip, false)
          name_tip_btn_binder(item_binder._btn_name_tip, function()
            UIUtil.set_active(item_binder._trans_name_tip, true)
            UIUtil.set_active(close_area, true)
            UIUtil.set_text(item_binder._txt_name_tip, item_cfg.name)
            name_tip_btn_binder(close_area, function()
              UIUtil.set_active(item_binder._trans_name_tip, false)
              UIUtil.set_active(close_area, false)
            end)
          end)
        end
        if item_big_pools and item_big_entries and trans_item_big and trans_item_big_parent then
          UIUtil.set_active(trans_mat_parent, 0 < #currency_materials)
        end
        if not_null(item_binder._txt_get_tip) then
          if house_cfg and house_cfg.textid_descblueprint then
            UIUtil.set_text(item_binder._txt_get_tip, house_cfg.descblueprint)
            UIUtil.set_active(item_binder._txt_get_tip, true)
          else
            UIUtil.set_active(item_binder._txt_get_tip, false)
          end
        end
      end
    end
  end
  LayoutRebuilder.ForceRebuildLayoutImmediate(trans_mat_parent)
end

function M.are_all_mat_reqs_satisfied(house_order)
  if not house_order.DepositingOrder then
    return true
  end
  local materials = M.parse_material(house_order)
  local deposit_mat_dic = dic_to_table(house_order.DepositingOrder.DepositMaterialsMap)
  for _, material in ipairs(materials) do
    local required_num = material.discounted_num or material.original_num
    local deposited_num = deposit_mat_dic[material.mat_id] or 0
    if required_num > deposited_num then
      return false
    end
  end
  return true
end

function M.set_house_icon(img, house_cfg, load_proxy)
  UIUtil.set_image(img, house_cfg.iconasset, load_proxy)
end

function M.get_npc_cfg(order)
  local house_group_cfg = ExcelDataUtil.get_value(typeof(BHouseGroupCfg), order.GroupId)
  if house_group_cfg and house_group_cfg.owner and house_group_cfg.owner > 0 then
    return ExcelDataUtil.get_value(typeof(BNpcCfg), house_group_cfg.owner)
  end
  return nil
end

function M.extract_file_name(full_path)
  local parts = lua_str_split(full_path, "/")
  return parts[#parts]
end

function M.set_npc_icon(img_icon_npc, trans_icon_npc, order, load_proxy)
  UIUtil.set_active(trans_icon_npc, false)
  local npc_cfg = M.get_npc_cfg(order)
  if npc_cfg then
    UIUtil.set_active(trans_icon_npc, true)
    UIUtil.set_image(img_icon_npc, npc_cfg.iconnamesmall, load_proxy)
  end
end

function M.add_entry(pool, active_entries, prefab_transform, parent_transform)
  local entry
  if 0 < #pool then
    entry = table.remove(pool)
  else
    entry = GameObject.Instantiate(prefab_transform.gameObject, parent_transform)
  end
  UIUtil.set_active(entry, true)
  entry.transform:SetSiblingIndex(parent_transform.childCount - 1)
  table.insert(active_entries, entry)
  return entry
end

function M.clear_and_recycle_entries(pool, active_entries)
  for _, entry in ipairs(active_entries) do
    entry.gameObject:SetActive(false)
    table.insert(pool, entry)
  end
  table.clear(active_entries)
end

function M.set_service_type_text(txt_title, house_cfg)
  local is_new_house = house_cfg.locatingtool == 1
  local service_type = 2
  if is_new_house then
    service_type = 1
  end
  UIUtil.set_text_by_id(txt_title, service_type_titles[service_type] or "")
end

function M.set_house_type_text(txt_title, housetype)
  UIUtil.set_text_by_id(txt_title, M.housetype_titles[housetype] or "")
end

function M.localize_multiply_sign(text)
  if not string.is_valid(text) then
    return text
  end
  return string.gsub(text, "%*", TextMapFormatUtil.GetMultiplySign())
end

function M.set_text_and_visibility(trans, txt, text_value)
  if string.is_valid(text_value) then
    UIUtil.set_active(trans, true)
    UIUtil.set_text(txt, text_value)
  else
    UIUtil.set_active(trans, false)
  end
end

function M.format_timestamp_to_date(timestamp)
  return TextMapFormatUtil.FormatDateMD(TimeUtil.GetUtcDateTimeFromUnixTimeSeconds(timestamp):ToLocalTime())
end

function M.truncate_unicode_string(str, n)
  local len = utf8.len(str)
  if len and n < len then
    local byte_pos = utf8.offset(str, -n)
    if byte_pos then
      return string.sub(str, 1, byte_pos - 1)
    end
  end
  return str
end

local function update_co_build_records_common(record_pool, active_records, co_build_records, trans_cobuildrecord, trans_cobuildrecordparent, max_show_num, format_record_text)
  M.clear_and_recycle_entries(record_pool, active_records)
  for i, record in ipairs(co_build_records) do
    if max_show_num and max_show_num < i then
      break
    end
    local record_entry = M.add_entry(record_pool, active_records, trans_cobuildrecord, trans_cobuildrecordparent)
    local record_binder = UIUtil.get_mono_binder_field(record_entry)
    local record_text = format_record_text(record)
    UIUtil.set_text(record_binder._txt_record, record_text)
  end
end

local function format_record_text(record)
  local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), record.NpcCfgId)
  local npc_icon_str = npc_cfg and string.format("<sprite name=\"%s\">", M.extract_file_name(npc_cfg.iconnamesmall)) or ""
  local npc_name = npc_cfg and npc_cfg.name or ""
  local record_text = UIUtil.get_text_by_id("MiTai_Record_Entry_Full", M.format_timestamp_to_date(record.CoBuildTimestamp), npc_icon_str, npc_name)
  for mat_id, mat_num in pairs(record.CoBuildMaterialMap) do
    local item_cfg = ExcelDataUtil.get_value(typeof(BItemCfg), mat_id)
    local mat_icon_name = item_cfg and string.format("<sprite name=\"%s\">", M.extract_file_name(item_cfg.icon)) or ""
    record_text = record_text .. UIUtil.get_text_by_id("MiTai_Record_Material_Amount", mat_icon_name, mat_num)
  end
  record_text = M.truncate_unicode_string(record_text, 2)
  return record_text
end

local function format_record_text_by_npc_id(record)
  local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), record.NpcCfgId)
  local npc_icon_str = npc_cfg and string.format("<sprite name=\"%s\">", M.extract_file_name(npc_cfg.iconnamesmall)) or ""
  local npc_name = npc_cfg and npc_cfg.name or ""
  local record_text = UIUtil.get_text_by_id("MiTai_Record_Entry_Simple", npc_icon_str, npc_name)
  for mat_id, mat_num in pairs(record.CoBuildMaterialMap) do
    local item_cfg = ExcelDataUtil.get_value(typeof(BItemCfg), mat_id)
    local mat_icon_name = item_cfg and string.format("<sprite name=\"%s\">", M.extract_file_name(item_cfg.icon)) or ""
    record_text = record_text .. UIUtil.get_text_by_id("MiTai_Record_Material_Amount", mat_icon_name, mat_num)
  end
  record_text = M.truncate_unicode_string(record_text, 2)
  return record_text
end

function M.update_co_build_records(record_pool, active_records, co_build_records, trans_cobuildrecord, trans_cobuildrecordparent, max_show_num)
  update_co_build_records_common(record_pool, active_records, co_build_records, trans_cobuildrecord, trans_cobuildrecordparent, max_show_num, format_record_text)
end

function M.update_co_build_records_by_npc_id(record_pool, active_records, co_build_records, trans_cobuildrecord, trans_cobuildrecordparent, max_show_num)
  update_co_build_records_common(record_pool, active_records, co_build_records, trans_cobuildrecord, trans_cobuildrecordparent, max_show_num, format_record_text_by_npc_id)
end

function M.arabic_to_chinese_number(num)
  local str_num = tostring(num)
  local len = #str_num
  local chinese_num = ""
  local zero_flag = false
  for i = 1, len do
    local digit = tonumber(str_num:sub(i, i))
    local unit_index = len - i + 1
    if digit == 0 then
      zero_flag = true
    else
      if zero_flag then
        chinese_num = chinese_num .. arabic_to_chinese[0]
        zero_flag = false
      end
      chinese_num = chinese_num .. arabic_to_chinese[digit] .. units[unit_index]
    end
  end
  chinese_num = chinese_num:gsub("零+$", "")
  chinese_num = chinese_num:gsub("一十", "十")
  return chinese_num
end

function M.calculate_days_till_completion(order, house_cfg)
  if not order.ConstructingOrder then
    return 0
  end
  local start_date = os.date("*t", order.ConstructingOrder.StartConstructionTimestamp)
  start_date.day = start_date.day + house_cfg.constructtime
  local completion_timestamp = os.time(start_date)
  return UIUtil.calculate_day_difference(TimeUtil.ServerUtcTimeSeconds, completion_timestamp)
end

function M.check_house_on_map(order)
  local exist_on_map = false
  if order.TargetEntityGuid > 0 then
    exist_on_map = true
    local house_cfg = ExcelDataUtil.get_value(typeof(BHouseServerCfg), order.Id)
    if house_cfg.housetype == 2 then
      local house_group_cfg = ExcelDataUtil.get_value(typeof(BHouseGroupCfg), house_cfg.groupid)
      if house_group_cfg and house_group_cfg.owner and 0 < house_group_cfg.owner then
        local npc_invitation_data = CsNpcInvitationModuleUtil.GetInvitationData(house_group_cfg.owner)
        if npc_invitation_data and not_null(CsNpcInvitationModuleUtil.InvitationStatus) and npc_invitation_data.Status ~= CsNpcInvitationModuleUtil.InvitationStatus.SettledOnIsland then
          return false
        end
      end
    end
  end
  return exist_on_map
end

function M.clear_and_load_features(pool, active_entries, trans_feature_entry, trans_feature_parent, descother)
  M.clear_and_recycle_entries(pool, active_entries)
  local features = lua_str_split(descother, ";", false)
  if #features == 0 then
    UIUtil.set_active(trans_feature_parent, false)
  else
    UIUtil.set_active(trans_feature_parent, true)
    for _, feature in ipairs(features) do
      local feature_entry = M.add_entry(pool, active_entries, trans_feature_entry, trans_feature_parent)
      local feature_binder = UIUtil.get_mono_binder_field(feature_entry)
      UIUtil.set_text(feature_binder._txt_feature, feature)
    end
  end
end

function M.format_timestamp(timestamp)
  local date_time = TimeUtil.ChangeServerUtcTimeToServerLocalTime(timestamp)
  return TextMapFormatUtil.FormatDateYMD(date_time)
end

function M.group_co_build_records_by_date(co_build_records)
  local grouped_records = {}
  for _, record in ipairs(co_build_records) do
    local date = os.date("%Y%m%d", record.CoBuildTimestamp)
    if not grouped_records[date] then
      grouped_records[date] = {}
    end
    table.insert(grouped_records[date], record)
  end
  return grouped_records
end

function M.update_co_build_records_new(record_pool, date_pool, active_records, active_dates, grouped_records, trans_record_list, trans_record_entry, trans_date, load_proxy)
  UIUtil.set_active(trans_record_entry, false)
  UIUtil.set_active(trans_date, false)
  M.clear_and_recycle_entries(record_pool, active_records)
  M.clear_and_recycle_entries(date_pool, active_dates)
  local sorted_dates = {}
  for date in pairs(grouped_records) do
    table.insert(sorted_dates, date)
  end
  table.sort(sorted_dates, function(a, b)
    return b < a
  end)
  for _, date in ipairs(sorted_dates) do
    local date_entry = M.add_entry(date_pool, active_dates, trans_date, trans_record_list)
    local date_binder = UIUtil.get_mono_binder_field(date_entry)
    local first_record = grouped_records[date][1]
    local date_text = first_record and TextMapFormatUtil.FormatDateYMD(TimeUtil.GetUtcDateTimeFromUnixTimeSeconds(first_record.CoBuildTimestamp):ToLocalTime()) or ""
    UIUtil.set_text(date_binder._txt_date, date_text)
    for _, record in ipairs(grouped_records[date]) do
      local record_entry = M.add_entry(record_pool, active_records, trans_record_entry, trans_record_list)
      M.set_co_build_record_entry_data(record_entry, record, load_proxy)
    end
  end
end

function M.set_co_build_record_entry_data(trans_record_entry, record, load_proxy)
  local binder = UIUtil.get_mono_binder_field(trans_record_entry)
  local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), record.NpcCfgId)
  if npc_cfg then
    UIUtil.set_image(binder._icon_npc, npc_cfg.iconnamesmall, load_proxy)
    binder._state_change_group:SetState(0)
  else
    binder._state_change_group:SetState(1)
  end
  local parent_trans = binder._trans_item.parent
  if not M._instantiated_objects[parent_trans] then
    M._instantiated_objects[parent_trans] = {}
  end
  for i = parent_trans.childCount - 1, 0, -1 do
    local child = parent_trans:GetChild(i)
    if child.gameObject ~= binder._trans_item.gameObject then
      local instance_id = child.gameObject:GetInstanceID()
      if M._instantiated_objects[parent_trans][instance_id] then
        GameObject.Destroy(child.gameObject)
        M._instantiated_objects[parent_trans][instance_id] = nil
      end
    end
  end
  for mat_id, mat_num in pairs(record.CoBuildMaterialMap) do
    local item_entry = GameObject.Instantiate(binder._trans_item.gameObject, parent_trans)
    local instance_id = item_entry:GetInstanceID()
    M._instantiated_objects[parent_trans][instance_id] = item_entry
    local item_binder_fields = UIUtil.get_mono_binder_field(item_entry)
    local binder = UIUtil.find_cmpt(item_entry.transform, nil, typeof(MonoViewBinder))
    local item_cfg = ExcelDataUtil.get_value(typeof(BItemCfg), mat_id)
    if item_cfg then
      UIUtil.set_image(item_binder_fields._img_icon, item_cfg.icon, load_proxy)
      UIUtil.set_text(item_binder_fields._txt_num, tostring(mat_num))
      UIUtil.set_text(item_binder_fields._txt_name_tip, item_cfg.name)
      UIUtil.set_active(item_binder_fields._trans_name_tip, false)
      M.bind_name_tip_button(binder, item_binder_fields)
    end
    UIUtil.set_active(item_entry, true)
  end
  UIUtil.set_active(binder._trans_item, false)
end

function M.bind_name_tip_button(binder, item_binder_fields)
  binder:BindViewCallback(item_binder_fields._btn_name_tip, function()
    UIUtil.set_active(item_binder_fields._trans_name_tip, true)
    UIUtil.set_active(item_binder_fields._btn_closearea, true)
    binder:BindViewCallback(item_binder_fields._btn_closearea, function()
      UIUtil.set_active(item_binder_fields._trans_name_tip, false)
      UIUtil.set_active(item_binder_fields._btn_closearea, false)
    end)
  end)
end

function M.is_saving_requirement_met(order)
  local house_cfg = ExcelDataUtil.get_value(typeof(BHouseServerCfg), order.Id)
  if not house_cfg then
    return false
  end
  local materials = M.parse_material(order, true)
  if #materials == 0 then
    return true
  end
  local all_met = true
  for _, material in ipairs(materials) do
    local required_coin = material.discounted_num and material.discounted_num or material.original_num
    local saved_coin = 0
    if order.UnlockOrder and order.UnlockOrder.PurchaseSavedItemMap and order.UnlockOrder.PurchaseSavedItemMap:ContainsKey(material.mat_id) then
      saved_coin = order.UnlockOrder.PurchaseSavedItemMap[material.mat_id]
    end
    if house_cfg.housetype == 2 and required_coin > saved_coin then
      local player_has = M.get_player_material_count(material.mat_id)
      saved_coin = saved_coin + player_has
    end
    if required_coin > saved_coin then
      all_met = false
    end
  end
  return all_met
end

function M.get_player_material_count(mat_id)
  if item_module:is_virtual_item(mat_id) then
    return math.max(CsPacketModuleUtil.GetCoinCountById(mat_id), 0)
  else
    return back_bag_module:get_item_num(mat_id)
  end
end

function M.get_coin_name(mat_id)
  local item_cfg = ExcelDataUtil.get_value(typeof(BItemCfg), mat_id)
  return item_cfg and item_cfg.name or ""
end

return M
