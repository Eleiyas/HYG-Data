local M = G.Class("PhotoAlbumPage", G.UIWindow)
local base = G.UIWindow
local photo_album_item_path = "UI/PhotoAlbum/PhotoAlbumItem"
local photo_album_tab_path = "UI/PhotoAlbum/PhotoAlbumTab"
local vector2 = Vector2(0, 0)
local EMPTY_TABLE = {}
local album_tab_type = {
  album_local = 1,
  album_share = 2,
  album_like = 3,
  album_task = 4
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/PhotoAlbum/PhotoAlbumPage"
  self.config.type = EUIType.Page
  self._all_photo_data = {}
  self._all_photo_items = {}
  self._min_row_num = 4
  self._item_per_row = 0
  self._min_item_num = 0
  self._is_multiple_state = false
  self._multiple_selected_count = 0
  self._multiple_selected_photos = {}
  self._is_single_select_mode = false
  self._single_select_callback = nil
  self._last_selected_photo_id = nil
  self._is_multiple_select_mode = false
  self._multiple_mode_select_callback = nil
  self._multiple_mode_max_select_num = 0
  self._multiple_mode_initial_selected_photos = {}
  self._multiple_mode_disable_tabs = {}
  self._multiple_mode_select_condition = nil
  self._photo_list_filter = nil
  self._multiselect_tip_text_id = nil
  self._max_set_photo_count_per_frame = 12
  self._all_album_tabs = {}
  self._cur_select_tab = album_tab_type.album_local
  local type = CsLocalSaveDataUtil.GetInt(LocalSaveID.AlbumSelectType)
  if type ~= 0 then
    self._cur_select_tab = type
  end
  self._local_photo_data = {}
  self._liked_photo_data = {}
  self._liked_photo_ids = {}
  self._share_photo_data = {}
  self._task_photo_data = {}
  self._all_photo_data_map = {}
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self:set_ui_culling(self.rect_trans, 2)
  local grid_layout = self._lst_photo:GetComponent(typeof(CS.UnityEngine.UI.GridLayoutGroup))
  if not_null(grid_layout) then
    grid_layout.enabled = false
  end
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnXhsCreatorLevelUpdated, pack(self, M._on_creator_level_updated))
  self:add_evt_listener(EventID.LuaPhotoClientLocalDeleteByPhotoId, pack(self, M._on_photo_client_local_delete))
  self:add_evt_listener(EventID.LuaPhotoClientLocalDeleteByFileKeys, pack(self, M._on_photo_client_local_delete))
  self:add_evt_listener(EventID.LuaPhotoFavoriteStateChanged, pack(self, M._on_photo_favorite_state_changed))
end

function M:_on_photo_favorite_state_changed(photo_id)
  if self._cur_select_tab == album_tab_type.album_like then
    local photo = self._all_photo_data_map[photo_id]
    if not_null(photo) and photo.photoId ~= photo_id then
      self:_rebuild_all_data_map()
      self:refresh_album()
      return
    end
    local in_list = false
    for _, liked_photo in ipairs(self._liked_photo_data) do
      if not_null(liked_photo) and liked_photo.photoId == photo_id then
        in_list = true
        break
      end
    end
    local is_liked = not_null(photo) and photo.isFavorite or false
    if in_list ~= is_liked then
      self:refresh_album()
      return
    end
  end
  for _, item in pairs(self._all_photo_items) do
    if item:get_photo_id() == photo_id then
      item:refresh_like_state()
      break
    end
  end
end

function M:_on_photo_client_local_delete()
  self:_refresh()
  if self._is_multiple_state then
    for photo_id, _ in pairs(self._multiple_selected_photos) do
      if not self._all_photo_data_map[photo_id] then
        self._multiple_selected_photos[photo_id] = nil
        self._multiple_selected_count = math.max(0, self._multiple_selected_count - 1)
        if self._last_selected_photo_id == photo_id then
          self._last_selected_photo_id = nil
        end
      end
    end
    UIUtil.set_text_by_id(self._txt_select, "PhotoAlbumPage_txt_select_9", self._multiple_selected_count)
    self:_set_multi_mode_confirm_btn_txt()
    self:_refresh_confirm_btn_state()
  end
end

function M:_on_creator_level_updated()
  if self._cur_select_tab ~= album_tab_type.album_like then
    return
  end
  self:refresh_album_photo_num()
end

function M:on_enable()
  base.on_enable(self)
  local extra_data = self:get_extra_data() or {}
  self._is_single_select_mode = extra_data.is_single_select_mode or false
  self._single_select_callback = extra_data.single_select_callback
  self._last_selected_photo_id = nil
  self._is_multiple_select_mode = extra_data.is_multiple_select_mode or false
  self._multiple_mode_select_callback = extra_data.multiple_mode_select_callback
  self._multiple_mode_max_select_num = extra_data.multiple_mode_max_select_num or 0
  self._multiple_mode_initial_selected_photos = extra_data.multiple_mode_initial_selected_photos or {}
  self._multiple_mode_disable_tabs = extra_data.multiple_mode_disable_tabs or {}
  self._multiple_mode_select_condition = extra_data.multiple_mode_select_condition
  self._photo_list_filter = extra_data.photo_list_filter
  self._multiselect_tip_text_id = extra_data.multiselect_tip_text_id
  self:_refresh_multiselect_tip()
  if self._is_multiple_select_mode or self._is_single_select_mode then
    self._cur_select_tab = 1
    CsLocalSaveDataUtil.SetInt(LocalSaveID.AlbumSelectType, self._cur_select_tab)
  end
  little_corner_module:ensure_creator_level_info()
  self:refresh_tab_ui()
  self:_to_normal_state()
  self._all_photo_data = {}
  self._all_photo_items = {}
  self._grid_scroller_photo:RegisterValueChangeAction(pack(self, M._on_scroll_value_changed))
  self:_calculate_min_item_num()
  local value = photo_module:get_album_tab_pos(self._cur_select_tab)
  self:_refresh(tonumber(value))
  self:_set_initial_selected_photos()
  self:_set_multi_mode_confirm_btn_txt()
  if self._is_single_select_mode or self._is_multiple_select_mode then
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      self:_to_multiple_state()
      self:_set_tabs_interactable()
    end)
    UIUtil.set_text_by_id(self._txt_title, "Signboard_Selectphoto")
  else
    UIUtil.set_text_by_id(self._txt_title, "PhotoAlbumPage_Text_6")
  end
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  self:_refresh_multiple_btn_state()
end

function M:on_disable()
  base.on_disable(self)
  self._album_save_operation_id = (self._album_save_operation_id or 0) + 1
  self:_unlock_album_save_input()
  self._is_single_select_mode = false
  self._single_select_callback = nil
  self._multiselect_tip_text_id = nil
  self:_refresh_multiselect_tip()
  self:_to_normal_state()
  self:_clear()
end

function M:on_destroy()
  base.on_destroy(self)
  if is_null(self._grid_scroller_photo) == false then
    self._grid_scroller_photo:Close()
  end
  self:_clear()
  self._is_multiple_select_mode = false
  self._multiple_mode_select_callback = nil
  self._multiple_mode_max_select_num = 0
  self._multiple_mode_initial_selected_photos = {}
  self._multiple_mode_disable_tabs = {}
  self._multiple_mode_select_condition = nil
  self._photo_list_filter = nil
  self._multiselect_tip_text_id = nil
end

function M:_add_ui_listener()
  self:bind_close_btn(self._btn_page_close)
  self:bind_callback(self._btn_multi_open, pack(self, M._to_multiple_state))
  self:bind_callback(self._btn_multi_close, pack(self, M._to_normal_state))
  self:bind_callback(self._btn_down, pack(self, M._on_btn_down))
  self:bind_callback(self._btn_delete, pack(self, M._on_btn_delete))
  self:bind_callback(self._btn_share, pack(self, M._on_btn_share))
  self:bind_callback(self._btn_confirm_select, pack(self, M._on_btn_confirm_select))
  self:bind_callback(self._btn_confirm_multi_select, pack(self, M._on_btn_confirm_multi_select))
  self:bind_callback(self._btn_preview, pack(self, M._on_btn_preview))
  self:bind_callback(self._btn_confirm, pack(self, M._on_btn_confirm_select))
end

function M:_on_btn_confirm_select()
  if photo_module:try_block_album_with_tip() then
    return
  end
  if not self._is_single_select_mode then
    return
  end
  if self._multiple_selected_count == 0 then
    UIUtil.show_tips_by_text_id("UI_PhotoAlbum_Multiple_Select_Tips_No_Selected")
    return
  end
  self:close_self()
  local selected_photo
  for _, photo_data in pairs(self._multiple_selected_photos) do
    selected_photo = photo_data
    break
  end
  if self._single_select_callback then
    self._single_select_callback(selected_photo)
  end
end

function M:_on_btn_preview()
  if photo_module:try_block_album_with_tip() then
    return
  end
  if not self._is_single_select_mode then
    return
  end
  if self._multiple_selected_count == 0 then
    UIUtil.show_tips_by_text_id("UI_PhotoAlbum_Multiple_Select_Tips_No_Selected")
    return
  end
  local photo_data = self._multiple_selected_photos[self._last_selected_photo_id]
  self:_open_photo_preview_dialog({photo_data}, photo_data.photoId, photo_module.PreviewMode.SelectPhoto)
end

function M:_on_btn_share()
  if photo_module:try_block_album_with_tip() then
    return
  end
  local max_share_count = 9
  if self._multiple_selected_count == 0 then
    UIUtil.show_tips_by_text_id("UI_PhotoAlbum_Multiple_Select_Tips_No_Selected")
  elseif max_share_count < self._multiple_selected_count then
    UIUtil.show_tips_by_text_id("Photo_Share_Tips2", photo_module:get_share_photo_max_num())
  else
    local share_photos = {}
    for _, photo_data in pairs(self._multiple_selected_photos) do
      table.insert(share_photos, photo_data)
    end
    photo_module:share_photo_multiple(share_photos)
  end
end

function M:_on_btn_confirm_multi_select()
  if photo_module:try_block_album_with_tip() then
    return
  end
  if not self._is_multiple_select_mode then
    return
  end
  if self._multiple_selected_count == 0 then
    UIUtil.show_tips_by_text_id("UI_PhotoAlbum_Multiple_Select_Tips_No_Selected")
    return
  end
  if self._multiple_mode_select_callback then
    self._multiple_mode_select_callback(self._multiple_selected_photos)
  end
  self:close_self()
end

function M:_on_scroll_value_changed(move_dis)
end

function M:_to_normal_state()
  if (self._is_single_select_mode or self._is_multiple_select_mode) and self._is_multiple_state then
    return
  end
  UIUtil.set_active(self._bottom_panel, false)
  UIUtil.set_active(self._btn_multi_open, true)
  UIUtil.set_active(self._btn_multi_close, false)
  UIUtil.set_active(self._btn_confirm_select, false)
  UIUtil.set_active(self._trans_littlecorner_btn_content, false)
  UIUtil.set_active(self._trans_preview_btn, false)
  self:_items_to_normal_state()
  self._multiple_selected_photos = {}
  self._multiple_selected_count = 0
  self._is_multiple_state = false
  self._last_selected_photo_id = nil
end

function M:_to_multiple_state()
  if photo_module:try_block_album_with_tip() then
    return
  end
  UIUtil.set_text_by_id(self._txt_select, "PhotoAlbumPage_txt_select_9", self._multiple_selected_count)
  UIUtil.set_active(self._btn_multi_open, false)
  if self._is_single_select_mode then
    UIUtil.set_active(self._bottom_panel, false)
    UIUtil.set_active(self._btn_multi_close, false)
    UIUtil.set_active(self._btn_confirm_select, false)
    UIUtil.set_active(self._trans_littlecorner_btn_content, false)
    UIUtil.set_active(self._trans_preview_btn, true)
    self:_refresh_confirm_btn_state()
  elseif self._is_multiple_select_mode then
    UIUtil.set_active(self._bottom_panel, false)
    UIUtil.set_active(self._btn_multi_close, false)
    UIUtil.set_active(self._btn_confirm_select, false)
    UIUtil.set_active(self._trans_littlecorner_btn_content, true)
    UIUtil.set_active(self._trans_preview_btn, false)
  else
    UIUtil.set_active(self._btn_multi_close, true)
    UIUtil.set_active(self._btn_confirm_select, false)
    UIUtil.set_active(self._bottom_panel, true)
    UIUtil.set_active(self._trans_littlecorner_btn_content, false)
    UIUtil.set_active(self._trans_preview_btn, false)
  end
  self:_refresh_face_to_face_share_button()
  self:_items_to_multiple_state()
  self._is_multiple_state = true
end

function M:_refresh_photo_item(trans, index)
  index = index + 1
  local extra_data = self:_build_photo_data(index)
  local item_id = trans:GetInstanceID()
  extra_data.item_id = item_id
  local item = self._all_photo_items[item_id]
  if item == nil then
    item = self:add_panel(photo_album_item_path, trans, extra_data)
    self._all_photo_items[item_id] = item
  end
  if not self.stop_item_clear then
  end
  item:set_extra_data(extra_data)
  item:refresh()
end

function M:_refresh_confirm_btn_state()
  if not self._is_single_select_mode then
    return
  end
  local text = UIUtil.get_text_by_id("Signboard_Photoconfirm") .. string.format("(%d/%d)", self._multiple_selected_count, 1)
  UIUtil.set_text(self._txt_confirm_btn, text)
  UIUtil.set_active(self._btn_preview, self._multiple_selected_count > 0)
end

function M:_refresh_multiple_btn_state()
  self:_refresh_face_to_face_share_button()
  if #self:_get_cur_tab_data_list() == 0 then
    self._state_grp_multi_open:DoStateTransition(4)
  end
end

function M:_refresh_face_to_face_share_button()
  if is_null(self._go_btn_group_share) and is_null(self._btn_share) then
    return
  end
  local can_show = self._is_multiple_state and not self._is_single_select_mode and not self._is_multiple_select_mode and photo_module:can_show_face_to_face_share_button()
  local share_group_go = self._go_btn_group_share
  if is_null(share_group_go) and not is_null(self._btn_share) and self._btn_share.transform and self._btn_share.transform.parent then
    share_group_go = self._btn_share.transform.parent.gameObject
  end
  if not is_null(share_group_go) then
    UIUtil.set_active(share_group_go, can_show)
  else
    UIUtil.set_active(self._btn_share, can_show)
  end
end

function M:_get_cur_tab_data_list()
  if self._cur_select_tab == album_tab_type.album_local then
    return self._local_photo_data
  elseif self._cur_select_tab == album_tab_type.album_like then
    return self._liked_photo_data
  elseif self._cur_select_tab == album_tab_type.album_share then
    return self._share_photo_data
  elseif self._cur_select_tab == album_tab_type.album_task then
    return self._task_photo_data
  end
  return EMPTY_TABLE
end

function M:_build_photo_data(index)
  local is_liked = false
  local is_selected = false
  local photo_data = self:_get_cur_tab_data_list()[index]
  if photo_data ~= nil then
    self._liked_photos = self:_get_liked_photos()
    is_liked = self._liked_photos[photo_data.photoId] or false
    is_selected = self._multiple_selected_photos[photo_data.photoId] or false
  end
  return {
    info = photo_data,
    index = index,
    is_liked = is_liked,
    is_multiple_state = self._is_multiple_state,
    is_selected = is_selected,
    on_item_btn = pack(self, M._on_item_btn),
    on_photo_liked = pack(self, M._on_item_tog_like)
  }
end

function M:_on_btn_down()
  if photo_module:try_block_album_with_tip() then
    return
  end
  if self._multiple_selected_count == 0 then
    UIUtil.show_tips_by_text_id("UI_PhotoAlbum_Multiple_Select_Tips_No_Selected")
  else
    self:_save_selected_photos()
  end
end

function M:_on_btn_delete()
  if photo_module:try_block_album_with_tip() then
    return
  end
  if self._multiple_selected_count == 0 then
    UIUtil.show_tips_by_text_id("UI_PhotoAlbum_Multiple_Select_Tips_No_Selected")
  else
    local popup = UIUtil.get_confirm_popup()
    local popup_content = UIUtil.get_text_by_id("UI_PhotoAlbum_Multiple_Select_Confirm_Delete_Content", self._multiple_selected_count)
    local popup_title = UIUtil.get_text_by_id("UI_PhotoAlbum_Multiple_Select_Confirm_Title")
    local popup_confirm = UIUtil.get_text_by_id("UI_PhotoAlbum_Multiple_Select_Confirm_Yes")
    local popup_cancel = UIUtil.get_text_by_id("UI_PhotoAlbum_Multiple_Select_Confirm_No")
    popup:set_texts(popup_content, popup_confirm, popup_cancel, popup_title)
    popup:set_callbacks(pack(self, M._delete_selected_photos))
    popup:show()
  end
end

function M:_refresh(photoId)
  photoId = photoId or 0
  self:_prepare_all_data_map()
  self:_calculate_min_item_num()
  local data_count = 0
  if self._cur_select_tab == album_tab_type.album_local then
    self._local_photo_data = self:_get_local_photos_data()
    data_count = #self._local_photo_data
    local grid_count = math.ceil(data_count / self._item_per_row) * self._item_per_row
    grid_count = math.max(grid_count, self._min_item_num)
    self._grid_scroller_photo:Init(pack(self, M._refresh_photo_item), grid_count)
  elseif self._cur_select_tab == album_tab_type.album_like then
    self._liked_photo_data = self:_get_liked_photos_data()
    self._liked_photo_ids = self:_get_favorite_ids()
    data_count = #self._liked_photo_data
    local grid_count = math.ceil(data_count / self._item_per_row) * self._item_per_row
    grid_count = math.max(grid_count, self._min_item_num)
    self._grid_scroller_photo:Init(pack(self, M._refresh_photo_item), grid_count)
  elseif self._cur_select_tab == album_tab_type.album_task then
    self._task_photo_data = self:_get_task_photos_data()
    data_count = #self._task_photo_data
    local grid_count = math.ceil(data_count / self._item_per_row) * self._item_per_row
    grid_count = math.max(grid_count, self._min_item_num)
    self._grid_scroller_photo:Init(pack(self, M._refresh_photo_item), grid_count)
  else
    self._share_photo_data = self:_get_share_photos_data()
    data_count = #self._share_photo_data
    local grid_count = math.ceil(data_count / self._item_per_row) * self._item_per_row
    grid_count = math.max(grid_count, self._min_item_num)
    self._grid_scroller_photo:Init(pack(self, M._refresh_photo_item), grid_count)
  end
  self:_fit_photo_grid_height(data_count)
  self._ui_state_group_empty:SetState(0 < data_count and 0 or 1)
  self:_refresh_multiple_btn_state()
  self:refresh_album_photo_num()
end

function M:_get_favorite_ids()
  local photo_ids = {}
  for _, photo in ipairs(self._liked_photo_data) do
    if not_null(photo) and photo.photoId ~= 0 then
      photo_ids[photo.photoId] = true
    end
  end
  return photo_ids
end

function M:_sync_favorite_selection(previous_favorite_ids)
  if not self._is_multiple_state then
    return
  end
  local visible_photos = {}
  for _, photo in ipairs(self._liked_photo_data) do
    if not_null(photo) and photo.photoId ~= 0 then
      visible_photos[photo.photoId] = photo
    end
  end
  local selected_count = 0
  for photo_id, _ in pairs(self._multiple_selected_photos) do
    local photo = visible_photos[photo_id]
    if not photo and not previous_favorite_ids[photo_id] then
      local current_photo = self._all_photo_data_map[photo_id]
      if not_null(current_photo) and current_photo.photoId == photo_id then
        photo = current_photo
      end
    end
    if photo then
      self._multiple_selected_photos[photo_id] = photo
      selected_count = selected_count + 1
    else
      self._multiple_selected_photos[photo_id] = nil
    end
  end
  self._multiple_selected_count = selected_count
  if self._last_selected_photo_id and not self._multiple_selected_photos[self._last_selected_photo_id] then
    self._last_selected_photo_id = nil
  end
  UIUtil.set_text_by_id(self._txt_select, "PhotoAlbumPage_txt_select_9", selected_count)
  self:_set_multi_mode_confirm_btn_txt()
  self:_refresh_confirm_btn_state()
end

function M:refresh_album()
  if self._cur_select_tab == album_tab_type.album_like then
    local previous_favorite_ids = self._liked_photo_ids
    self._liked_photo_data = self:_get_liked_photos_data()
    self._liked_photo_ids = self:_get_favorite_ids()
    self:_sync_favorite_selection(previous_favorite_ids)
    local data_count = #self._liked_photo_data
    local grid_count = math.ceil(data_count / self._item_per_row) * self._item_per_row
    grid_count = math.max(grid_count, self._min_item_num)
    self._grid_scroller_photo:Init(pack(self, M._refresh_photo_item), grid_count)
    self:_fit_photo_grid_height(data_count)
    self._ui_state_group_empty:SetState(0 < data_count and 0 or 1)
    LayoutRebuilder.ForceRebuildLayoutImmediate(self._lst_photo)
    self:_refresh_multiple_btn_state()
  end
  self:refresh_album_photo_num()
end

function M:refresh_album_photo_num()
  UIUtil.set_active(self._txt_liked_tips, self._cur_select_tab == album_tab_type.album_like)
  local cur_count = 0
  local total_count = 99
  if self._cur_select_tab == album_tab_type.album_local then
    cur_count = #self._local_photo_data
    total_count = CsAlbumManagerUtil.MaxPhotoCount
  elseif self._cur_select_tab == album_tab_type.album_share then
    cur_count = #self._share_photo_data
    total_count = CsAlbumManagerUtil.MaxSharedPhotoCount
  elseif self._cur_select_tab == album_tab_type.album_like then
    cur_count = #self._liked_photo_data
    total_count = little_corner_module:get_cur_album_limit()
  elseif self._cur_select_tab == album_tab_type.album_task then
    cur_count = #self._task_photo_data
    total_count = CsAlbumManagerUtil.MaxTaskPhotoCount
  end
  UIUtil.set_text(self._txt_liked_nub, cur_count .. "/" .. total_count)
end

function M:_prepare_all_data_map()
  CsAlbumManagerUtil.SyncPhotoDataWithFolder()
  self:_rebuild_all_data_map()
end

function M:_rebuild_all_data_map()
  table.clear(self._all_photo_data_map)
  self._all_photo_data = self:_get_all_photo_data()
  for i, photo in pairs(self._all_photo_data) do
    self._all_photo_data_map[photo.photoId] = photo
  end
end

function M:_refresh_multiselect_tip()
  local text_id = self._multiselect_tip_text_id
  local show = UIUtil.is_valid_text_id(text_id)
  if show and not_null(self._txt_multiselect_tip) then
    UIUtil.set_text_by_id(self._txt_multiselect_tip, text_id)
  end
  if not_null(self._trans_muiltselect_tip) then
    UIUtil.set_active(self._trans_muiltselect_tip, show)
  end
end

function M:_apply_photo_list_filter(photo_list)
  local filter = self._photo_list_filter
  if filter == nil or photo_list == nil then
    return photo_list
  end
  local filtered = {}
  for i = 1, #photo_list do
    local photo = photo_list[i]
    if filter(photo) then
      filtered[#filtered + 1] = photo
    end
  end
  return filtered
end

function M:_get_all_photo_data()
  local all_photo_data = dic_to_list_table(CsAlbumManagerUtil.photoDataDic)
  table.sort(all_photo_data, function(a, b)
    return a.photoId < b.photoId
  end)
  return self:_apply_photo_list_filter(all_photo_data)
end

function M:_get_liked_photos()
  local liked_photos = {}
  if self._all_photo_data then
    for i, photo in pairs(self._all_photo_data) do
      if photo.isFavorite then
        liked_photos[photo.photoId] = true
      end
    end
  end
  return liked_photos
end

function M:_get_liked_photos_data()
  local liked_photos_data = {}
  if self._all_photo_data then
    for i, photo in pairs(self._all_photo_data) do
      if photo.isFavorite then
        table.insert(liked_photos_data, photo)
      end
    end
  end
  return liked_photos_data
end

function M:_get_share_photos_data()
  local share_photos_data = {}
  if self._all_photo_data then
    for i, photo in pairs(self._all_photo_data) do
      if (photo.ownerUid ~= 0 or photo.photoCommentNpcId ~= 0) and (not photo.taskId or photo.taskId == 0) then
        table.insert(share_photos_data, photo)
      end
    end
  end
  return share_photos_data
end

function M:_get_local_photos_data()
  local local_photos_data = {}
  if self._all_photo_data then
    for i, photo in pairs(self._all_photo_data) do
      if photo.isLocalOrigin and (not photo.taskId or photo.taskId == 0) then
        table.insert(local_photos_data, photo)
      end
    end
  end
  return local_photos_data
end

function M:_get_task_photos_data()
  local task_photos_data = {}
  if self._all_photo_data then
    for i, photo in pairs(self._all_photo_data) do
      if photo.taskId and photo.taskId ~= 0 then
        table.insert(task_photos_data, photo)
      end
    end
  end
  table.sort(task_photos_data, function(a, b)
    if a.taskId ~= b.taskId then
      return a.taskId < b.taskId
    end
    return a.taskPhotoIndex < b.taskPhotoIndex
  end)
  return task_photos_data
end

function M:_items_to_multiple_state()
  for _, item in pairs(self._all_photo_items) do
    item:to_multiple_state()
  end
end

function M:_items_to_normal_state()
  for _, item in pairs(self._all_photo_items) do
    item:to_normal_state()
  end
end

function M:_refresh_item_by_photo_id(photo_id)
  for _, item in pairs(self._all_photo_items) do
    if item:get_photo_id() == photo_id then
      item:set_selected(false)
      break
    end
  end
end

function M:_get_index_by_photo_guid(photoId)
  local photo_list = self:_get_cur_tab_data_list()
  local val, index = table.find(photo_list, function(photo)
    return photo.photoId
  end)
  return index
end

function M:_on_item_btn(item_data, is_selected)
  if photo_module:try_block_album_with_tip() then
    return
  end
  local photo_data = item_data.info
  if self._is_multiple_state then
    if self._is_multiple_select_mode then
      if self._multiple_selected_count >= self._multiple_mode_max_select_num and is_selected == true then
        self:_refresh_item_by_photo_id(photo_data.photoId)
        UIUtil.show_tips_by_text_id("Photo_Share_Tips2", self._multiple_mode_max_select_num)
        return
      end
      if is_selected and self._multiple_mode_select_condition and not self._multiple_mode_select_condition(photo_data.ownerUid) then
        self:_refresh_item_by_photo_id(photo_data.photoId)
        UIUtil.show_tips_by_text_id("Xhs_UI_Tips6")
        return
      end
    end
    if self._is_single_select_mode and is_selected then
      if self._last_selected_photo_id and self._last_selected_photo_id ~= photo_data.photoId then
        self._multiple_selected_photos[self._last_selected_photo_id] = nil
        self._multiple_selected_count = self._multiple_selected_count - 1
        self:_refresh_item_by_photo_id(self._last_selected_photo_id)
      end
      self._last_selected_photo_id = photo_data.photoId
    end
    if is_selected then
      self._multiple_selected_photos[photo_data.photoId] = photo_data
      self._multiple_selected_count = self._multiple_selected_count + 1
    else
      self._multiple_selected_photos[photo_data.photoId] = nil
      self._multiple_selected_count = self._multiple_selected_count - 1
      if self._is_single_select_mode and self._last_selected_photo_id == photo_data.photoId then
        self._last_selected_photo_id = nil
      end
    end
    UIUtil.set_text_by_id(self._txt_select, "PhotoAlbumPage_txt_select_9", self._multiple_selected_count)
    self:_set_multi_mode_confirm_btn_txt()
    self:_refresh_confirm_btn_state()
  else
    self:_open_photo_preview_dialog(self:_get_cur_tab_data_list(), photo_data.photoId)
  end
end

function M:_open_photo_preview_dialog(list, photo_id, mode)
  local index = 0
  for i, v in ipairs(list) do
    if v.photoId == photo_id then
      index = i
    end
  end
  local data = {
    action = function()
      self.stop_item_clear = true
      self._grid_scroller_photo:RefreshCurrent()
      self.stop_item_clear = false
      self:_clear_useless_photo()
      self:_refresh_multiple_btn_state()
      self:refresh_album_photo_num()
    end,
    confirm_action = pack(self, M._on_btn_confirm_select),
    photo_list = list,
    index = index,
    tab = self._cur_select_tab,
    mode = mode or photo_module.PreviewMode.AlbumPhoto
  }
  UIManagerInstance:open("UI/Photography/PhotoPreviewDialog", data)
end

function M:_clear_useless_photo()
  for _, data in ipairs(self._all_photo_data) do
    if data then
      local useless = false
      for _, item in pairs(self._all_photo_items) do
        if item:check_photo_data(data) then
          useless = true
          break
        end
      end
      if useless == false then
        data:ClearThumbnail()
      end
    end
  end
end

function M:_on_item_tog_like(is_on, photo_data)
  if photo_module:try_block_album_with_tip() then
    return
  end
  if is_on then
    CsAlbumModuleUtil.LikePhoto(photo_data.photoId)
  else
    CsAlbumModuleUtil.UnLikePhoto(photo_data.photoId)
  end
end

function M:_clear()
  for _, item in pairs(self._all_photo_items) do
    item:clear()
  end
  self._all_photo_data = {}
  self._all_photo_items = {}
  self._multiple_selected_photos = {}
  self._multiple_selected_count = 0
  CsAlbumManagerUtil.ClearAllPhotoTextures()
  self._grid_scroller_photo:UnregisterValueChangeAction()
end

function M:_save_selected_photos()
  if not self._is_multiple_state then
    return
  end
  if CsAlbumManagerUtil.CheckAlbumPermission() then
    self:_inter_save_to_album()
  else
    CsAlbumManagerUtil.RequestAlbumPermission(function(state)
      if state then
        self:_inter_save_to_album()
      else
        UIUtil.show_tips_by_text_id("UI_PhotoAlbum_Save_Error_Tip")
      end
    end)
  end
end

function M:_inter_save_to_album()
  local selected_photos = {}
  for _, photo_data in pairs(self._multiple_selected_photos) do
    table.insert(selected_photos, photo_data)
  end
  self._album_save_operation_id = (self._album_save_operation_id or 0) + 1
  local operation_id = self._album_save_operation_id
  self:_lock_album_save_input()
  local is_started = CsAlbumManagerUtil.SaveToPhotoAlbumList(selected_photos, function(succeed, failed)
    self:_unlock_album_save_input()
    if operation_id ~= self._album_save_operation_id then
      return
    end
    if 0 < failed then
      UIUtil.show_tips_by_text_id("UI_PhotoAlbum_Save_Error_Tip")
      return
    end
    self:_to_normal_state()
    local save_path = UIUtil.get_text_by_id("UI_PhotoAlbum_Multiple_Select_Save_Path")
    local runtime_platform = ApplicationUtil.GetTargetPlatform()
    if runtime_platform == CS.Proto.PlatformType.Pc then
      save_path = UIUtil.get_text_by_id("UI_PhotoAlbum_Multiple_Select_Save_Path_Pc")
      save_path = save_path .. "/" .. CsAlbumManagerUtil.PhotoAlbumSavePath
    else
      save_path = UIUtil.get_text_by_id("UI_PhotoAlbum_Multiple_Select_Save_Path_Other")
    end
    UIUtil.show_tips_by_text_id("UI_PhotoAlbum_Multiple_Select_Tips_Save_Success", save_path)
  end)
  if not is_started then
    self:_unlock_album_save_input()
    UIUtil.show_tips_by_text_id("UI_PhotoAlbum_Save_Error_Tip")
  end
end

function M:_lock_album_save_input()
  if self._is_album_save_input_locked then
    return
  end
  self._is_album_save_input_locked = true
  InputManagerIns:lock_input(input_lock_from.Common)
end

function M:_unlock_album_save_input()
  if not self._is_album_save_input_locked then
    return
  end
  self._is_album_save_input_locked = false
  InputManagerIns:unlock_input(input_lock_from.Common)
end

function M:_delete_selected_photos()
  if not self._is_multiple_state then
    return
  end
  local selected_photos = {}
  local photo_ids = {}
  for photo_id, photo_data in pairs(self._multiple_selected_photos) do
    table.insert(selected_photos, photo_data)
    table.insert(photo_ids, photo_id)
  end
  InputManagerIns:lock_input(input_lock_from.Common)
  CsAlbumManagerUtil.DeletePhotoList(selected_photos, function(succeed, failed)
    InputManagerIns:unlock_input(input_lock_from.Common)
    self:_to_normal_state()
    local photo_id = photo_module:get_album_tab_pos(self._cur_select_tab)
    self:_refresh(photo_id)
    UIUtil.show_tips_by_text_id("UI_PhotoAlbum_Multiple_Select_Tips_Delete_Success")
    if 0 < failed then
    end
  end)
end

function M:_calculate_min_item_num()
  if is_null(self._lst_photo) or is_null(self._grid_scroller_photo) then
    return
  end
  local scroller_rt = self._grid_scroller_photo.transform
  if scroller_rt.rect.width <= 0 or 0 >= scroller_rt.rect.height then
    LayoutRebuilder.ForceRebuildLayoutImmediate(scroller_rt)
  end
  local item_width = self._grid_scroller_photo.ItemSize.x
  local item_height = self._grid_scroller_photo.ItemSize.y
  if item_width <= 0 or item_height <= 0 then
    self._item_per_row = 1
    self._min_item_num = self._min_row_num
    return
  end
  local grid_width = scroller_rt.rect.width + self._grid_scroller_photo._spacing.x
  self._item_per_row = math.max(1, math.floor(grid_width / item_width))
  local grid_height = scroller_rt.rect.height - self._grid_scroller_photo.Padding.top
  self._min_row_num = math.max(1, math.ceil(grid_height / item_height))
  self._min_item_num = self._item_per_row * self._min_row_num
end

function M:_fit_photo_grid_height(data_count)
  if is_null(self._lst_photo) or is_null(self._grid_scroller_photo) then
    return
  end
  local scroller_rt = self._grid_scroller_photo.transform
  local row_num = math.ceil(data_count / math.max(1, self._item_per_row))
  local padding = self._grid_scroller_photo.Padding
  local content_height = row_num * self._grid_scroller_photo.ItemSize.y + padding.top + padding.bottom
  self._lst_photo:SetSizeWithCurrentAnchors(CS.UnityEngine.RectTransform.Axis.Vertical, math.max(scroller_rt.rect.height, content_height))
end

function M:refresh_tab_ui()
  local save_type = CsLocalSaveDataUtil.GetInt(LocalSaveID.AlbumSelectType, album_tab_type.album_local)
  UIUtil.set_active(self._trans_tab_name, false)
  for type = 1, 4 do
    local cls = self:_get_tab(type)
    local cfg = ExcelDataUtil.get_value(typeof(BPhotoTabCfg), type)
    cls.trans:SetSiblingIndex(cfg.datasorting - 1)
  end
  local cur_cfg = ExcelDataUtil.get_value(typeof(BPhotoTabCfg), save_type)
  self._all_album_tabs[save_type]:refresh(save_type, cur_cfg.phototabicon, cur_cfg.phototabname, true)
  for type = 1, 4 do
    if type ~= save_type then
      local cls = self:_get_tab(type)
      local cfg = ExcelDataUtil.get_value(typeof(BPhotoTabCfg), type)
      cls:refresh(type, cfg.phototabicon, cfg.phototabname, false)
    end
  end
end

function M:_get_tab(type)
  if self._all_album_tabs[type] then
    return self._all_album_tabs[type]
  end
  local tab_obj = UIUtil.load_prefab_set_parent(self._trans_tab_name, self._trans_tab_root)
  local tab_cls = self:add_panel(photo_album_tab_path, tab_obj)
  self._all_album_tabs[type] = tab_cls
  return tab_cls
end

function M:refresh_by_tab(type)
  self._cur_select_tab = type
  CsLocalSaveDataUtil.SetInt(LocalSaveID.AlbumSelectType, type)
  local photo_id = photo_module:get_album_tab_pos(type)
  self:_refresh(photo_id)
  if (self._is_multiple_select_mode or self._is_single_select_mode) and not self._is_multiple_state then
    self:_to_multiple_state()
  end
  self:play_anim("PhotoAlbumRefreshAnim")
end

function M:_set_initial_selected_photos()
  if not self._is_multiple_select_mode and not self._is_single_select_mode then
    return
  end
  if not next(self._multiple_mode_initial_selected_photos) then
    return
  end
  for photo_id, _ in pairs(self._multiple_mode_initial_selected_photos) do
    local photo = self._all_photo_data_map[photo_id]
    if not_null(photo) and not self._multiple_selected_photos[photo_id] then
      self._multiple_selected_photos[photo_id] = photo
      self._multiple_selected_count = self._multiple_selected_count + 1
      self._last_selected_photo_id = photo_id
    end
  end
  for _, item in pairs(self._all_photo_items) do
    local photo_id = item:get_photo_id()
    if photo_id and self._multiple_selected_photos[photo_id] then
      item:set_selected(true)
    end
  end
end

function M:_set_tabs_interactable()
  if self._is_multiple_select_mode then
    for type = 1, 4 do
      local cls = self:_get_tab(type)
      Logger.Log("type" .. type .. tostring(self._multiple_mode_disable_tabs[type] == false))
      local interactable = self._multiple_mode_disable_tabs[type] ~= false
      cls:set_interactable(interactable)
    end
  end
end

function M:_set_multi_mode_confirm_btn_txt()
  if self._is_multiple_select_mode then
    UIUtil.set_text_by_id(self.__txt_confirm_multi_select, "Xhs_UI_Button_Text1", self._multiple_selected_count, self._multiple_mode_max_select_num)
  end
end

return M
