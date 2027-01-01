local M = G.Class("MuseumLivingthingShowEditorPage", G.UIWindow)
local base = G.UIWindow
local editor_item_class = "UI/Museum/MuseumLivingthingShowEditorItem"
local arrow_hint_scene_type = scene_ui_manager.SceneType.MuseumArrow
local forbidden_watch_text_id = "Gallery_ForbiddenWatch"
local camera_rebind_delay = 0.05
local camera_rebind_interval = 0.1
local camera_rebind_times = 30
local camera_rebind_settle_delay = 2
local TIER_CUR_AREA = 1
local TIER_OTHER_AREA = 2
local TIER_NOT_EXHIBITED = 3
local REPLACE_OPT_BIGGEST = 0
local REPLACE_OPT_HETERO = 1
local replace_option_text_ids = {
  [REPLACE_OPT_BIGGEST] = "Gallery_Replace_Button_Size",
  [REPLACE_OPT_HETERO] = "Gallery_Replace_Button_Color"
}
local replace_none_text_ids = {
  [REPLACE_OPT_BIGGEST] = "Gallery_Replace_Sizetips",
  [REPLACE_OPT_HETERO] = "Gallery_Replace_Colortips"
}
local replace_title_text_id = "Gallery_Replace_Button"
local filter_dialog_cls = "UI/CommonUI/Filter/CommonFilterDialog"
local FILTER_QUALITY = "quality"
local FILTER_APPEARANCE = "appearance"
local FILTER_SIZE = "size"
local FILTER_DISPLAY = "display"
local QUALITY_GOLD = 3
local QUALITY_PURPLE = 2
local QUALITY_WHITE = 0
local quality_filter_options = {
  {
    key = QUALITY_GOLD,
    label_text_id = "Gallery_Filter_Quality_G",
    color = Color(0.9686274509803922, 0.8313725490196079, 0.403921568627451, 1)
  },
  {
    key = QUALITY_PURPLE,
    label_text_id = "Gallery_Filter_Quality_P",
    color = Color(0.6980392156862745, 0.47058823529411764, 0.9019607843137255, 1)
  },
  {
    key = QUALITY_WHITE,
    label_text_id = "Gallery_Filter_Quality_W",
    color = Color(1, 1, 1, 1)
  }
}
local APPEARANCE_NORMAL = 0
local APPEARANCE_VARIANT = 1
local DISPLAY_NONE = 0

local function get_quality_key(rank)
  if rank >= QUALITY_GOLD then
    return QUALITY_GOLD
  elseif rank == QUALITY_PURPLE then
    return QUALITY_PURPLE
  end
  return QUALITY_WHITE
end

local function get_appearance_key(info)
  return info.is_variant and APPEARANCE_VARIANT or APPEARANCE_NORMAL
end

local function is_filter_on(group_selected)
  return group_selected ~= nil and next(group_selected) ~= nil
end

local function is_filter_match(group_selected, key)
  if not is_filter_on(group_selected) then
    return true
  end
  return group_selected[key] == true
end

local function add_count(counts, key)
  counts[key] = (counts[key] or 0) + 1
end

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Museum/UI_Museum_LivingthingShowEditorPanel"
  self.config.type = EUIType.Page
  self.config.wait_previous_window_hide_until_show = true
end

function M:on_create()
  base.on_create(self)
  self._item_cfgs = ExcelDataUtil.get_table(typeof(BItemCfg)) or {}
  self._items = {}
  self._creatures = {}
  self._show_creatures = {}
  self._filter_selected = {}
  self._bag_creatures = {}
  self._exhibit_area_map = {}
  self._cur_area_exhibits = {}
  self._selected_config_id = nil
  self._is_display_camera_pushed = false
  self._camera_area_id = nil
  self._waiting_set_display = false
  self._set_display_token = 0
  self._is_auto_display = true
  self._waiting_auto_display = false
  self._auto_display_token = 0
  self._waiting_replace = false
  self._replace_token = 0
  self._trans_parent = not_null(self._obj_item) and self._obj_item.transform.parent or nil
  UIUtil.set_active(self._obj_item, false)
  self:_add_btn_listener()
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  self._interact_id = self:get_extra_data()
  self._camera_area_id = self._interact_id
  self._filter_selected = {}
  self:_build_area_list()
  self:_get_area_info()
  self:_build_creature_pool()
  self:_build_bag_creature_pool()
  self:_refresh_area()
  self:_refresh_auto_display()
  self:_refresh_replace_entry()
  self:_refresh_replace_dropdown_text()
  self:_set_ui_hidden(false)
end

function M:on_disable()
  base.on_disable(self)
  self._set_display_token = (self._set_display_token or 0) + 1
  self._waiting_set_display = false
  self._auto_display_token = (self._auto_display_token or 0) + 1
  self._waiting_auto_display = false
  self._replace_token = (self._replace_token or 0) + 1
  self._waiting_replace = false
  self._arrow_token = (self._arrow_token or 0) + 1
  self:_stop_camera_rebind()
  self._camera_settle_until = nil
  scene_ui_manager:close_scene(arrow_hint_scene_type)
end

function M:on_close()
  base.on_close(self)
  self:_pop_display_state()
end

function M:on_destroy()
  if not is_null(self._dropdown_replace) and self._replace_dropdown_show_hide ~= nil then
    self._dropdown_replace.onShowHide:RemoveListener(self._replace_dropdown_show_hide)
    self._replace_dropdown_show_hide = nil
  end
  base.on_destroy(self)
end

function M:on_before_close()
  base.on_before_close(self)
  if self._is_play_anim and self:get_cur_ui_state() == EUIState.Show then
    self:stop_playing_anim(true)
  end
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_close, function()
    self:_on_btn_close_click()
  end)
  self:bind_callback(self._btn_hide, function()
    self:_set_ui_hidden(not self._is_ui_hidden)
  end)
  self:bind_callback(self._btn_arrow_left, function()
    self:_switch_area(-1)
  end)
  self:bind_callback(self._btn_arrow_right, function()
    self:_switch_area(1)
  end)
  self:bind_callback(self._tog_switch, pack(self, M._on_auto_display_click))
  self:bind_callback(self._btn_replace_select, pack(self, M._on_btn_filter_click))
  self:_init_replace_dropdown()
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  self:close_self()
end

function M:_set_ui_hidden(is_hidden)
  self._is_ui_hidden = is_hidden
  UIUtil.set_active(self._trans_safearea, not is_hidden)
  UIUtil.set_active(self._trans_btn_close, not is_hidden)
  UIUtil.set_active(self._trans_tog_switch, not is_hidden)
end

function M:_build_area_list()
  self._area_interact_ids = {
    self._interact_id
  }
  self._area_index = 1
  self._area_group_id = nil
  local interact_cfgs = ExcelDataUtil.get_table(typeof(BDonateInteractCfg)) or {}
  local cur_cfg = interact_cfgs[self._interact_id]
  if is_null(cur_cfg) then
    return
  end
  local ids = {}
  for interact_id, cfg in pairs(interact_cfgs) do
    if cfg.galleryid == cur_cfg.galleryid and cfg.boardtype == cur_cfg.boardtype and cfg.slottype1 == cur_cfg.slottype1 then
      if self._area_group_id == nil or interact_id < self._area_group_id then
        self._area_group_id = interact_id
      end
      if self:_is_area_in_scene(interact_id) then
        table.insert(ids, interact_id)
      end
    end
  end
  table.sort(ids)
  self._area_interact_ids = ids
  for i, interact_id in ipairs(ids) do
    if interact_id == self._interact_id then
      self._area_index = i
      break
    end
  end
end

function M:_is_area_in_scene(interact_id)
  if interact_id == self._interact_id then
    return true
  end
  return not is_null(self:_get_tank(interact_id))
end

function M:_get_tank(interact_id)
  local ok, tank = CsGalleryModuleUtil.CreatureTanks:TryGetValue(interact_id)
  if not ok then
    return nil
  end
  return tank
end

function M:_get_auto_display_group_id()
  return self._area_group_id or self._interact_id
end

function M:_switch_area(offset)
  local count = #self._area_interact_ids
  if count <= 1 then
    return
  end
  self._area_index = (self._area_index - 1 + offset) % count + 1
  self._interact_id = self._area_interact_ids[self._area_index]
  self:_pop_display_state()
  self._selected_config_id = nil
  self:_refresh_area()
end

function M:_refresh_area()
  self:_get_area_info()
  self:_collect_exhibit_state()
  self:_sort_creatures()
  self:_set_area_info()
  self:_pop_display_state()
  self:_set_camera_to_exhibit()
  self:_refresh_creature_list()
  self:_set_select(nil)
end

function M:_get_area_info()
  self._donate_type_ids = {}
  self._slot_count = 0
  self._interact_cfg = ExcelDataUtil.get_value(typeof(BDonateInteractCfg), self._interact_id)
  if is_null(self._interact_cfg) then
    Logger.LogWarning("Failed to get interaction configuration for ID: " .. tostring(self._interact_id))
    return
  end
  self._donate_type_ids = self:_parse_slot_type(self._interact_cfg.slottype1)
  self._slot_count = self._interact_cfg.slotcount or 0
end

function M:_parse_slot_type(slot_type_str)
  local result = {}
  if slot_type_str and slot_type_str ~= "" then
    for id_str in string.gmatch(slot_type_str, "([^;]+)") do
      local id = tonumber(id_str)
      if id then
        table.insert(result, id)
      end
    end
  end
  return result
end

function M:_build_creature_pool()
  self._creatures = {}
  for _, donated_item in pairs(dic_to_table(CsGalleryModuleUtil.OwnerDonatedItems)) do
    local config_id = donated_item.itemCfgId
    local donation_cfg = ExcelDataUtil.get_value(typeof(BDonationCfg), config_id)
    if not is_null(donation_cfg) and self:_is_cur_donate_type(donation_cfg.donatetypeid) then
      local item_cfg = self._item_cfgs[config_id]
      table.insert(self._creatures, {
        config_id = config_id,
        rank = item_cfg and item_cfg.rank or 0,
        star_level = self:_get_star_level(config_id),
        is_variant = 0 < (donated_item.colorVariantId or 0),
        size_scale = donated_item.sizeScale or 0,
        donate_time = donated_item.timestamp or 0,
        tier = TIER_NOT_EXHIBITED
      })
    end
  end
end

function M:_build_bag_creature_pool()
  self._bag_creatures = {}
  if not CsGameplayUtilitiesWorldUtil.IsSelfOrPublicWorld() then
    return
  end
  local wanted = {}
  for _, info in ipairs(self._creatures) do
    wanted[info.config_id] = true
  end
  local bag_items = list_to_table(CsPacketModuleUtil.GetItemsByBackPackType(CS.Proto.BackPackType.Biota)) or {}
  for _, item in ipairs(bag_items) do
    local config_id = item.ConFigID
    if wanted[config_id] then
      local list = self._bag_creatures[config_id]
      if list == nil then
        list = {}
        self._bag_creatures[config_id] = list
      end
      table.insert(list, {
        guid = item.GUID,
        star_level = CsGalleryModuleUtil.GetStarLevelBySizeScale(item.SizeScale or 0),
        is_variant = 0 < (item.ColorVariantId or 0),
        size_scale = item.SizeScale or 0
      })
    end
  end
end

function M:_collect_exhibit_state()
  self._exhibit_area_map = {}
  self._cur_area_exhibits = {}
  self._cur_area_count = 0
  local cached_exhibits = dic_to_table(CsGalleryModuleUtil.CachedExhibitLookUpDic)
  for interact_id, area_dic in pairs(cached_exhibits) do
    local is_cur_area = interact_id == self._interact_id
    for _, slot_dic in pairs(area_dic) do
      for _, exhibit_info in pairs(slot_dic) do
        local exhibit_cfg_id = exhibit_info and exhibit_info.itemCfgId
        if exhibit_cfg_id and self._item_cfgs[exhibit_cfg_id] then
          if is_cur_area then
            if not self._cur_area_exhibits[exhibit_cfg_id] then
              self._cur_area_exhibits[exhibit_cfg_id] = true
              self._cur_area_count = self._cur_area_count + 1
            end
            self._exhibit_area_map[exhibit_cfg_id] = interact_id
          elseif self._exhibit_area_map[exhibit_cfg_id] == nil then
            self._exhibit_area_map[exhibit_cfg_id] = interact_id
          end
        end
      end
    end
  end
end

function M:_is_cur_donate_type(donate_type_id)
  for _, id in ipairs(self._donate_type_ids) do
    if id == donate_type_id then
      return true
    end
  end
  return false
end

function M:_update_creature_tiers()
  for _, info in ipairs(self._creatures) do
    if self._cur_area_exhibits[info.config_id] then
      info.tier = TIER_CUR_AREA
    elseif self._exhibit_area_map[info.config_id] ~= nil then
      info.tier = TIER_OTHER_AREA
    else
      info.tier = TIER_NOT_EXHIBITED
    end
  end
end

function M:_sort_creatures()
  self:_update_creature_tiers()
  table.sort(self._creatures, function(a, b)
    return self:_compare_creatures(a, b)
  end)
end

function M:_compare_creatures(info_a, info_b)
  if info_a.tier ~= info_b.tier then
    return info_a.tier < info_b.tier
  end
  if info_a.rank ~= info_b.rank then
    return info_a.rank > info_b.rank
  end
  if info_a.star_level ~= info_b.star_level then
    return info_a.star_level > info_b.star_level
  end
  if info_a.is_variant ~= info_b.is_variant then
    return info_a.is_variant
  end
  if info_a.donate_time ~= info_b.donate_time then
    return info_a.donate_time > info_b.donate_time
  end
  return info_a.config_id < info_b.config_id
end

function M:_set_area_info()
  UIUtil.set_text(self._txt_area_name, self:_get_area_title(self._interact_id))
  UIUtil.set_text(self._txt_area_limit, string.format("%d/%d", self._cur_area_count, self._slot_count))
  local can_switch = #self._area_interact_ids > 1
  UIUtil.set_active(self._btn_arrow_left, can_switch)
  UIUtil.set_active(self._btn_arrow_right, can_switch)
end

function M:_get_area_title(interact_id)
  local interact_cfg = ExcelDataUtil.get_value(typeof(BDonateInteractCfg), interact_id)
  if is_null(interact_cfg) then
    return ""
  end
  return string.is_valid(interact_cfg.name) and interact_cfg.name or ""
end

function M:_get_area_name(interact_id)
  local interact_cfg = ExcelDataUtil.get_value(typeof(BDonateInteractCfg), interact_id)
  if is_null(interact_cfg) then
    return ""
  end
  if string.is_valid(interact_cfg.subname) then
    return interact_cfg.subname
  end
  return string.is_valid(interact_cfg.name) and interact_cfg.name or ""
end

function M:_refresh_creature_list()
  self:_apply_filter()
  for i = 1, #self._show_creatures do
    local info = self._show_creatures[i]
    local config_id = info.config_id
    local item = self:_get_or_create_item(i)
    item:refresh({
      config_id = config_id,
      item_cfg = self._item_cfgs[config_id],
      star_level = info.star_level,
      is_exhibited = info.tier ~= TIER_NOT_EXHIBITED,
      area_name = self:_get_item_area_name(info),
      is_variant = info.is_variant,
      size_scale = info.size_scale,
      bag_creatures = self._bag_creatures[config_id],
      on_click = function(clicked_id, is_select)
        self:_on_item_click(clicked_id, is_select)
      end,
      on_checkbox_click = function(clicked_id)
        self:_on_checkbox_click(clicked_id)
      end
    })
  end
  for i = #self._show_creatures + 1, #self._items do
    UIUtil.set_active(self._items[i].trans, false)
  end
  if not_null(self._trans_parent) then
    LayoutRebuilder.ForceRebuildLayoutImmediate(self._trans_parent)
  end
  self._ui_state_empty:SetState(#self._show_creatures > 0 and 1 or 0)
end

function M:_get_item_area_name(info)
  if info.tier ~= TIER_OTHER_AREA then
    return nil
  end
  return self:_get_area_name(self._exhibit_area_map[info.config_id])
end

function M:_get_or_create_item(index)
  local item = self._items[index]
  if not item then
    local go = UIUtil.load_prefab_set_parent(self._obj_item, self._trans_parent)
    item = self:add_panel(editor_item_class, go.transform)
    self._items[index] = item
  end
  UIUtil.set_active(item.trans, true)
  item.trans:SetAsLastSibling()
  return item
end

function M:_get_star_level(config_id)
  return CsGalleryModuleUtil.GetDonatedStarLevel(config_id)
end

function M:_on_item_click(config_id, is_select)
  if is_select and self:_is_lizard(config_id) then
    UIUtil.show_tips(UIUtil.get_text_by_id(forbidden_watch_text_id))
  end
  self:_set_select(is_select and config_id or nil)
end

function M:_set_select(config_id)
  self:_stop_camera_rebind()
  self._selected_config_id = config_id
  for _, item in ipairs(self._items) do
    item:set_select(config_id ~= nil and item:get_config_id() == config_id)
  end
  if config_id ~= nil and self:_is_camera_settling(config_id) then
    self:_schedule_settled_camera(config_id)
    return
  end
  self:_pop_display_state()
  self:_refresh_arrow_hint(config_id)
  if config_id == nil then
    return
  end
  self:_set_camera_to_exhibit_item(config_id)
end

function M:_refresh_arrow_hint(config_id)
  self._arrow_token = (self._arrow_token or 0) + 1
  local token = self._arrow_token
  local guid = self:_get_creature_guid(config_id)
  if guid == nil then
    local scene = scene_ui_manager:get_opened_scene(arrow_hint_scene_type)
    if scene ~= nil then
      scene:set_hint(nil)
    end
    return
  end
  scene_ui_manager:open_scene(arrow_hint_scene_type, {guid = guid}, function(scene)
    if token ~= self._arrow_token then
      return
    end
    scene:set_hint(guid)
  end)
end

function M:_get_creature_guid(config_id)
  if config_id == nil or not self._cur_area_exhibits[config_id] then
    return nil
  end
  local tank = self:_get_tank(self._interact_id)
  if is_null(tank) then
    return nil
  end
  local creature_entity = tank:GetCreatureEntityByConfigId(config_id)
  if is_null(creature_entity) or not creature_entity.IsValid then
    return nil
  end
  return creature_entity.Guid
end

function M:_pop_display_state()
  if not self._is_display_camera_pushed then
    return
  end
  CsGameplayUtilitiesCameraUtil.PopState("GalleryDisplay")
  self._is_display_camera_pushed = false
end

function M:_schedule_camera_rebind()
  local config_id = self._selected_config_id
  if config_id ~= nil and self._camera_pending_select_id == config_id then
    return
  end
  if config_id ~= nil and self._camera_rebind_settling and self._camera_rebind_config_id == config_id then
    return
  end
  if not (self._is_display_camera_pushed and config_id ~= nil and self._cur_area_exhibits[config_id]) or self:_is_lizard(config_id) then
    self:_stop_camera_rebind()
    return
  end
  if self._camera_rebind_timer ~= nil and self._camera_rebind_config_id == config_id then
    return
  end
  self:_stop_camera_rebind()
  self._camera_rebind_config_id = config_id
  self._camera_rebind_old_guid = self:_get_creature_guid(config_id)
  self._camera_rebind_token = (self._camera_rebind_token or 0) + 1
  self:_start_camera_rebind_poll()
end

function M:_start_camera_rebind_poll()
  self._camera_rebind_settling = false
  self._camera_rebind_seen_guid = nil
  local token = self._camera_rebind_token
  if self._camera_rebind_timer ~= nil then
    CsTimerManagerUtil.StopTimer(self._camera_rebind_timer)
    self._camera_rebind_timer = nil
  end
  self._camera_rebind_left = camera_rebind_times
  self._camera_rebind_timer = CsTimerManagerUtil.StartTimer(camera_rebind_delay, function()
    self:_tick_camera_rebind(token)
  end, camera_rebind_interval, camera_rebind_times)
end

function M:_tick_camera_rebind(token)
  if token ~= self._camera_rebind_token then
    return
  end
  local config_id = self._camera_rebind_config_id
  if config_id == nil or config_id ~= self._selected_config_id or not self._is_display_camera_pushed then
    self:_stop_camera_rebind()
    return
  end
  local guid = self:_get_creature_guid(config_id)
  if guid ~= nil and guid == self._camera_rebind_old_guid then
    self:_stop_camera_rebind()
    return
  end
  if self._camera_rebind_gone_at == nil then
    self._camera_rebind_gone_at = Time.time
  end
  if guid ~= nil then
    local remain = self:_rebind_settle_remain(config_id)
    if remain <= 0 then
      self:_finish_camera_rebind(config_id)
      return
    end
    self:_arm_rebind_settle_timer(remain)
    return
  end
  self._camera_rebind_left = (self._camera_rebind_left or 1) - 1
  if 0 < self._camera_rebind_left then
    return
  end
  self:_stop_camera_rebind()
  self:_pop_display_state()
  self:_refresh_arrow_hint(config_id)
  self:_set_camera_to_exhibit()
end

function M:_rebind_settle_remain(config_id)
  local remain = 0
  if self._camera_rebind_gone_at ~= nil then
    remain = camera_rebind_settle_delay - (Time.time - self._camera_rebind_gone_at)
  end
  local settle_until = self._camera_settle_until and self._camera_settle_until[config_id]
  if settle_until ~= nil then
    remain = math.max(remain, settle_until - Time.time)
  end
  return remain
end

function M:_arm_rebind_settle_timer(wait)
  self._camera_rebind_settling = true
  self._camera_rebind_seen_guid = self:_get_creature_guid(self._camera_rebind_config_id)
  local token = self._camera_rebind_token
  if self._camera_rebind_timer ~= nil then
    CsTimerManagerUtil.StopTimer(self._camera_rebind_timer)
    self._camera_rebind_timer = nil
  end
  self._camera_rebind_timer = CsTimerManagerUtil.StartTimer(math.max(0, wait), function()
    self:_on_rebind_settle_timer(token)
  end)
end

function M:_on_rebind_settle_timer(token)
  if token ~= self._camera_rebind_token then
    return
  end
  local config_id = self._camera_rebind_config_id
  if config_id == nil or config_id ~= self._selected_config_id or not self._is_display_camera_pushed then
    self:_stop_camera_rebind()
    return
  end
  local guid = self:_get_creature_guid(config_id)
  if guid ~= nil and guid == self._camera_rebind_old_guid then
    self:_stop_camera_rebind()
    return
  end
  if guid == nil then
    self._camera_rebind_gone_at = nil
    self:_start_camera_rebind_poll()
    return
  end
  if guid ~= self._camera_rebind_seen_guid then
    self._camera_rebind_gone_at = Time.time
  end
  local remain = self:_rebind_settle_remain(config_id)
  if 0 < remain then
    self:_arm_rebind_settle_timer(remain)
    return
  end
  self:_finish_camera_rebind(config_id)
end

function M:_finish_camera_rebind(config_id)
  self:_stop_camera_rebind()
  self:_pop_display_state()
  self:_refresh_arrow_hint(config_id)
  self:_set_camera_to_exhibit_item(config_id)
end

function M:_note_camera_settle()
  local donated_items = dic_to_table(CsGalleryModuleUtil.OwnerDonatedItems)
  self._camera_settle_until = self._camera_settle_until or {}
  local now = Time.time
  for _, info in ipairs(self._creatures) do
    if self._cur_area_exhibits[info.config_id] then
      local donated_item = donated_items[info.config_id]
      if donated_item ~= nil then
        local is_variant = 0 < (donated_item.colorVariantId or 0)
        local size_scale = donated_item.sizeScale or 0
        local donate_time = donated_item.timestamp or 0
        if info.is_variant ~= is_variant or info.size_scale ~= size_scale or info.donate_time ~= donate_time then
          self._camera_settle_until[info.config_id] = now + camera_rebind_settle_delay
        end
      end
    end
  end
end

function M:_is_camera_settling(config_id)
  local settle_until = self._camera_settle_until and self._camera_settle_until[config_id]
  if settle_until == nil then
    return false
  end
  if settle_until <= Time.time then
    self._camera_settle_until[config_id] = nil
    return false
  end
  return true
end

function M:_schedule_settled_camera(config_id)
  local settle_until = self._camera_settle_until and self._camera_settle_until[config_id]
  if settle_until == nil then
    return
  end
  self:_stop_camera_rebind()
  self._camera_pending_select_id = config_id
  self._camera_rebind_token = (self._camera_rebind_token or 0) + 1
  local token = self._camera_rebind_token
  self:_arm_settled_camera_timer(config_id, token)
end

function M:_arm_settled_camera_timer(config_id, token)
  local settle_until = self._camera_settle_until and self._camera_settle_until[config_id]
  local wait = 0
  if settle_until ~= nil then
    wait = math.max(0, settle_until - Time.time)
  end
  if self._camera_rebind_timer ~= nil then
    CsTimerManagerUtil.StopTimer(self._camera_rebind_timer)
    self._camera_rebind_timer = nil
  end
  self._camera_rebind_timer = CsTimerManagerUtil.StartTimer(wait, function()
    self:_on_settled_camera(config_id, token)
  end)
end

function M:_on_settled_camera(config_id, token)
  if token ~= self._camera_rebind_token or self._camera_pending_select_id ~= config_id or self._selected_config_id ~= config_id then
    return
  end
  if self:_is_camera_settling(config_id) then
    self:_arm_settled_camera_timer(config_id, token)
    return
  end
  self._camera_rebind_timer = nil
  self._camera_pending_select_id = nil
  self:_pop_display_state()
  self:_refresh_arrow_hint(config_id)
  self:_set_camera_to_exhibit_item(config_id)
end

function M:_stop_camera_rebind()
  self._camera_rebind_token = (self._camera_rebind_token or 0) + 1
  if self._camera_rebind_timer ~= nil then
    CsTimerManagerUtil.StopTimer(self._camera_rebind_timer)
    self._camera_rebind_timer = nil
  end
  self._camera_rebind_config_id = nil
  self._camera_rebind_old_guid = nil
  self._camera_rebind_gone_at = nil
  self._camera_rebind_left = 0
  self._camera_rebind_settling = false
  self._camera_rebind_seen_guid = nil
  self._camera_pending_select_id = nil
end

function M:_on_checkbox_click(config_id)
  if self._waiting_set_display then
    return
  end
  local exhibit_interact_id = self._exhibit_area_map[config_id]
  if exhibit_interact_id == self._interact_id then
    self:_send_set_display(config_id, false)
    return
  end
  if self._cur_area_count >= self._slot_count then
    EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("MusApp_Display_Limit_Tips"))
    return
  end
  if exhibit_interact_id ~= nil then
    local popup = UIUtil.get_confirm_popup()
    popup:set_texts(UIUtil.get_text_by_id("MusApp_Display_Move_Confirm"), UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"), UIUtil.get_text_by_id("MusApp_Display_Move_Confirm_Title"))
    popup:set_callbacks(function()
      self:_send_set_display(config_id, true)
    end)
    popup:show()
    return
  end
  self:_send_set_display(config_id, true)
end

function M:_send_set_display(config_id, is_display)
  self._waiting_set_display = true
  self._set_display_token = (self._set_display_token or 0) + 1
  local token = self._set_display_token
  CsGalleryModuleUtil.SendMuseumSetDisplayReq(self._interact_id, config_id, is_display, function(retcode)
    if token ~= self._set_display_token then
      return
    end
    self._waiting_set_display = false
    if retcode ~= 0 then
      self:_refresh_exhibit_view()
    end
  end)
end

function M:_refresh_exhibit_view()
  self:_collect_exhibit_state()
  self:_update_creature_tiers()
  UIUtil.set_text(self._txt_area_limit, string.format("%d/%d", self._cur_area_count, self._slot_count))
  if is_filter_on(self._filter_selected[FILTER_DISPLAY]) then
    self:_refresh_creature_list()
    self:_reselect_after_refresh()
  else
    for i = 1, #self._show_creatures do
      local info = self._show_creatures[i]
      local item = self._items[i]
      if item then
        item:set_exhibit_state(info.tier ~= TIER_NOT_EXHIBITED, self:_get_item_area_name(info))
      end
    end
  end
  if self._selected_config_id ~= nil and not self._cur_area_exhibits[self._selected_config_id] then
    self:_set_select(nil)
  else
    self:_refresh_arrow_hint(self._selected_config_id)
    if self._selected_config_id ~= nil and not self._is_display_camera_pushed then
      self:_set_camera_to_exhibit_item(self._selected_config_id)
    end
  end
end

function M:_refresh_auto_display()
  self._is_auto_display = CsGalleryModuleUtil.IsAutoDisplayOn(self:_get_auto_display_group_id())
  self:_set_auto_display_toggle(self._is_auto_display)
end

function M:_set_auto_display_toggle(is_on)
  if is_null(self._tog_switch) then
    return
  end
  self._tog_switch:SetIsOnWithoutNotify(is_on == true)
end

function M:_on_auto_display_click()
  self:_set_auto_display_toggle(self._is_auto_display)
  if self._waiting_auto_display then
    return
  end
  self._waiting_auto_display = true
  self._auto_display_token = (self._auto_display_token or 0) + 1
  local token = self._auto_display_token
  CsGalleryModuleUtil.SendSetMuseumAutoDisplayReq(self._interact_id, not self._is_auto_display, function()
    if token ~= self._auto_display_token then
      return
    end
    self._waiting_auto_display = false
    self:_refresh_auto_display()
  end)
end

function M:_refresh_replace_entry()
  UIUtil.set_active(self._obj_dropdown_replace, CsGameplayUtilitiesWorldUtil.IsSelfOrPublicWorld())
end

function M:_init_replace_dropdown()
  if is_null(self._dropdown_replace) then
    return
  end
  self._replace_title_text = self._dropdown_replace.captionText
  self:_refresh_replace_dropdown_text()
  self._dropdown_replace.captionText = nil
  self._dropdown_replace.placeholder = self._replace_title_text
  self:_reset_replace_dropdown()
  self:bind_callback(self._dropdown_replace, pack(self, M._on_replace_option_click))
  self._replace_dropdown_show_hide = pack(self, M._on_replace_dropdown_show_hide)
  self._dropdown_replace.onShowHide:AddListener(self._replace_dropdown_show_hide)
end

function M:_on_replace_dropdown_show_hide(is_show)
  if not is_show then
    return
  end
  self:_refresh_replace_dropdown_items()
end

function M:_refresh_replace_dropdown_text()
  if is_null(self._dropdown_replace) then
    return
  end
  self._dropdown_replace.options:Clear()
  for i = REPLACE_OPT_BIGGEST, REPLACE_OPT_HETERO do
    local option = Dropdown.OptionData()
    option.text = UIUtil.get_text_by_id(replace_option_text_ids[i])
    self._dropdown_replace.options:Add(option)
  end
  if not is_null(self._replace_title_text) then
    UIUtil.set_text_by_id(self._replace_title_text, replace_title_text_id)
  end
  self:_refresh_replace_dropdown_items()
end

function M:_refresh_replace_dropdown_items()
  if is_null(self._dropdown_replace) then
    return
  end
  local scroll_rect = self._dropdown_replace:GetComponentInChildren(typeof(ScrollRect))
  if is_null(scroll_rect) or is_null(scroll_rect.content) then
    return
  end
  local content = scroll_rect.content
  local index = REPLACE_OPT_BIGGEST
  for i = 0, content.childCount - 1 do
    local child = content:GetChild(i)
    if not is_null(child) and child.gameObject.activeSelf and index <= REPLACE_OPT_HETERO then
      local label = child:Find("Item Label")
      if not is_null(label) then
        UIUtil.set_text_by_id(label, replace_option_text_ids[index])
      end
      index = index + 1
    end
  end
end

function M:_reset_replace_dropdown()
  if is_null(self._dropdown_replace) then
    return
  end
  self._dropdown_replace:SetValueWithoutNotify(-1)
end

function M:_on_replace_option_click(index)
  self:_reset_replace_dropdown()
  if self._waiting_replace then
    return
  end
  local is_hetero = index == REPLACE_OPT_HETERO
  self._replace_token = (self._replace_token or 0) + 1
  local token = self._replace_token
  self._waiting_replace = true
  local req_count = CsGalleryModuleUtil.SendMuseumReplaceDonateReq(self._interact_id, is_hetero, function(retcode, replaced_count)
    if token ~= self._replace_token then
      return
    end
    self._waiting_replace = false
    if retcode ~= 0 then
      return
    end
    EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("Gallery_Replace_Result", replaced_count))
    self:_refresh_creature_info()
  end)
  if req_count <= 0 then
    self._waiting_replace = false
    EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id(replace_none_text_ids[index]))
  end
end

function M:_refresh_creature_info()
  self:_note_camera_settle()
  local donated_items = dic_to_table(CsGalleryModuleUtil.OwnerDonatedItems)
  for _, info in ipairs(self._creatures) do
    local donated_item = donated_items[info.config_id]
    info.star_level = self:_get_star_level(info.config_id)
    if donated_item ~= nil then
      info.is_variant = 0 < (donated_item.colorVariantId or 0)
      info.size_scale = donated_item.sizeScale or 0
      info.donate_time = donated_item.timestamp or 0
    end
  end
  self:_build_bag_creature_pool()
  self:_refresh_creature_list()
  self:_reselect_after_refresh()
  self:_schedule_camera_rebind()
end

function M:_on_btn_filter_click()
  UIManagerInstance:open(filter_dialog_cls, {
    title_text_id = "Gallery_Filter_Title",
    reset_text_id = "Gallery_Filter_Reset",
    confirm_text_id = "Gallery_Filter_Confirm",
    groups = self:_build_filter_groups(),
    selected = self._filter_selected,
    on_confirm = function(selected)
      self:_on_filter_confirm(selected)
    end
  })
end

function M:_get_display_key(info)
  return self._exhibit_area_map[info.config_id] or DISPLAY_NONE
end

function M:_build_filter_groups()
  local quality_counts = {}
  local appearance_counts = {}
  local display_counts = {}
  for _, info in ipairs(self._creatures) do
    add_count(quality_counts, get_quality_key(info.rank))
    add_count(appearance_counts, get_appearance_key(info))
    add_count(display_counts, self:_get_display_key(info))
  end
  local quality_items = {}
  for _, option in ipairs(quality_filter_options) do
    table.insert(quality_items, {
      key = option.key,
      label_text_id = option.label_text_id,
      color = option.color,
      count = quality_counts[option.key] or 0
    })
  end
  return {
    {
      key = FILTER_QUALITY,
      title_text_id = "Gallery_Filter_Quality",
      item_type = "TextColorCount",
      is_multi = true,
      items = quality_items
    },
    {
      key = FILTER_APPEARANCE,
      title_text_id = "Gallery_Filter_Appearance",
      item_type = "TextCount",
      is_multi = true,
      items = {
        {
          key = APPEARANCE_NORMAL,
          label_text_id = "Gallery_Filter_Appearance_Normal",
          count = appearance_counts[APPEARANCE_NORMAL] or 0
        },
        {
          key = APPEARANCE_VARIANT,
          label_text_id = "Gallery_Filter_Appearance_Variant",
          count = appearance_counts[APPEARANCE_VARIANT] or 0
        }
      }
    },
    {
      key = FILTER_SIZE,
      title_text_id = "Gallery_Filter_Size",
      item_type = "SizeList",
      is_multi = true,
      items = {
        {key = 3, star = 3},
        {key = 2, star = 2},
        {key = 1, star = 1}
      }
    },
    {
      key = FILTER_DISPLAY,
      title_text_id = "Gallery_Filter_DisplayStatus",
      item_type = "TextCount",
      is_multi = true,
      items = self:_build_display_filter_items(display_counts)
    }
  }
end

function M:_build_display_filter_items(display_counts)
  local id_set = {}
  for _, interact_id in ipairs(self._area_interact_ids) do
    id_set[interact_id] = true
  end
  for interact_id in pairs(display_counts) do
    if interact_id ~= DISPLAY_NONE then
      id_set[interact_id] = true
    end
  end
  local ids = {}
  for interact_id in pairs(id_set) do
    table.insert(ids, interact_id)
  end
  table.sort(ids)
  local items = {}
  for _, interact_id in ipairs(ids) do
    table.insert(items, {
      key = interact_id,
      label = self:_get_area_title(interact_id),
      count = display_counts[interact_id] or 0
    })
  end
  table.insert(items, {
    key = DISPLAY_NONE,
    label_text_id = "Gallery_Filter_DisplayStatus_ND",
    count = display_counts[DISPLAY_NONE] or 0
  })
  return items
end

function M:_is_creature_match_filter(info)
  local selected = self._filter_selected
  return is_filter_match(selected[FILTER_QUALITY], get_quality_key(info.rank)) and is_filter_match(selected[FILTER_APPEARANCE], get_appearance_key(info)) and is_filter_match(selected[FILTER_SIZE], info.star_level) and is_filter_match(selected[FILTER_DISPLAY], self:_get_display_key(info))
end

function M:_apply_filter()
  self._show_creatures = {}
  for _, info in ipairs(self._creatures) do
    if self:_is_creature_match_filter(info) then
      table.insert(self._show_creatures, info)
    end
  end
end

function M:_on_filter_confirm(selected)
  self._filter_selected = selected or {}
  self:_refresh_creature_list()
  self:_reselect_after_refresh()
end

function M:_reselect_after_refresh()
  local selected_id = self._selected_config_id
  if selected_id == nil then
    return
  end
  for _, info in ipairs(self._show_creatures) do
    if info.config_id == selected_id then
      for _, item in ipairs(self._items) do
        item:set_select(item:get_config_id() == selected_id)
      end
      return
    end
  end
  self:_set_select(nil)
end

function M:_set_camera_to_exhibit()
  if self._camera_area_id == self._interact_id then
    return
  end
  local interact_trans = self:_find_interaction_point_transform()
  if is_null(interact_trans) then
    return
  end
  local cam_point_trans = UIUtil.find_trans(interact_trans, "CameraPoint")
  if is_null(cam_point_trans) then
    return
  end
  CsGameplayUtilitiesCameraUtil.PopState("GalleryTank")
  CsGameplayUtilitiesCameraUtil.PushStateAndSetTargetByTransform("GalleryTank", cam_point_trans, cam_point_trans)
  self._camera_area_id = self._interact_id
end

function M:_find_interaction_point_transform()
  local tank = self:_get_tank(self._interact_id)
  if tank and tank.GetTransform then
    return tank:GetTransform()
  end
  return nil
end

function M:_is_lizard(config_id)
  return config_id ~= nil and CsGameplayTagUtilUtil.ConfigHasTag(config_id, EntityTagTags.Tags.organism_animal_landcreature_insect_terrestrialreptiles_gecko)
end

function M:_set_camera_to_exhibit_item(config_id)
  if self:_is_lizard(config_id) then
    return
  end
  if self:_is_camera_settling(config_id) then
    self:_schedule_settled_camera(config_id)
    return
  end
  local tank = self:_get_tank(self._interact_id)
  if config_id and self._cur_area_exhibits[config_id] and tank then
    local creature_entity = tank:GetCreatureEntityByConfigId(config_id)
    local cam_point_trans = UIUtil.find_trans(tank.transform, "CameraPoint")
    if not is_null(creature_entity) and not is_null(cam_point_trans) and creature_entity.IsValid then
      CsGameplayUtilitiesCameraUtil.PushGalleryDisplayState(creature_entity, cam_point_trans.rotation)
      self._is_display_camera_pushed = true
      return
    end
  end
  self:_set_camera_to_exhibit()
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.onExhibitInfoUpdated, pack(self, M._refresh_exhibit_view))
  self:add_evt_listener(EventID.onMuseumDonateInfoUpdated, pack(self, M._refresh_creature_info))
  self:add_evt_listener(EventID.onAfterLanguageChange, pack(self, M._refresh_replace_dropdown_text))
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Esc, self._btn_close)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

return M
