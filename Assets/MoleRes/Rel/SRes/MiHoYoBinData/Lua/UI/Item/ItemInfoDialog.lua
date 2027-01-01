local M = G.Class("ItemInfoDialog", G.UIWindow)
local base = G.UIWindow
local NPC_CLOTH_SIZE_ITEM_CLS = "UI/NpcCloth/NpcClothSizeItem"
local ITEM_ACTIVITY_ONLY_PANEL_CLS = "UI/Item/ItemActivityOnlyPanel"
local COIN_ITEM_SELECT_PATH = "scale/node/img_select"
local max_countdown_update_time = 5
local SIZE_STATE_HEIGHT_THRESHOLD = 260

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Item/ItemInfoDialog"
  self.config.type = EUIType.Dialog
  self.config.order_in_layer = 100
  self._cfg_id = 0
  self._cfg = nil
  self._num = 0
  self._server_data = nil
  self._item_cls = nil
  self._lst_source_item = nil
  self._lst_tag_style_item = nil
  self._tbl_show_tag_item = nil
  self._tbl_show_line = nil
  self._countdown = nil
  self._activity_only_panel = nil
  self._is_activity_only = false
  self._activity_only_activity_id = 0
  self._stack_count = 0
  self._first_item = nil
  self._is_expire_item = false
  self._is_suit = false
  self._suit_item_panel = nil
  self._npc_cloth_size_item = nil
  self._item_list = nil
  self._cur_item_index = 1
  self._coin_item_entries = nil
end

function M:on_create()
  base.on_create(self)
  if not_null(self._trans_activityonly) then
    self._activity_only_panel = self:add_panel(ITEM_ACTIVITY_ONLY_PANEL_CLS, self._trans_activityonly)
  end
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  local extra_data = self:get_extra_data()
  self:_refresh_bg_blur_visible(extra_data)
  self._cur_item_index = not_null(extra_data) and extra_data.cur_item_index or 1
  if not self:_refresh_data() then
    return
  end
  self:_refresh_ui()
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self._countdown and self._countdown >= 0 then
    self._countdown = self._countdown - deltaTime
    self._countdown_update_time = self._countdown_update_time - deltaTime
    if 0 >= self._countdown_update_time then
      self:_refresh_countdown_ui()
      self._countdown_update_time = max_countdown_update_time
    end
  end
end

function M:on_disable()
  base.on_disable(self)
  local extra_data = self:get_extra_data()
  if extra_data and extra_data.on_close then
    extra_data.on_close()
  end
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.L1, pack(self, self.switch_to_prev_item))
  self:bind_input_and_fun(ActionType.Act.R1, pack(self, self.switch_to_next_item))
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.hide_item_info_dialog, function()
    self:close_self()
  end)
end

function M:_add_ui_listener()
  self:bind_close_btn(self._btn_close)
end

function M:_refresh_bg_blur_visible(extra_data)
  if is_null(self._btn_close) then
    return
  end
  local mask_trans = self._btn_close.transform.parent
  if is_null(mask_trans) then
    return
  end
  local show_blur = not not_null(extra_data) or extra_data.hide_bg_blur ~= true
  local obj_blur = UIUtil.find_gameobject(mask_trans, "BlurBG")
  if not_null(obj_blur) then
    UIUtil.set_active(obj_blur, show_blur)
  end
  local obj_mask = UIUtil.find_gameobject(mask_trans, "img_bg_mask")
  if not_null(obj_mask) then
    UIUtil.set_active(obj_mask, show_blur)
  end
end

function M:set_is_expire_item(is_expire_item)
  self._is_expire_item = is_expire_item
end

function M:_refresh_data()
  local extra_data = self:get_extra_data()
  if is_null(extra_data) then
    self:close_self()
    return false
  end
  self._item_list = extra_data.item_list
  if self._item_list ~= nil then
    local count = #self._item_list
    if self._cur_item_index < 1 or count < self._cur_item_index then
      self._cur_item_index = 1
    end
  else
    self._cur_item_index = 1
  end
  local cur_data = self:_get_cur_item_data()
  self._cfg_id = cur_data.cfg_id or 0
  self._cfg = item_module:get_cfg_by_id(self._cfg_id)
  if is_null(self._cfg) then
    self:close_self()
    return false
  end
  self._countdown = nil
  self._server_data = cur_data.server_data
  self._is_activity_limit_item = false
  self._is_activity_only, self._activity_only_activity_id = item_module:get_activity_only_item_info(self._cfg_id, self._cfg)
  self._is_activity_only = self._is_activity_only and not self._is_expire_item
  if cur_data.owned_num ~= nil then
    self._num = cur_data.owned_num
  else
    self._num = back_bag_module:get_item_num(self._cfg_id)
  end
  self._countdown_update_time = max_countdown_update_time
  local suit_cfg = ExcelDataUtil.get_value(typeof(BSuitCfg), self._cfg_id)
  self._is_suit = not_null(suit_cfg)
  if self._is_expire_item then
    self._stack_count = 1
    self._first_item = self:_get_first_item()
    self._countdown = (self._first_item.ExpireTime or 0) - TimeUtil.ServerUtcTimeSeconds
  elseif not self._is_activity_only and self:_is_activity_limit_data() then
    self._is_activity_limit_item = true
    self._stack_count = 1
    self._first_item = self:_get_first_item()
    local end_time_utc = activity_center_module:get_activity_end_time_utc(tonumber(self._first_item.ActivityId) or 0)
    if end_time_utc <= 0 and not_null(self._first_item) then
      end_time_utc = self._first_item.ExpireTime or 0
    end
    self._countdown = end_time_utc - TimeUtil.ServerUtcTimeSeconds
  elseif not self._is_activity_only and item_module:is_time_limit_item(self._cfg_id) then
    self._first_item = self:_get_first_item()
    if not_null(self._server_data) then
      local countdown_item = CsPacketModuleUtil.GetFirstCountdownEndItemByCfgId(self._cfg_id)
      if not_null(countdown_item) then
        self._stack_count = CsPacketModuleUtil.GetStackCountByCfgId(self._cfg_id)
        self._first_item = countdown_item
        self._countdown = (self._first_item.ExpireTime or 0) - TimeUtil.ServerUtcTimeSeconds
      end
    end
  else
    self._first_item = self:_get_first_item()
  end
  return true
end

function M:_refresh_ui()
  self:_refresh_item_ui()
  self:_refresh_buff_ui()
  self:_refresh_name_and_des_ui()
  self:_refresh_tag_ui()
  self:_refresh_tag_style_ui()
  self:_refresh_tag_poison_ui()
  self:_refresh_cloth_size_ui()
  self:_refresh_native_range_tag_ui()
  self:_refresh_source_ui()
  self:_refresh_food_perfect_ui()
  self:_refresh_corner_tag_ui()
  self:_refresh_server_data_ui()
  self:_refresh_item_owner_info()
  self:_refresh_coin_list_ui()
  self:_refresh_activity_only_ui()
  if is_null(self._server_data) then
    self:_refresh_countdown_tag()
  else
    self:_refresh_countdown_ui()
  end
  self:_refresh_size()
end

function M:_refresh_item_ui()
  self._ui_state_group_item:SetState(self._is_suit and 1 or 0)
  if self._is_suit then
    self:_refresh_suit_item_ui()
  else
    self:_refresh_normal_item_ui()
  end
end

function M:_refresh_normal_item_ui()
  if self._item_cls == nil then
    self._item_cls = self:add_panel(item_module.item_v2_panel_cls_name, self._trans_item)
    self._item_cls:set_use_big_icon(true)
  end
  self._item_cls:set_item_data(self._cfg_id, 0, self._first_item)
  UIUtil.set_text(self._txt_have_num, UIUtil.get_text_by_id("Bag_ItemDetail_OwnNum", tostring(self._num)))
end

function M:_refresh_suit_item_ui()
  if self._suit_item_panel == nil then
    self._suit_item_panel = self:add_panel(common_ui_module.common_item_cls_name, self._trans_suit_item)
  end
  local cfg = self._cfg
  item_module:set_item_big_icon(self._suit_item_panel._img_icon_dynamic, 0, cfg, self:get_load_proxy())
  self._suit_item_panel._ui_state_group_quality:SetState(cfg.rank)
end

function M:_refresh_buff_ui()
  local effect_str = ""
  if not_null(self._first_item) then
    effect_str = item_module:get_buffs_by_item(self._first_item)
  elseif item_module:is_food(self._cfg_id) then
    local item_cfg = item_module:get_cfg_by_id(self._cfg_id)
    if not_null(item_cfg) then
      local recipe_id = star_express_module:get_cook_recipe_id_by_config_id(self._cfg_id)
      effect_str = item_module:get_buff_str_by_cook_recipe_id(recipe_id, nil, UIUtil.get_text_by_id("Buff_Dish_Chance_Desc"))
    end
  end
  UIUtil.set_text(self._txt_buff, effect_str)
end

function M:_refresh_name_and_des_ui()
  item_module:set_item_name(self._txt_name, self._cfg_id, self._server_data)
  UIUtil.set_text(self._txt_des, item_module:get_item_des_by_id(self._cfg_id))
end

function M:_refresh_tag_ui()
  if self._tbl_show_tag_item == nil then
    self._tbl_show_tag_item = {}
    self._tbl_show_line = {}
  end
  if is_null(self._cfg) or is_null(self._cfg.idCfg) then
    UIUtil.set_active(self._trans_show_tag_parent, false)
    return
  end
  UIUtil.set_active(self._trans_show_tag_parent, true)
  local id_cfg = self._cfg.idCfg
  local show_tags = list_to_table(id_cfg.GameplayShowTags)
  local max_num = math.max(#self._tbl_show_tag_item, #show_tags)
  for i = 1, max_num do
    local tag = show_tags[i]
    local cls = self._tbl_show_tag_item[i]
    if cls == nil then
      cls = self:_init_show_tag_item()
      self._tbl_show_tag_item[i] = cls
    end
    cls:refresh(0, tag, 0)
    if i < #show_tags then
      if self._tbl_show_line[i] == nil then
        self._tbl_show_line[i] = self._trans_show_tag_parent:AddChildFromPrefab(self._img_line)
      end
      UIUtil.set_active(self._tbl_show_line[i], true)
    elseif self._tbl_show_line[i] ~= nil then
      UIUtil.set_active(self._tbl_show_line[i], false)
    end
  end
end

function M:_init_show_tag_item()
  local trans = self._trans_show_tag_parent:AddChildFromPrefab(self._obj_tag)
  return self:add_panel("UI/PacketView/TagItem", trans)
end

function M:_refresh_tag_style_ui()
  local tag_infos = item_module:get_item_group_tags(self._cfg)
  local item = self:_get_first_item()
  if item then
    item_module:merge_dyeing_tags_to_color_group(item, tag_infos)
  end
  UIUtil.set_active(self._trans_tag_style_parent, 0 < #tag_infos)
  if #tag_infos <= 0 then
    return
  end
  if self._all_tag_group_items == nil then
    self._all_tag_group_items = {}
  end
  local max_num = math.max(#self._all_tag_group_items, #tag_infos)
  for i = 1, max_num do
    local cls = self._all_tag_group_items[i]
    local tag_info = tag_infos[i]
    if cls == nil then
      cls = self:_init_tag_group_item()
      self._all_tag_group_items[i] = cls
    end
    cls:refresh(tag_info)
  end
  LayoutRebuilder.ForceRebuildLayoutImmediate(self._trans_tag_style_parent)
end

function M:_refresh_tag_poison_ui()
  if not_null(self._trans_poison) then
    UIUtil.set_active(self._trans_poison, item_module:is_poison_item(self._cfg_id))
  end
end

function M:_refresh_cloth_size_ui()
  if is_null(self._obj_cloth_size) then
    return
  end
  if self._npc_cloth_size_item == nil then
    self._npc_cloth_size_item = self:add_panel(NPC_CLOTH_SIZE_ITEM_CLS, self._obj_cloth_size)
  end
  self._npc_cloth_size_item:refresh_by_item_id(self._cfg_id, self._cfg)
end

function M:_refresh_native_range_tag_ui()
  if is_null(self._cfg) or is_null(self._cfg.idCfg) then
    UIUtil.set_active(self._obj_native_range, false)
    return
  end
  local tag = self._cfg.idCfg.NativeRangeTag
  UIUtil.set_active(self._obj_native_range, 0 < tag)
  if 0 < tag then
    UIUtil.set_text(self._txt_native_range, TagUtil.get_tag_name_in_game(tag))
    UIUtil.set_image(self._img_native_range_icon, TagUtil.get_tag_icon(tag), self:get_load_proxy())
  end
end

function M:_init_tag_group_item()
  local trans = self._trans_tag_style_parent:AddChildFromPrefab(self._trans_tag_group_item)
  return self:add_panel("UI/PacketView/TagGroupItem", trans)
end

function M:_get_first_item()
  if is_null(self._server_data) then
    return nil
  end
  if self._server_data.firstItem then
    return self._server_data.firstItem
  end
  if self._server_data.ConFigID then
    return self._server_data
  end
  return nil
end

function M:_refresh_source_ui()
  local sources = flatbuffer_vector_to_table(self._cfg, "sourceid")
  local num = #sources
  UIUtil.set_active(self._trans_source_parent, 0 < num)
  UIUtil.set_active(self._item_source_title, 0 < num)
  if num <= 0 then
    return
  end
  if self._lst_source_item == nil then
    self._lst_source_item = {}
  end
  local max_num = math.max(#self._lst_source_item, num)
  for i = 1, max_num do
    local source = sources[i]
    local cls = self._lst_source_item[i]
    if cls == nil then
      local trans = self._trans_source_parent:AddChildFromPrefab(self._trans_source_item)
      cls = self:add_panel(item_module.source_item_cls_name, trans)
      self._lst_source_item[i] = cls
    end
    cls:refresh(source)
  end
end

function M:_refresh_server_data_ui()
  if is_null(self._server_data) then
    return
  end
end

function M:_refresh_food_perfect_ui()
  if is_null(self._obj_food_perfect) then
    return
  end
  local item = self._first_item or self:_get_first_item()
  UIUtil.set_active(self._obj_food_perfect, item_module:is_food_perfect(item))
end

function M:_refresh_corner_tag_ui()
  if is_null(self._state_group_corner_tag_type) then
    return
  end
  local cfg_id = self._cfg_id or 0
  local id_cfg
  local item = self._server_data or self._first_item
  if not_null(item) then
    cfg_id = item.ConFigID or cfg_id
    id_cfg = item.idCfg
  end
  local state = item_module.corner_tag_type.none
  if 0 < cfg_id and item_module:is_animal(cfg_id, id_cfg) and not CsGalleryModuleUtil.HasDonated(cfg_id) then
    state = item_module.corner_tag_type.not_donated
  elseif 0 < cfg_id and item_module:item_is_recipe(cfg_id) and CsPacketModuleUtil.CardItemIsLearned(cfg_id, false) then
    state = item_module.corner_tag_type.learned
  end
  self._state_group_corner_tag_type:SetState(state)
end

function M:_refresh_size()
  CsCoroutineManagerUtil.InvokeNextFrame(function()
    if not self.is_active or is_null(self._trans_scroll_view_content) then
      return
    end
    LayoutRebuilder.ForceRebuildLayoutImmediate(self._trans_scroll_view_content)
    local height = self._trans_scroll_view_content:GetHeight()
    self._ui_state_group_size:SetState(height > SIZE_STATE_HEIGHT_THRESHOLD and 1 or 0)
  end)
end

function M:_refresh_item_owner_info()
  local extra_data = self:_get_cur_item_data()
  UIUtil.set_active(self._trans_owner, extra_data.owner_info)
  if extra_data.owner_info then
    UIUtil.set_text(self._txt_num_bag, tostring(extra_data.owner_info.num))
    UIUtil.set_active(self._trans_npc_owner, extra_data.owner_info.npc_id)
    if extra_data.owner_info.npc_id then
      UIUtil.set_text(self._txt_num_npc, tostring(extra_data.owner_info.npc_num))
      local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), extra_data.owner_info.npc_id)
      if npc_cfg then
        UIUtil.set_image(self._img_npc, npc_cfg.iconnamesmall, self:get_load_proxy())
      end
    end
  end
end

function M:_get_cur_item_data()
  if self._item_list ~= nil then
    local data = self._item_list[self._cur_item_index]
    if data ~= nil then
      return data
    end
  end
  return self:get_extra_data() or {}
end

function M:_refresh_coin_list_ui()
  if is_null(self._trans_coin_list) then
    return
  end
  local count = self._item_list ~= nil and #self._item_list or 0
  UIUtil.set_active(self._trans_coin_list, 0 < count)
  if count <= 0 then
    return
  end
  if self._coin_item_entries == nil then
    self._coin_item_entries = {}
  end
  for i = 1, count do
    local entry = self._coin_item_entries[i]
    if entry == nil or is_null(entry.obj) then
      local obj = self._coin_list_binder:AddItem(0)
      if not_null(obj) then
        local panel = self:add_panel(item_module.item_v2_panel_cls_name, obj)
        entry = {
          obj = obj,
          panel = panel,
          img_select = UIUtil.find_trans(obj, COIN_ITEM_SELECT_PATH)
        }
        self._coin_item_entries[i] = entry
        if panel ~= nil and not_null(panel:get_btn()) then
          local index = i
          panel:bind_callback(panel:get_btn(), function()
            self:switch_to_item(index)
          end)
        end
      end
    end
    if entry ~= nil and not_null(entry.obj) and entry.panel ~= nil then
      local data = self._item_list[i]
      UIUtil.set_active(entry.obj, true)
      entry.panel:set_item_data(data.cfg_id, data.num, data.server_data)
      if not_null(entry.img_select) then
        UIUtil.set_active(entry.img_select, i == self._cur_item_index)
      end
    end
  end
  for i = count + 1, #self._coin_item_entries do
    local entry = self._coin_item_entries[i]
    if entry ~= nil and not_null(entry.obj) then
      UIUtil.set_active(entry.obj, false)
    end
  end
  LayoutRebuilder.ForceRebuildLayoutImmediate(self._trans_coin_list)
end

function M:switch_to_item(index)
  if self._item_list == nil then
    return false
  end
  if index == nil or index < 1 or index > #self._item_list then
    return false
  end
  if index == self._cur_item_index then
    return false
  end
  self._cur_item_index = index
  if not self:_refresh_data() then
    return false
  end
  self:_refresh_ui()
  return true
end

function M:switch_to_prev_item()
  local count = self:get_item_count()
  if count <= 1 then
    return false
  end
  local index = self._cur_item_index - 1
  if index < 1 then
    index = count
  end
  return self:switch_to_item(index)
end

function M:switch_to_next_item()
  local count = self:get_item_count()
  if count <= 1 then
    return false
  end
  local index = self._cur_item_index + 1
  if count < index then
    index = 1
  end
  return self:switch_to_item(index)
end

function M:get_cur_item_index()
  return self._cur_item_index
end

function M:get_item_count()
  return self._item_list ~= nil and #self._item_list or 0
end

local function _format_countdown_text(countdown)
  if countdown <= 0 then
    return UIUtil.get_text_by_id("TimeLimitItem_Time_ExpiredSign")
  end
  local day, hour, min, sec = LuaTimeUtil.split_time(math.floor(countdown))
  if 0 < day then
    return string.format(UIUtil.get_text_by_id("TimeLimitItem_Time_day"), day)
  elseif 0 < hour then
    return string.format(UIUtil.get_text_by_id("TimeLimitItem_Time_hour"), hour)
  elseif 0 < min then
    return string.format(UIUtil.get_text_by_id("TimeLimitItem_Time_minute"), min)
  elseif 0 < sec then
    return UIUtil.get_text_by_id("TimeLimitItem_Time_second")
  end
  return ""
end

function M:_refresh_activity_only_ui()
  if self._activity_only_panel == nil then
    return
  end
  self._activity_only_panel:refresh(self._activity_only_activity_id)
  self._activity_only_panel:set_active(self._is_activity_only)
end

function M:_is_activity_limit_data()
  local real_server_data = self:_get_first_item()
  return not_null(real_server_data) and (real_server_data.ActivityId or 0) ~= 0
end

function M:_refresh_countdown_tag()
  if is_null(self._obj_countdown) then
    return
  end
  local is_time_limit_item = item_module:is_time_limit_item(self._cfg_id) and not self._is_activity_only
  UIUtil.set_active(self._obj_countdown, is_time_limit_item)
  if is_time_limit_item then
    local cfgs = ExcelDataUtil.get_table(typeof(BTimeLimitItemCfg))
    local str = ""
    local cfg
    for _, v in pairs(cfgs) do
      local ids = list_to_table(v.ImelimitItemList)
      if table.contains(ids, self._cfg_id) then
        cfg = v
        break
      end
    end
    if cfg ~= nil then
      if cfg.timelimittype == 1 then
        local year, month, day, hour, min, sec = LuaTimeUtil.get_date_time_from_str(cfg.timelimitparam)
        str = string.format(UIUtil.get_text_by_id("TimeLimitItem_Time_FixDay"), year, month, day)
      elseif cfg.timelimittype == 2 then
        str = string.format(UIUtil.get_text_by_id("TimeLimitItem_Time_PastDay"), cfg.timelimitparam)
      elseif cfg.timelimittype == 4 then
        local activity_id = tonumber(cfg.timelimitparam) or 0
        local activity_data
        if 0 < activity_id then
          if activity_center_module ~= nil and activity_center_module.get_activity_by_id ~= nil then
            activity_data = activity_center_module:get_activity_by_id(activity_id)
          elseif CsActivityCenterModuleUtil ~= nil and CsActivityCenterModuleUtil.GetActivityById ~= nil then
            activity_data = CsActivityCenterModuleUtil.GetActivityById(activity_id)
          end
        end
        local end_time_utc = activity_data and (tonumber(activity_data.EndTimeUtcSec) or 0) or 0
        local countdown = end_time_utc - TimeUtil.ServerUtcTimeSeconds
        str = _format_countdown_text(countdown)
      end
    end
    UIUtil.set_text(self._txt_countdown, str)
  end
end

function M:_refresh_countdown_ui()
  if is_null(self._obj_countdown) then
    return
  end
  local is_show_countdown = not self._is_activity_only and self._countdown ~= nil
  UIUtil.set_active(self._obj_countdown, is_show_countdown)
  if self._countdown == nil or is_null(self._first_item) then
    return
  end
  if (self._first_item.ExpireTime or 0) <= 0 and not self._is_activity_limit_item then
    return
  end
  local day, hour, min, sec = LuaTimeUtil.split_time(math.floor(self._countdown))
  local str = ""
  if self._countdown <= 0 then
    if self._stack_count <= 1 then
      str = UIUtil.get_text_by_id("TimeLimitItem_Time_ExpiredSign")
    else
      str = UIUtil.get_text_by_id("TimeLimitItem_Time_ExpiredSign")
    end
  elseif 0 < day then
    if self._stack_count <= 1 then
      str = string.format(UIUtil.get_text_by_id("TimeLimitItem_Time_day"), day)
    else
      str = UIUtil.get_text_by_id("TimeLimitItem_Time_Part") .. string.format(UIUtil.get_text_by_id("TimeLimitItem_Time_day"), day)
    end
  elseif 0 < hour then
    if self._stack_count <= 1 then
      str = string.format(UIUtil.get_text_by_id("TimeLimitItem_Time_hour"), hour)
    else
      str = UIUtil.get_text_by_id("TimeLimitItem_Time_Part") .. string.format(UIUtil.get_text_by_id("TimeLimitItem_Time_hour"), hour)
    end
  elseif 0 < min then
    if self._stack_count <= 1 then
      str = string.format(UIUtil.get_text_by_id("TimeLimitItem_Time_minute"), min)
    else
      str = UIUtil.get_text_by_id("TimeLimitItem_Time_Part") .. string.format(UIUtil.get_text_by_id("TimeLimitItem_Time_minute"), min)
    end
  elseif 0 < sec then
    if self._stack_count <= 1 then
      str = UIUtil.get_text_by_id("TimeLimitItem_Time_second")
    else
      str = UIUtil.get_text_by_id("TimeLimitItem_Time_Part") .. UIUtil.get_text_by_id("TimeLimitItem_Time_second")
    end
  end
  UIUtil.set_text(self._txt_countdown, str)
end

return M
