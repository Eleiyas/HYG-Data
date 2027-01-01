local M = G.Class("GalleryHandbookPanel", G.UIWindow)
local base = G.UIWindow
local gallery_util = require("UI/Gallery/GalleryUtil")
local collection_item_container_name = "UI/Gallery/GalleryHandbookItem"
local gallery_handbook_detail_panel_class_name = "UI/Gallery/GalleryHandbookDetailPanel"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Gallery/GalleryHandbookPanel"
  self.config.type = EUIType.Page
  self.config.input_lock_type = input_lock_type.lock_all
end

function M:on_create()
  base.on_create(self)
  self:bind_callbacks()
  self._trans_tabs = {}
  self._collection_item_containers = {}
  self._comparator_dropdown_options = {}
  self._filter_dropdown_options = {}
  self._gallery_handbook_detail_panel = self:add_panel(gallery_handbook_detail_panel_class_name, self._trans_gallery_handbook_detail_panel)
end

function M:_activate_bg(img)
  UIUtil.set_image(self._img_bg, img, self:get_load_proxy())
end

function M:_close_dropdowns()
  UIUtil.set_active(self._trans_comparator_dropdown, false)
  UIUtil.set_active(self._trans_filter_dropdown, false)
end

function M:on_enable()
  base.on_enable(self)
  self._is_loading_bg_scene = true
  BGSceneManagerIns:show(function()
    if #self._trans_tabs > 0 then
      local toggle = UIUtil.find_toggle_ex(self._trans_tabs[1], "")
      toggle.isOn = true
      if not is_null(toggle.onValueChanged) then
        toggle.onValueChanged:Invoke(true)
      end
    end
    self._is_loading_bg_scene = false
  end, true)
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.enter_gallery_handbook, "EnterGalleryHandbook", {})
  CsGalleryModuleUtil.OnOpenWanXiangHandbook()
  self._gallery_handbook_detail_panel:set_active(false)
  UIUtil.set_active(self._trans_content, true)
  UIUtil.set_active(self._trans_bg, true)
  self:_close_dropdowns()
  self._handbook_dic = dic_to_table(CsGalleryModuleUtil.HandbookDic)
  self._inited = false
  self:_refresh_comparator_dropdown_list()
  self:_set_comparator(self._comparator_dropdown_options[1])
  self:_refresh_tabs()
  gallery_util.add_coin_panel(self, self._trans_root_coin)
  UIUtil.set_active(self._btn_achievement, gallery_util.is_museum_open())
end

function M:_refresh_tabs()
  local unlocked_gallery_ids = list_to_table(CsGalleryModuleUtil.UnlockedGalleryIds)
  for i, id in ipairs(unlocked_gallery_ids) do
    local trans_tab
    if self._trans_tabs[i] then
      trans_tab = self._trans_tabs[i]
    else
      trans_tab = UIUtil.load_prefab_set_parent(self._trans_tab, self._trans_tab_group, "Tab" .. tostring(i))
      self._trans_tabs[i] = trans_tab
    end
    self:_refresh_tab(trans_tab, id)
  end
  for i = #unlocked_gallery_ids + 1, #self._trans_tabs do
    UIUtil.destroy_go(self._trans_tabs[i])
    self._trans_tabs[i] = nil
  end
end

function M:_refresh_tab(trans_tab, gallery_id)
  if trans_tab == nil or gallery_id == nil then
    Logger.LogError("Invalid arguments for refresh_tab: trans or gallery_id is nil")
    return
  end
  local img_select_icon = UIUtil.find_image(trans_tab, "Select/Icon")
  local txt_select_tab_name = UIUtil.find_text(trans_tab, "Select/TabName/Txt_TabName")
  local img_unselect_icon = UIUtil.find_image(trans_tab, "Unselect/Icon")
  local toggle = UIUtil.find_toggle_ex(trans_tab, "")
  self:bind_callback(toggle, function(is_on)
  end)
  toggle.group = self._toggle_group_tab
  toggle.isOn = false
  local gallery_cfg = ExcelDataUtil.get_value(typeof(BGalleryCfg), gallery_id)
  if gallery_cfg == nil then
    Logger.LogError("GalleryHandbookPanel: Cannot find BGalleryCfg for gallery_id " .. tostring(gallery_id))
    return
  end
  self:bind_callback(toggle, function(is_on)
    self:set_tab_selected(trans_tab, is_on)
    if is_on then
      self._gallery_id = gallery_id
      self._item_ids = list_to_table(CsGalleryModuleUtil.GetItemIdsInGallery(self._gallery_id))
      self._apptype_item_ids_dic = dic_to_table(CsGalleryModuleUtil.GetItemIdsByAppType(self._gallery_id))
      self:_activate_bg(gallery_cfg.bookletbg)
      BGSceneManagerIns:show_bg_img(gallery_cfg.bookletbg, self:get_load_proxy())
      self._inited = false
      self:_refresh_filter_dropdown_list()
      self:_set_filter(self._filter_dropdown_options[1])
      self:_refresh_collection_item_scroller()
      self._inited = true
    end
  end)
  local booklet_logo = gallery_cfg.bookletlogo
  local load_proxy = self:get_load_proxy()
  UIUtil.set_image(img_select_icon, booklet_logo, load_proxy)
  UIUtil.set_image(img_unselect_icon, booklet_logo, load_proxy)
  UIUtil.set_text(txt_select_tab_name, gallery_cfg.bookletname)
end

function M:set_tab_selected(trans_tab, is_selected)
  local trans_select = UIUtil.find_trans(trans_tab, "Select")
  local trans_unselect = UIUtil.find_trans(trans_tab, "Unselect")
  UIUtil.set_active(trans_select, is_selected)
  UIUtil.set_active(trans_unselect, not is_selected)
end

function M:_build_sorted_and_filtered_item_id_list()
  if self._apptype_id_filter == 0 then
    self._sorted_and_filtered_item_id_list = table.clone(self._item_ids)
  elseif table.is_null(self._apptype_item_ids_dic) or self._apptype_item_ids_dic[self._apptype_id_filter] == nil then
    self._sorted_and_filtered_item_id_list = {}
  else
    local item_id_list = list_to_table(self._apptype_item_ids_dic[self._apptype_id_filter])
    self._sorted_and_filtered_item_id_list = item_id_list ~= nil and table.clone(item_id_list) or {}
  end
  table.sort(self._sorted_and_filtered_item_id_list, self._comparator)
end

function M:_refresh_collection_item_scroller()
  self:_build_sorted_and_filtered_item_id_list()
  self._scroller_items:Init(pack(self, M._refresh_collection_item_entry), #self._sorted_and_filtered_item_id_list)
end

function M:_refresh_collection_item_entry(trans, index)
  index = index + 1
  local container_id = trans:GetInstanceID()
  local container = self._collection_item_containers[container_id]
  if container == nil then
    container = self:add_panel(collection_item_container_name, trans)
    self._collection_item_containers[container_id] = container
  end
  local item_id = self._sorted_and_filtered_item_id_list[index]
  local entity_handbook = self._handbook_dic[item_id]
  container:set_data(entity_handbook, item_id)
  local btn = container:get_btn()
  if entity_handbook then
    self:bind_callback(btn, function()
      local donated = entity_handbook.State == gallery_util.EntityHandBookState.HandbookStateCheck
      local extra_data = {
        item_cfg = ExcelDataUtil.get_value(typeof(BItemCfg), item_id),
        donated = donated,
        entity_handbook = entity_handbook
      }
      if not entity_handbook.IsRead then
        entity_handbook.IsRead = true
        container:set_red_mark_state(gallery_util.RedDotState.None)
        if entity_handbook.State == gallery_util.EntityHandBookState.HandbookStateCheck then
          lua_event_module:send_event(lua_event_module.event_type.update_entityhandbook_read_state)
        end
        CsGalleryModuleUtil.ReadHandbook(item_id)
      end
      local btn_return = self._gallery_handbook_detail_panel:get_btn_return()
      self._gallery_handbook_detail_panel:set_extra_data(extra_data)
      self:bind_callback(btn_return, function()
        self:_close_detail_panel()
      end)
      UIUtil.set_active(self._trans_content, false)
      UIUtil.set_active(self._trans_bg, false)
      self._is_loading_show_item = true
      BGSceneManagerIns:show_item(item_id, self._gallery_handbook_detail_panel._trans_item_rect, function(go)
        BGSceneManagerIns:clear_model()
        CsCoroutineManagerUtil.InvokeNextFrame(function()
          BGSceneManagerIns:show_item(item_id, self._gallery_handbook_detail_panel._trans_item_rect, function(go)
            self._gallery_handbook_detail_panel:set_active(true)
            self._is_loading_show_item = false
          end, self.__cname)
        end)
      end, self.__cname)
    end)
  else
    self:bind_callback(btn, function()
    end)
  end
end

function M:_close_detail_panel()
  BGSceneManagerIns:clear_model()
  UIUtil.set_active(self._trans_bg, true)
  UIUtil.set_active(self._trans_content, true)
  self._gallery_handbook_detail_panel:set_active(false)
end

function M:_set_comparator(option)
  self._comparator = option.value
  UIUtil.set_text_by_id(self._txt_comparator, "Gallery_Sort_Format", option.name)
  if self._inited then
    self:_refresh_collection_item_scroller()
  end
end

function M:_set_filter(option)
  self._apptype_id_filter = option.value
  UIUtil.set_text_by_id(self._txt_filter, "Gallery_Filter_Format", option.name)
  if self._inited then
    self:_refresh_collection_item_scroller()
  end
end

function M:_reset_comparator_and_search_keyword()
  self._dropdown_sort.value = 0
  self._comparator = self._dropdown_comparators[self._dropdown_sort.value + 1]
end

function M:_refresh_comparator_dropdown_list()
  self._comparator_dropdown_options = {
    {
      name = UIUtil.get_text_by_id("Gallery_Sort_ByTime"),
      value = function(lhs, rhs)
        return self:gain_time_comparator(lhs, rhs)
      end
    },
    {
      name = UIUtil.get_text_by_id("Gallery_Sort_ByType"),
      value = type_comparator
    }
  }
  self:_refresh_dropdown_list(self._trans_comparator_dropdown, self._comparator_dropdown_options, function(option)
    self:_set_comparator(option)
  end)
end

function M:_refresh_filter_dropdown_list()
  local app_type_cfg = ExcelDataUtil.get_table(typeof(BMusAppTypeCfg) or {}) or {}
  local sorted_app_type_cfg = {}
  for _, cfg in pairs(app_type_cfg) do
    if cfg.galleryid == self._gallery_id then
      table.insert(sorted_app_type_cfg, cfg)
    end
  end
  table.sort(sorted_app_type_cfg, function(a, b)
    return a.id < b.id
  end)
  self._filter_dropdown_options = {
    {
      name = UIUtil.get_text_by_id("Gallery_Filter_All"),
      value = 0
    }
  }
  for _, cfg in ipairs(sorted_app_type_cfg) do
    table.insert(self._filter_dropdown_options, {
      name = cfg.name,
      value = cfg.id
    })
  end
  self:_refresh_dropdown_list(self._trans_filter_dropdown, self._filter_dropdown_options, function(option)
    self:_set_filter(option)
  end)
end

function type_comparator(lhs, rhs)
  local l = ExcelDataUtil.get_value(typeof(BDonationCfg), lhs)
  local r = ExcelDataUtil.get_value(typeof(BDonationCfg), rhs)
  if l.donatetypeid < r.donatetypeid then
    return true
  elseif l.donatetypeid > r.donatetypeid then
    return false
  else
    return lhs < rhs
  end
end

function M:gain_time_comparator(lhs, rhs)
  local l_handbook = self._handbook_dic[lhs]
  local r_handbook = self._handbook_dic[rhs]
  if l_handbook == nil and r_handbook == nil then
    local l_donatecfg = ExcelDataUtil.get_value(typeof(BDonationCfg), lhs)
    local r_donatecfg = ExcelDataUtil.get_value(typeof(BDonationCfg), rhs)
    if l_donatecfg.donatetypeid < r_donatecfg.donatetypeid then
      return true
    elseif l_donatecfg.donatetypeid > r_donatecfg.donatetypeid then
      return false
    else
      return lhs < rhs
    end
  elseif l_handbook == nil then
    return false
  elseif r_handbook == nil then
    return true
  end
  if l_handbook.Time > r_handbook.Time then
    return true
  elseif l_handbook.Time < r_handbook.Time then
    return false
  else
    local l_donatecfg = ExcelDataUtil.get_value(typeof(BDonationCfg), lhs)
    local r_donatecfg = ExcelDataUtil.get_value(typeof(BDonationCfg), rhs)
    if l_donatecfg.donatetypeid < r_donatecfg.donatetypeid then
      return true
    elseif l_donatecfg.donatetypeid > r_donatecfg.donatetypeid then
      return false
    else
      return lhs < rhs
    end
  end
end

function M:_refresh_dropdown_list(trans_list, option_list, on_value_changed)
  local trans_sort_type_bg = UIUtil.find_trans(trans_list, "Template/Viewport/trans_sort_type_bg")
  local trans_sort_type_item = UIUtil.find_trans(trans_sort_type_bg, "obj_sort_type_item")
  local existing_option_count = trans_sort_type_bg.childCount
  for i, option in ipairs(option_list) do
    local option_trans
    if i < existing_option_count then
      option_trans = trans_sort_type_bg:GetChild(i)
    else
      option_trans = UIUtil.load_prefab_set_parent(trans_sort_type_item.gameObject, trans_sort_type_bg, "Option_" .. option.name, false)
    end
    self:_refresh_dropdown_option(trans_list, option_trans, option, on_value_changed)
  end
  for i = #option_list + 2, existing_option_count do
    UIUtil.destroy_go(trans_sort_type_bg:GetChild(i - 1).gameObject)
  end
end

function M:_refresh_dropdown_option(trans_list, trans_option, option, on_value_changed)
  local txt_name = UIUtil.find_text(trans_option, "txt_name")
  local btn_option = UIUtil.find_button(trans_option, "")
  local bg_btn = UIUtil.find_button(trans_list, "bg_btn")
  self:bind_callback(bg_btn, function()
    self:_close_dropdowns()
  end)
  self:bind_callback(btn_option, function()
    on_value_changed(option)
    self:_close_dropdowns()
  end)
  UIUtil.set_text(txt_name, option.name)
end

function M:close_self()
  if not self._is_loading_bg_scene and not self._is_loading_show_item then
    BGSceneManagerIns:hide()
    CsGalleryModuleUtil.OnCloseWanXiangHandbook()
    base.close_self(self)
  end
end

function M:handle_back(action)
  if not self._is_loading_bg_scene and not self._is_loading_show_item then
    if self._gallery_handbook_detail_panel.is_active then
      self:_close_detail_panel()
    else
      self:close_self()
    end
  end
  action.handled = true
end

function M:on_destroy()
  if self.is_active then
    BGSceneManagerIns:clear_model()
    BGSceneManagerIns:hide()
    CsGalleryModuleUtil.OnCloseWanXiangHandbook()
  end
  if not is_null(self._scroller_items) then
    self._scroller_items:Close()
  end
  base.on_destroy(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.Back, M.handle_back)
end

function M:bind_callbacks()
  self:bind_callback(self._btn_close, pack(self, M.close_self))
  self:bind_callback(self._btn_comparator, function()
    self:_close_dropdowns()
    UIUtil.set_active(self._trans_comparator_dropdown, true)
  end)
  self:bind_callback(self._btn_filter, function()
    self:_close_dropdowns()
    UIUtil.set_active(self._trans_filter_dropdown, true)
  end)
  self:bind_callback(self._btn_achievement, function()
    UIManagerInstance:open("UI/Gallery/GalleryAchievementPanel")
  end)
end

return M
