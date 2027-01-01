local M = G.Class("DIYHandbookNewPage", G.UIWindow)
local base = G.UIWindow
local tab_item_cls_name = "UI/Recipe/DIYHandbookTabItem"
local card_item_cls_name = "UI/Recipe/DIYCardItem"
local filter_panel_cls = "UI/MiniPlanetDIY/AvatarInfoEditorFilterPanel"
local type_state = {work_table = 0, handbook = 1}
local tab_state = {
  mobile_no_second = 0,
  mobile_has_second = 1,
  pc_no_second = 2,
  pc_has_second = 3
}
local empty_state = {
  normal = 0,
  filter_empty = 1,
  tab_empty = 2
}
local tab_title_text_id = "DIYHandbook_Subpage_Name"
local data_state = {has_temp_task = 0, no_temp_task = 1}
local sort_state = {ascending = 0, descending = 1}
local sort_dialog_pos_state = 1
local unuse_scene_handbook = 4
local tab_id = {all = "__all__", like = "__like__"}
local fixed_tab_icon = {
  [tab_id.all] = "UISprite/Load/TabIcon/Icon_Common_Tab_All.png",
  [tab_id.like] = "UISprite/Load/TabIcon/Tab_Icon_Card_Collect.png"
}
local fixed_tab_name_text_id = {
  [tab_id.all] = "diyuicfg_name_1",
  [tab_id.like] = "diyuicfg_name_2"
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Recipe/DIYHandbookPage"
  self.config.type = EUIType.Page
  self.config.input_lock_type = input_lock_type.lock_all
  self._is_close = false
  self._is_card_click_locked = false
  self._cur_tab_id = nil
  self._cur_sub_tab_id = nil
  self._classify_infos = nil
  self._check_tag_cache = nil
  self._valid_tab_cache = nil
  self._tabs = nil
  self._sub_tabs = nil
  self._card_items = nil
  self._task_card_items = nil
  self._card_parent = nil
  self._task_card_parent = nil
  self._cur_card_cls = nil
  self._sort_type = recipe_module.diy_handbook_sort_type.theme
  self._is_descending = false
  self._only_can_make = false
  self._temp_tracking_index = nil
  self._filter_panel = nil
  self._filter_group = nil
  self._filter_id_list = nil
  self._filter_tag_list = nil
  self._filter_text = nil
end

function M:on_create()
  base.on_create(self)
  self._tabs = {
    pc = {},
    mobile = {}
  }
  self._sub_tabs = {
    pc = {},
    mobile = {}
  }
  self._card_items = {}
  self._task_card_items = {}
  self._card_parent = self._obj_item.transform.parent
  self._task_card_parent = self._obj_task_item.transform.parent
  UIUtil.set_active(self._obj_item, false)
  UIUtil.set_active(self._obj_task_item, false)
  UIUtil.set_active(self._obj_pc_tog, false)
  UIUtil.set_active(self._obj_pc_sub_tog, false)
  UIUtil.set_active(self._obj_mobile_tog, false)
  UIUtil.set_active(self._obj_mobile_sub_tog, false)
  self._filter_panel = self:add_panel_async(filter_panel_cls, nil, self.trans)
  self:_add_btn_listener()
  self:set_ui_culling(self.rect_trans, 2)
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  self._is_card_click_locked = false
  local extra_data = self:get_extra_data() or {}
  self._temp_tracking_index = extra_data.temp_tracking_index
  self._only_can_make = not_null(self._tog_can_make) and self._tog_can_make.isOn or false
  EventCenter.Broadcast(EventID.LuaSetOverheadHintShowState, false)
  EventCenter.Broadcast(EventID.LuaSetHandBookOpenBy, recipe_module.is_tool_table and 1 or 2)
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.enter_diy_handbook, "EnterDiyHandbook", {})
  CsDIYToolTableModuleUtil.RefreshCurTaskFilterList()
  local is_resume = self._cur_tab_id ~= nil
  self:_refresh(is_resume)
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_close()
  EventCenter.Broadcast(EventID.LuaSetOverheadHintShowState, true)
  EventCenter.Broadcast(EventID.LuaSetHandBookOpenBy, 0)
  self._cur_tab_id = nil
  self._cur_sub_tab_id = nil
  self:_reset_filter_state()
  base.on_close(self)
end

function M:_reset_filter_state()
  self._filter_id_list = nil
  self._filter_tag_list = nil
  self._filter_group = nil
  self._filter_text = nil
  if not is_null(self._filter_panel) then
    self._filter_panel:clear_search()
    self._filter_panel:clear_choose_group_info()
    if self._filter_panel.is_active then
      self._filter_panel:change_state(EUIState.Hide)
    end
  end
  self._only_can_make = false
  if not_null(self._tog_can_make) then
    self._tog_can_make:SetIsOnWithoutNotify(false)
  end
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.recipe_data_change, function()
    self:_refresh(true)
  end)
  self:add_evt_listener(EventID.onAfterLanguageChange, function()
    self:_refresh(true)
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.Back, M._on_back, ActionType.EType.ButtonPressed)
end

function M:_on_back()
  if not is_null(self._filter_panel) and self._filter_panel:try_handle_back() then
    return
  end
  self:_on_btn_close_click()
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  self:bind_callback(self._btn_group, pack(self, M._on_btn_group_click))
  self:bind_callback(self._tog_sort, function(is_on)
    if is_on then
      self:_open_sort_dialog()
    end
  end)
  self:bind_callback(self._tog_can_make, function(is_on)
    self._only_can_make = is_on
    self:_refresh()
  end)
  self:bind_callback(self._btn_filter, pack(self, M._on_btn_filter_click))
end

function M:close_page()
  self:_on_btn_close_click()
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  EventCenter.Broadcast(EventID.Performance.OnDIYHandBookClose, 0)
  self:close_self()
end

function M:_on_btn_group_click()
  if self._is_close then
    return
  end
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.furnish_recipe_show, "SwitchRecipe", {type = "Group"})
  recipe_module:open_recipe_group_new_page()
end

function M:_open_sort_dialog()
  local options = {}
  local selected_index = 1
  for i, sort_type in ipairs(recipe_module.diy_handbook_sort_type_list) do
    table.insert(options, {
      title = UIUtil.get_text_by_id(recipe_module.diy_handbook_sort_type_txt[sort_type]),
      value = sort_type
    })
    if sort_type == self._sort_type then
      selected_index = i
    end
  end
  common_ui_module:open_sort_dialog({
    options = options,
    selected_index = selected_index,
    show_order = true,
    is_descending = self._is_descending,
    on_selected = function(sort_type, _, is_descending)
      self:_on_sort_selected(sort_type, is_descending)
    end,
    on_close = function()
      if not_null(self._tog_sort) then
        self._tog_sort:SetIsOnWithoutNotify(false)
      end
    end,
    align_target = self._trans_tog_sort,
    pos_state = sort_dialog_pos_state
  })
end

function M:_on_sort_selected(sort_type, is_descending)
  self._sort_type = sort_type or self._sort_type
  self._is_descending = is_descending == true
  self:_refresh()
end

function M:_on_btn_filter_click()
  if is_null(self._filter_panel) then
    return
  end
  if self._filter_group ~= nil then
    for group_id, filter_info in ipairs(self._filter_group) do
      self._filter_panel:set_choose_group_info(group_id, filter_info)
    end
  else
    self._filter_panel:clear_choose_group_info()
  end
  self._filter_panel:change_state(EUIState.Show)
end

function M:_refresh(keep_scroll)
  local reset = not keep_scroll
  self:_refresh_tabs()
  self:_refresh_sub_tabs()
  local task_ids, other_ids = self:_split_recipe_ids()
  self:_refresh_card_list(self._task_card_items, self._task_card_parent, self._obj_task_item, task_ids, reset)
  self:_refresh_card_list(self._card_items, self._card_parent, self._obj_item, other_ids, reset)
  self:_refresh_state_group(0 < #task_ids, #task_ids + #other_ids)
  if reset then
    self:_scroll_to_top()
  else
    self._scroll_top_token = (self._scroll_top_token or 0) + 1
  end
  self:_refresh_sort_ui()
  self:_refresh_filter_tips()
  self:_refresh_red_point()
end

function M:_replay_enter_anim(items, count)
  for i = 1, count do
    local cls = items[i]
    if cls ~= nil and cls.is_active then
      cls:play_enter_anim()
    end
  end
end

function M:_deactivate_all(items)
  for i = 1, #items do
    items[i]:set_active(false, true)
  end
end

function M:_get_platform_key()
  return InputManagerIns:is_key_mouse() and "pc" or "mobile"
end

function M:_get_tab_template(platform_key)
  if platform_key == "pc" then
    return self._obj_pc_tog, self._trans_pc_tog_parent
  end
  return self._obj_mobile_tog, self._trans_mobile_tog_parent
end

function M:_get_sub_tab_template(platform_key)
  if platform_key == "pc" then
    return self._obj_pc_sub_tog, self._trans_pc_sub_tog_parent
  end
  return self._obj_mobile_sub_tog, self._trans_mobile_sub_tog_parent
end

function M:_refresh_tabs()
  local platform_key = self:_get_platform_key()
  local tab_infos = self:_get_tab_infos()
  if self._cur_tab_id == nil and tab_infos[1] ~= nil then
    self._cur_tab_id = tab_infos[1].id
  end
  local items = self._tabs[platform_key]
  local template, parent = self:_get_tab_template(platform_key)
  for i, info in ipairs(tab_infos) do
    local cls = items[i]
    if cls == nil then
      local trans = parent:AddChildFromPrefab(template.transform, tostring(i))
      UIUtil.set_active(trans, true)
      cls = self:add_panel(tab_item_cls_name, trans.gameObject, {
        on_click = pack(self, M._on_tab_click)
      })
      items[i] = cls
    end
    cls:set_active(true)
    cls:set_data(info.id, info.icon)
  end
  for i = #tab_infos + 1, #items do
    items[i]:set_active(false)
  end
  for i, info in ipairs(tab_infos) do
    items[i]:set_select(info.id == self._cur_tab_id)
  end
  self:_replay_enter_anim(items, #tab_infos)
  UIUtil.set_text(self._txt_tab_title, self:_get_tab_title(tab_infos))
end

function M:_get_tab_title(tab_infos)
  local tab_name = self:_get_cur_tab_name(tab_infos)
  local sub_infos = self:_get_cur_sub_tab_infos()
  if #sub_infos <= 0 then
    return tab_name
  end
  local cur_sub_id = self._cur_sub_tab_id or tab_id.all
  for _, info in ipairs(sub_infos) do
    if info.id == cur_sub_id then
      return UIUtil.get_text_by_id(tab_title_text_id, tab_name, info.name or "")
    end
  end
  return tab_name
end

function M:_get_cur_tab_name(tab_infos)
  for _, info in ipairs(tab_infos) do
    if info.id == self._cur_tab_id then
      return info.name or ""
    end
  end
  return ""
end

function M:_refresh_sub_tabs()
  local platform_key = self:_get_platform_key()
  local sec_list = self:_get_cur_sub_tab_infos()
  local items = self._sub_tabs[platform_key]
  local template, parent = self:_get_sub_tab_template(platform_key)
  for i, sec in ipairs(sec_list) do
    local cls = items[i]
    if cls == nil then
      local trans = parent:AddChildFromPrefab(template.transform, tostring(i))
      UIUtil.set_active(trans, true)
      cls = self:add_panel(tab_item_cls_name, trans.gameObject, {
        on_click = pack(self, M._on_sub_tab_click)
      })
      items[i] = cls
    end
    cls:set_active(true)
    cls:set_data(sec.id, sec.icon)
  end
  for i = #sec_list + 1, #items do
    items[i]:set_active(false)
  end
  for i, sec in ipairs(sec_list) do
    items[i]:set_select(sec.id == (self._cur_sub_tab_id or tab_id.all))
  end
  self:_replay_enter_anim(items, #sec_list)
end

function M:_refresh_card_list(items, parent, template, recipe_ids, reset)
  local count = #recipe_ids
  if reset then
    self:_deactivate_all(items)
  end
  for i = 1, count do
    local cls = items[i]
    if cls == nil then
      local trans = parent:AddChildFromPrefab(template.transform, tostring(i))
      UIUtil.set_active(trans, true)
      cls = self:add_panel(card_item_cls_name, trans.gameObject, {
        on_click = pack(self, M._on_card_click)
      })
      items[i] = cls
    end
    cls:set_active(true)
    cls:set_data(recipe_ids[i], i)
  end
  if reset then
    return
  end
  for i = count + 1, #items do
    items[i]:set_active(false, true)
  end
  self:_replay_enter_anim(items, count)
end

function M:_scroll_to_top()
  local scroll = self._scroll_card
  if is_null(scroll) and not_null(self._card_parent) then
    scroll = self._card_parent:GetComponentInParent(typeof(CS.UnityEngine.UI.ScrollRect))
    self._scroll_card = scroll
  end
  if is_null(scroll) then
    return
  end
  self._scroll_top_token = (self._scroll_top_token or 0) + 1
  local token = self._scroll_top_token
  CsCoroutineManagerUtil.InvokeNextFrame(function()
    if not (token == self._scroll_top_token and self.is_active) or is_null(scroll) then
      return
    end
    if not_null(scroll.content) then
      LayoutRebuilder.ForceRebuildLayoutImmediate(scroll.content)
    end
    scroll:StopMovement()
    scroll.verticalNormalizedPosition = 1
    if not_null(scroll.verticalScrollbar) then
      scroll.verticalScrollbar:SetValueWithoutNotify(1)
    end
  end)
end

function M:_on_tab_click(cls)
  if cls == nil or self._cur_tab_id == cls.id then
    return
  end
  self._cur_tab_id = cls.id
  self._cur_sub_tab_id = nil
  self:_refresh()
end

function M:_on_sub_tab_click(cls)
  if cls == nil then
    return
  end
  local new_sub = cls.id ~= tab_id.all and cls.id or nil
  if self._cur_sub_tab_id == new_sub then
    return
  end
  self._cur_sub_tab_id = new_sub
  self:_refresh()
end

function M:_on_card_click(cls)
  if self._is_card_click_locked or self._is_close then
    return
  end
  if not (cls and cls.recipe_id) or cls.recipe_id <= 0 then
    Logger.LogError("DIYHandbookNewPage:_on_card_click cls invalid or recipe_id<=0")
    return
  end
  self._is_card_click_locked = true
  if self._cur_card_cls ~= nil and self._cur_card_cls ~= cls then
    self._cur_card_cls:set_select(false)
  end
  self._cur_card_cls = cls
  local show_ids = self:_get_cur_recipe_ids()
  local click_index = 0
  for i, recipe_id in ipairs(show_ids) do
    if recipe_id == cls.recipe_id then
      click_index = i
      break
    end
  end
  recipe_module:set_cur_recipe_index(click_index)
  recipe_module:open_diy_recipe_info_page(cls.recipe_id, show_ids)
end

function M:_refresh_state_group(has_temp_task, card_count)
  if not_null(self._state_group_type) then
    self._state_group_type:SetState(recipe_module.is_tool_table and type_state.work_table or type_state.handbook)
  end
  if not_null(self._state_group_tab) then
    local has_second = #self:_get_cur_sub_tab_infos() > 0
    local is_pc = self:_get_platform_key() == "pc"
    local tab_group_state
    if is_pc then
      tab_group_state = has_second and tab_state.pc_has_second or tab_state.pc_no_second
    else
      tab_group_state = has_second and tab_state.mobile_has_second or tab_state.mobile_no_second
    end
    self._state_group_tab:SetState(tab_group_state)
  end
  if not_null(self._state_group_data) then
    self._state_group_data:SetState(has_temp_task and data_state.has_temp_task or data_state.no_temp_task)
  end
  if not_null(self._state_group) then
    local group_state = empty_state.normal
    if (card_count or 0) <= 0 then
      group_state = self:_has_filter() and empty_state.filter_empty or empty_state.tab_empty
    end
    self._state_group:SetState(group_state)
  end
end

function M:_refresh_sort_ui()
  UIUtil.set_text(self._txt_tog_info, self:_get_cur_sort_type_name())
  if not_null(self._state_tog) then
    self._state_tog:SetState(self._is_descending and sort_state.descending or sort_state.ascending)
  end
end

function M:_refresh_filter_tips()
  local show = self:_has_filter() and string.is_valid(self._filter_text)
  if not_null(self._trans_filter_tips) then
    UIUtil.set_active(self._trans_filter_tips, show)
  end
  if show and not_null(self._txt_filter_tips) then
    UIUtil.set_text(self._txt_filter_tips, self._filter_text)
  end
end

function M:_get_cur_sort_type_name()
  local text_id = recipe_module.diy_handbook_sort_type_txt[self._sort_type]
  return string.is_valid(text_id) and UIUtil.get_text_by_id(text_id) or ""
end

function M:_refresh_red_point()
  if is_null(self._group_red_point) then
    return
  end
  self._group_red_point:ShowRedPoint(RedPointType.None)
end

function M:_get_classify_infos()
  if self._classify_infos ~= nil then
    return self._classify_infos
  end
  self._classify_infos = list_to_table(BFurnTagClassifyCfg.GetClassifyInfos()) or {}
  return self._classify_infos
end

function M:_check_cfg_valid(cfg)
  if is_null(cfg) then
    return false
  end
  local count = cfg.unusesceneLength or 0
  for i = 0, count - 1 do
    if cfg:unusescene(i) == unuse_scene_handbook then
      return false
    end
  end
  return true
end

function M:_is_tab_valid(classify_tag)
  if not string.is_valid(classify_tag) then
    return false
  end
  if self._valid_tab_cache == nil then
    self._valid_tab_cache = {}
  end
  local cached = self._valid_tab_cache[classify_tag]
  if cached ~= nil then
    return cached
  end
  local is_valid = false
  for _, cfg in ipairs(list_to_table(BFurnTagClassifyCfg.GetCfgsByTag(classify_tag)) or {}) do
    if self:_check_cfg_valid(cfg) then
      is_valid = true
      break
    end
  end
  self._valid_tab_cache[classify_tag] = is_valid
  return is_valid
end

function M:_get_localized_classify_name(classify_tag, is_first_level, fallback_name)
  for _, cfg in ipairs(list_to_table(BFurnTagClassifyCfg.GetCfgsByTag(classify_tag)) or {}) do
    local cfg_name
    if is_first_level and cfg.fsttagtype == classify_tag then
      cfg_name = cfg.fstname
    elseif not is_first_level and cfg.scetagtype == classify_tag then
      cfg_name = cfg.secname
    end
    if string.is_valid(cfg_name) then
      return cfg_name
    end
  end
  return fallback_name or ""
end

function M:_get_tab_infos()
  local infos = {}
  table.insert(infos, {
    id = tab_id.all,
    name = UIUtil.get_text_by_id(fixed_tab_name_text_id[tab_id.all]),
    icon = fixed_tab_icon[tab_id.all]
  })
  table.insert(infos, {
    id = tab_id.like,
    name = UIUtil.get_text_by_id(fixed_tab_name_text_id[tab_id.like]),
    icon = fixed_tab_icon[tab_id.like]
  })
  for _, lv1 in ipairs(self:_get_classify_infos()) do
    if string.is_valid(lv1.id) and self:_is_tab_valid(lv1.id) then
      table.insert(infos, {
        id = lv1.id,
        name = self:_get_localized_classify_name(lv1.id, true, lv1.name),
        icon = lv1.iconPath
      })
    end
  end
  return infos
end

function M:_get_cur_sub_tab_infos()
  if self._cur_tab_id == nil or self._cur_tab_id == tab_id.all or self._cur_tab_id == tab_id.like then
    return {}
  end
  local subs = {}
  for _, lv1 in ipairs(self:_get_classify_infos()) do
    if lv1.id == self._cur_tab_id then
      for _, lv2 in ipairs(list_to_table(lv1.secondClassifyInfos) or {}) do
        if string.is_valid(lv2.id) and self:_is_tab_valid(lv2.id) then
          table.insert(subs, {
            id = lv2.id,
            name = self:_get_localized_classify_name(lv2.id, false, lv2.name),
            icon = lv2.iconPath
          })
        end
      end
      break
    end
  end
  if #subs == 0 then
    return subs
  end
  table.insert(subs, 1, {
    id = tab_id.all,
    name = UIUtil.get_text_by_id(fixed_tab_name_text_id[tab_id.all]),
    icon = fixed_tab_icon[tab_id.all]
  })
  return subs
end

function M:_build_check_tag_list(classify_tag)
  if not string.is_valid(classify_tag) then
    return {}
  end
  if self._check_tag_cache == nil then
    self._check_tag_cache = {}
  end
  local cached = self._check_tag_cache[classify_tag]
  if cached ~= nil then
    return cached
  end
  local tag_set = {}
  local tag_list = {}
  for _, cfg in ipairs(list_to_table(BFurnTagClassifyCfg.GetCfgsByTag(classify_tag)) or {}) do
    if self:_check_cfg_valid(cfg) then
      local tag
      if string.is_valid(cfg.thirdtagtype) then
        tag = cfg.thirdtagtype
      elseif string.is_valid(cfg.scetagtype) then
        tag = cfg.scetagtype
      elseif string.is_valid(cfg.fsttagtype) then
        tag = cfg.fsttagtype
      end
      if string.is_valid(tag) and not tag_set[tag] then
        tag_set[tag] = true
        table.insert(tag_list, tag)
      end
    end
  end
  self._check_tag_cache[classify_tag] = tag_list
  return tag_list
end

function M:_is_item_in_classify(item_id, classify_tag)
  local check_tag_list = self:_build_check_tag_list(classify_tag)
  if #check_tag_list <= 0 then
    return false
  end
  return TagUtil.config_has_any_tag_by_string_list(item_id, check_tag_list) or TagUtil.config_has_any_tag_by_uint_list(item_id, check_tag_list)
end

function M:_get_cur_recipe_ids()
  if self._cur_tab_id == nil then
    return {}
  end
  local has_filter = self:_has_filter()
  local kept = {}
  for recipe_id, _ in pairs(recipe_module:get_all_recipe_data() or {}) do
    local recipe_cfg = recipe_module:get_recipe_cfg_by_id(recipe_id)
    if not is_null(recipe_cfg) and self:_check_pass(recipe_id, recipe_cfg, has_filter) then
      table.insert(kept, recipe_id)
    end
  end
  return self:_sort_recipe_ids(kept)
end

function M:_check_pass(recipe_id, recipe_cfg, has_filter)
  local item_id = recipe_cfg.itemid
  if not recipe_module.is_tool_table and recipe_module:get_task_recipe_cfg(recipe_id) ~= nil then
    return false
  end
  if self._cur_tab_id == tab_id.like then
    local recipe_data = recipe_module:get_recipe_data_by_id(recipe_id)
    if recipe_data == nil or not recipe_data.IsLike then
      return false
    end
  elseif self._cur_tab_id ~= tab_id.all then
    local classify_tag = self._cur_sub_tab_id or self._cur_tab_id
    if not self:_is_item_in_classify(item_id, classify_tag) then
      return false
    end
  end
  if self._only_can_make and not recipe_module:check_can_make(recipe_id, recipe_cfg) then
    return false
  end
  if has_filter and not self:_is_item_filtered(item_id) then
    return false
  end
  return true
end

function M:_sort_recipe_ids(recipe_ids)
  if #recipe_ids <= 1 then
    return recipe_ids
  end
  local sorted = recipe_module:sort_recipe_id(recipe_ids, self._sort_type, not self._is_descending, self._temp_tracking_index) or {}
  local ret = {}
  for _, entry in ipairs(sorted) do
    table.insert(ret, entry.id)
  end
  return ret
end

function M:_has_filter()
  return self._filter_group ~= nil or self._filter_id_list ~= nil or self._filter_tag_list ~= nil
end

function M:_is_item_filtered(item_id)
  if self._filter_id_list and #self._filter_id_list > 0 and table.contains(self._filter_id_list, item_id) then
    return true
  end
  if self._filter_tag_list and 0 < #self._filter_tag_list and (TagUtil.config_has_any_tag_by_string_list(item_id, self._filter_tag_list) or TagUtil.config_has_any_tag_by_uint_list(item_id, self._filter_tag_list)) then
    return true
  end
  if self._filter_group then
    local has_non_empty_group = false
    for _, filter_info in ipairs(self._filter_group) do
      if filter_info.tags and 0 < #filter_info.tags then
        has_non_empty_group = true
        local group_matched = TagUtil.config_has_any_tag_by_string_list(item_id, filter_info.tags) or TagUtil.config_has_any_tag_by_uint_list(item_id, filter_info.tags)
        if not group_matched then
          return false
        end
      end
      if filter_info.ids then
        local group_matched = false
        local has_ids = false
        for _, target_ids in pairs(filter_info.ids) do
          has_non_empty_group = true
          has_ids = true
          if table.contains(target_ids, item_id) then
            group_matched = true
            break
          end
        end
        if has_ids and not group_matched then
          return false
        end
      end
    end
    if has_non_empty_group then
      return true
    end
  end
  return false
end

function M:apply_filter(id_list, tag_list, text)
  self._filter_id_list = table.shallow_copy(id_list)
  self._filter_tag_list = table.shallow_copy(tag_list)
  self._filter_group = nil
  self._filter_text = text
  self:_refresh()
end

function M:apply_filter_group(filter_group, text, ownership_type, search_id_list)
  if filter_group == nil then
    self._filter_group = nil
  else
    self._filter_group = {}
    for _, group_data in ipairs(filter_group) do
      local copy_group = {
        tags = table.shallow_copy(group_data.tags),
        ids = {}
      }
      for sub_group_id, target_ids in pairs(group_data.ids) do
        copy_group.ids[sub_group_id] = table.shallow_copy(target_ids)
      end
      table.insert(self._filter_group, copy_group)
    end
  end
  self._filter_id_list = search_id_list and 0 < #search_id_list and table.shallow_copy(search_id_list) or nil
  self._filter_tag_list = nil
  self._filter_text = text
  self:_refresh()
end

function M:clear_filter()
  self._filter_id_list = nil
  self._filter_tag_list = nil
  self._filter_group = nil
  self._filter_text = nil
  if not is_null(self._filter_panel) then
    self._filter_panel:clear_search()
  end
  self:_refresh()
end

function M:get_filter_item_count_map()
  local count_map = {}
  local skip_task_recipe = not recipe_module.is_tool_table
  for recipe_id, _ in pairs(recipe_module:get_all_recipe_data() or {}) do
    local recipe_cfg = recipe_module:get_recipe_cfg_by_id(recipe_id)
    if not is_null(recipe_cfg) and recipe_cfg.itemid > 0 and (not skip_task_recipe or recipe_module:get_task_recipe_cfg(recipe_id) == nil) then
      count_map[recipe_cfg.itemid] = (count_map[recipe_cfg.itemid] or 0) + 1
    end
  end
  return count_map
end

function M:_split_recipe_ids()
  local task_ids = {}
  local other_ids = {}
  for _, recipe_id in ipairs(self:_get_cur_recipe_ids()) do
    local recipe_cfg = recipe_module:get_recipe_cfg_by_id(recipe_id)
    if not is_null(recipe_cfg) then
      if recipe_module:get_task_recipe_cfg(recipe_id) ~= nil and CsDIYToolTableModuleUtil.IsInTask(recipe_cfg.itemid) then
        table.insert(task_ids, recipe_id)
      else
        table.insert(other_ids, recipe_id)
      end
    end
  end
  return task_ids, other_ids
end

function M:on_destroy()
  self._tabs = nil
  self._sub_tabs = nil
  self._card_items = nil
  self._task_card_items = nil
  self._card_parent = nil
  self._task_card_parent = nil
  self._cur_card_cls = nil
  self._classify_infos = nil
  self._check_tag_cache = nil
  self._valid_tab_cache = nil
  self._filter_panel = nil
  self._filter_group = nil
  self._filter_id_list = nil
  self._filter_tag_list = nil
  self._filter_text = nil
  base.on_destroy(self)
end

return M
