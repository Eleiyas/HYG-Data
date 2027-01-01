local M = G.Class("StarBayExchangeDiaryPanel", G.StarPanelBase)
local base = G.StarPanelBase
local card_item_cls = "UI/CompanionStarDetail/ExchangeDiary/StarBayDiaryCardItem"
local filter_dialog_path = "UI/CommonUI/SearchFilter/CommonGroupedFilterDialog"
local share_dialog_path = "UI/CompanionStarDetail/ExchangeDiary/StarBayDiaryShareDialog"
local diary_util = require("UI/CompanionStarDetail/ExchangeDiary/StarBayDiaryUtil")
local query_state_util = require("UI/CompanionStarDetail/ExchangeDiary/StarBayDiaryQueryState")
local photo_cache_cls = require("UI/CompanionStarDetail/ExchangeDiary/StarBayDiaryPhotoCache")
local view_model_cls = require("UI/CompanionStarDetail/ExchangeDiary/StarBayDiaryViewModel")
require("UI/CompanionStarDetail/ExchangeDiary/StarBayExchangeDiaryPanelSearchShell")(M)
local diary_star_side_yaw = -20

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/CompanionStar/StarBay/StarBayExchangeDiaryPanel"
  self._npc_id = 0
  self._current_page_index = 0
  self._page_descriptors = {}
  self._entry_contexts = {}
  self._view_model = G.New(view_model_cls)
  self._photo_cache = G.New(photo_cache_cls)
  self._search_panel = nil
  self._search_panel_ready_callbacks = nil
  self._is_destroyed = false
  self._is_shell_host_active = false
  self._is_search_shell_expanded = false
  self._card_refresh_version = 0
end

function M:on_create()
  base.on_create(self)
  if not is_null(self._left_template) then
    UIUtil.set_active(self._left_template, false)
  end
  if not is_null(self._right_template) then
    UIUtil.set_active(self._right_template, false)
  end
  if not is_null(self._btn_left) then
    self:bind_callback(self._btn_left, pack(self, M._on_click_prev_page))
  end
  if not is_null(self._btn_right) then
    self:bind_callback(self._btn_right, pack(self, M._on_click_next_page))
  end
  self._side_views = {
    left = {
      root = self._left_group,
      small_items = {},
      big_item = nil
    },
    right = {
      root = self._right_group,
      small_items = {},
      big_item = nil
    }
  }
end

function M:on_destroy()
  self:_invalidate_delayed_card_refresh()
  self._is_destroyed = true
  self._search_panel_ready_callbacks = nil
  self._photo_cache:release()
  base.on_destroy(self)
end

function M:on_disable()
  self:_invalidate_delayed_card_refresh()
  self._search_panel_ready_callbacks = nil
  self._current_page_index = 0
  self:_reset_query_state()
  CsNPCSphereLandManagerUtil.SetDragRotationLocked(false)
  base.on_disable(self)
end

function M:_is_async_context_valid(request_npc_id)
  return not self._is_destroyed and not is_null(self.game_obj) and self.is_active and (request_npc_id == nil or self._npc_id == request_npc_id)
end

function M:set_red_point_gameplay_ids(tab_gameplay_id, entry_gameplay_id)
  self._view_model:set_red_point_gameplay_ids(tab_gameplay_id, entry_gameplay_id)
end

function M:open_filter_dialog_from_shell()
  self:_open_filter_dialog()
end

function M:clear_query_state()
  self:_reset_query_state()
  self:_refresh_query_result("default_last")
end

function M:get_applied_query_state()
  return self._view_model:get_applied_query_state()
end

function M:has_applied_filter()
  return self._view_model:has_applied_filter()
end

function M:get_topbar_config()
  return {
    type = "diary",
    on_search = pack(self, M.submit_search_from_shell),
    on_filter = function(val)
      self:open_filter_dialog_from_shell()
      if not val then
        self:refresh_shell_state()
      end
    end,
    has_filter = pack(self, M.has_applied_filter)
  }
end

function M:show()
  base.show(self)
  self:_apply_diary_star_view()
end

function M:_apply_diary_star_view()
  CsNPCSphereLandManagerUtil.RotateTo(0, diary_star_side_yaw, 0, 1.0)
  CsNPCSphereLandManagerUtil.SetDragRotationLocked(true)
end

function M:play_enter(callback)
  self:play_animation("anim_starbayexchangediarypanel_in", callback)
end

function M:play_exit(callback)
  self:play_animation("anim_starbayexchangediarypanel_out", callback)
end

function M:refresh()
  local star_data = self.holder and self.holder.cur_star_data or nil
  if star_data == nil then
    return
  end
  local npc_id = star_data.npcid or 0
  local npc_changed = self._npc_id ~= npc_id
  local need_book_in_refresh = npc_changed or 0 >= self._current_page_index
  self._npc_id = npc_id
  self._view_model:set_npc_id(npc_id)
  self:_ensure_search_panel()
  if npc_changed then
    self._photo_cache:release()
    self:_reset_query_state()
    self:_apply_diary_background_illustrations()
  end
  if need_book_in_refresh then
    self:_refresh_cards_after_book_in("default_last")
  else
    self:_refresh_query_result("clamp")
  end
  local tab_red_point_id, entry_red_point_id = self._view_model:get_red_point_gameplay_ids()
  CsCompanionStarModuleUtil.RecordDiaryTabVisitedForLua(self._npc_id, tab_red_point_id, entry_red_point_id)
end

function M:_invalidate_delayed_card_refresh()
  self._card_refresh_version = (self._card_refresh_version or 0) + 1
end

function M:_clear_card_page()
  self._entry_contexts = {}
  self._page_descriptors = {}
  self._current_page_index = 0
  self:_refresh_page()
end

function M:_refresh_cards_after_book_in(page_mode)
  self:_invalidate_delayed_card_refresh()
  local refresh_version = self._card_refresh_version
  local request_npc_id = self._npc_id
  self:_clear_card_page()
  self:_apply_book_spine_style(self._view_model:get_style_cfg_by_npc_id(request_npc_id))
  CsCoroutineManagerUtil.Invoke(0.75, function()
    if self._card_refresh_version ~= refresh_version or not self:_is_async_context_valid(request_npc_id) then
      return
    end
    self:_refresh_query_result(page_mode)
  end)
end

function M:_reset_query_state()
  self._view_model:reset()
  self:_set_search_shell_expanded(false)
  if self._search_panel and not is_null(self._search_panel.game_obj) then
    self._search_panel:sync_reset()
  end
  self:_refresh_shell_state()
end

function M:_apply_confirmed_filter_state(query_state)
  self._view_model:apply_confirmed_filter_state(query_state)
  self:_refresh_shell_state()
  self:_refresh_query_result("first")
end

function M:_refresh_query_result(page_mode)
  self._entry_contexts = self._view_model:query_entry_contexts()
  self._page_descriptors = self._view_model:paginate(self._entry_contexts)
  self._current_page_index = self._view_model:resolve_page_index(self._current_page_index, #self._page_descriptors, page_mode or "clamp")
  self:_refresh_page()
end

function M:_refresh_page()
  local page_count = #self._page_descriptors
  if page_count <= 0 or 0 >= self._current_page_index then
    UIUtil.set_text(self._txt_page, "0/0")
    UIUtil.set_active(self._btn_left, false)
    UIUtil.set_active(self._btn_right, false)
    self:_bind_side(self._side_views.left, {})
    self:_bind_side(self._side_views.right, {})
    return
  end
  local page_data = self._page_descriptors[self._current_page_index]
  UIUtil.set_text(self._txt_page, string.format("%d/%d", self._current_page_index, page_count))
  UIUtil.set_active(self._btn_left, self._current_page_index > 1)
  UIUtil.set_active(self._btn_right, page_count > self._current_page_index)
  self:_bind_side(self._side_views.left, page_data.left)
  self:_bind_side(self._side_views.right, page_data.right)
  self:_mark_page_entries_viewed(page_data)
end

function M:_mark_page_entries_viewed(page_data)
  if page_data == nil then
    return
  end
  local sides = {
    page_data.left,
    page_data.right
  }
  for _, side_entries in ipairs(sides) do
    for _, entry_context in ipairs(side_entries or {}) do
      local view_data = entry_context and entry_context.view_data or nil
      if view_data ~= nil and CsCompanionStarModuleUtil.IsDiaryEntryRedPointNew(view_data) then
        self:record_entry_viewed(view_data.unlockIndex)
        CsCompanionStarModuleUtil.ClearDiaryEntryRedPointState(view_data)
      end
    end
  end
end

function M:_get_side_big_item(side_view)
  if side_view.big_item then
    return side_view.big_item
  end
  local go = UIUtil.load_prefab_set_parent(self._right_template.gameObject, side_view.root)
  side_view.big_item = self:add_panel(card_item_cls, go)
  UIUtil.set_active(go, false)
  return side_view.big_item
end

function M:_get_side_small_item(side_view, index)
  if side_view.small_items[index] then
    return side_view.small_items[index]
  end
  local go = UIUtil.load_prefab_set_parent(self._left_template.gameObject, side_view.root)
  local item = self:add_panel(card_item_cls, go)
  side_view.small_items[index] = item
  UIUtil.set_active(go, false)
  return item
end

function M:_bind_side(side_view, entry_contexts)
  local big_item = self:_get_side_big_item(side_view)
  local small_item_1 = self:_get_side_small_item(side_view, 1)
  local small_item_2 = self:_get_side_small_item(side_view, 2)
  big_item:set_active(false)
  small_item_1:set_active(false)
  small_item_2:set_active(false)
  if #entry_contexts == 1 and entry_contexts[1].is_big then
    big_item:refresh(entry_contexts[1].view_data, entry_contexts[1].entry_cfg, entry_contexts[1].style_cfg, entry_contexts[1].type_cfg)
    self:_bind_card_photo(big_item, entry_contexts[1])
    return
  end
  for index, entry_context in ipairs(entry_contexts) do
    local item = self:_get_side_small_item(side_view, index)
    item:refresh(entry_context.view_data, entry_context.entry_cfg, entry_context.style_cfg, entry_context.type_cfg)
    self:_bind_card_photo(item, entry_context)
  end
end

function M:_resolve_photo_file_key(photo_alias, fallback_file_key, callback)
  callback(string.is_valid(fallback_file_key) and fallback_file_key or nil)
end

function M:_bind_card_photo(card_item, entry_context)
  if card_item == nil or entry_context == nil or not entry_context.has_photo then
    return
  end
  local bind_version, bind_view_data, bind_file_key = card_item:get_photo_bind_snapshot()
  local request_npc_id = self._npc_id
  self:_resolve_photo_file_key(entry_context.photo_alias, entry_context.file_key, function(resolved_file_key)
    if not (string.is_valid(resolved_file_key) and self:_is_async_context_valid(request_npc_id)) or not card_item:is_photo_bind_snapshot_valid(bind_version, bind_view_data, bind_file_key) then
      return
    end
    self._photo_cache:prepare_photo(resolved_file_key, function(album_photo)
      if not (not is_null(album_photo) and self:_is_async_context_valid(request_npc_id)) or not card_item:is_photo_bind_snapshot_valid(bind_version, bind_view_data, bind_file_key) then
        return
      end
      if card_item:try_apply_photo_texture(album_photo) then
        return
      end
      self._photo_cache:ensure_texture_ready(resolved_file_key, album_photo, function(success, loaded_photo)
        if not (success and self:_is_async_context_valid(request_npc_id)) or not card_item:is_photo_bind_snapshot_valid(bind_version, bind_view_data, bind_file_key) then
          return
        end
        card_item:try_apply_photo_texture(loaded_photo)
      end)
    end)
  end)
end

function M:_open_filter_dialog()
  self:_refresh_shell_state()
  local draft_state, selected_cache, query_state_cache = self._view_model:get_filter_conversion_states()
  UIManagerInstance:open(filter_dialog_path, {
    groups = self._view_model:resolve_filter_groups(),
    selected = query_state_util.to_filter_selected(draft_state, selected_cache),
    on_confirm = function(selected)
      local query_state = query_state_util.from_filter_selected(selected, draft_state, query_state_cache)
      self:_apply_confirmed_filter_state(query_state)
    end
  })
end

function M:_on_click_prev_page()
  if self._current_page_index <= 1 then
    return
  end
  self._current_page_index = self._current_page_index - 1
  self:_play_book_spine_animation("turnleft", false)
  self:_refresh_page()
end

function M:_on_click_next_page()
  if self._current_page_index >= #self._page_descriptors then
    return
  end
  self._current_page_index = self._current_page_index + 1
  self:_play_book_spine_animation("turnright", false)
  self:_refresh_page()
end

function M:_play_book_spine_animation(animation_name, loop)
  if is_null(self._book_spine) or not string.is_valid(animation_name) then
    return
  end
  CsUIUtil.PlaySkeletonGraphicAnimation(self._book_spine, animation_name, loop == true)
end

function M:_can_apply_book_spine_style()
  return not is_null(self._book_spine) and not is_null(self._book_spine.gameObject) and self._book_spine.gameObject.activeInHierarchy and self._book_spine.IsValid == true
end

function M:_apply_diary_background_illustrations()
  local style_cfg = self._view_model:get_style_cfg_by_npc_id(self._npc_id)
  diary_util.clear_image_if_valid(self._left_diary_illustration)
  diary_util.clear_image_if_valid(self._right_diary_illustration)
  diary_util.clear_image_if_valid(self._left_diary_art_word)
  diary_util.clear_image_if_valid(self._right_diary_art_word)
  if style_cfg ~= nil and not is_null(self._diary_style_binding_group) then
    self._diary_style_binding_group:Apply(style_cfg, self:get_load_proxy())
  end
end

function M:_apply_book_spine_style(force_style_cfg)
  if not self:_can_apply_book_spine_style() then
    return
  end
  local style_cfg = force_style_cfg
  if style_cfg == nil then
    local page_data = self._page_descriptors[self._current_page_index]
    local page_entries = page_data and (page_data.left and #page_data.left > 0 and page_data.left or page_data.right) or nil
    local entry_context = page_entries and page_entries[1] or self._entry_contexts[1]
    if entry_context then
      style_cfg = entry_context.style_cfg
    end
  end
  if is_null(self._book_spine_style_binding_group) then
    self:_play_book_spine_animation("in", false)
    return
  end
  if style_cfg ~= nil then
    self._book_spine_style_binding_group:Apply(style_cfg, self:get_load_proxy())
  else
    self._book_spine_style_binding_group:ClearTarget("bookSpineTexturePath")
  end
  self:_play_book_spine_animation("in", false)
end

function M:record_entry_viewed(unlock_index)
  local _, entry_red_point_id = self._view_model:get_red_point_gameplay_ids()
  if entry_red_point_id == 0 or self._npc_id == 0 or unlock_index == nil then
    return
  end
  CsCompanionStarModuleUtil.RecordDiaryEntryViewed(entry_red_point_id, self._npc_id, unlock_index)
end

function M:_open_share_dialog(view_data, entry_cfg, style_cfg, type_cfg, album_photo)
  local dialog_data = {
    view_data = view_data,
    entry_cfg = entry_cfg,
    style_cfg = style_cfg,
    type_cfg = type_cfg,
    album_photo = album_photo
  }
  UIManagerInstance:open(share_dialog_path, dialog_data)
end

function M:on_card_share(view_data, entry_cfg, style_cfg, type_cfg)
  if view_data == nil or entry_cfg == nil then
    return
  end
  if (view_data.photoReviewStatus or 0) == 1 then
    return
  end
  local request_npc_id = self._npc_id
  local photo_alias = entry_cfg.photoAlias or ""
  if not string.is_valid(photo_alias) then
    self:_open_share_dialog(view_data, entry_cfg, style_cfg, type_cfg, nil)
    return
  end
  self:_resolve_photo_file_key(photo_alias, view_data.fileKey or "", function(resolved_file_key)
    if not string.is_valid(resolved_file_key) then
      self:_open_share_dialog(view_data, entry_cfg, style_cfg, type_cfg, nil)
      return
    end
    self._photo_cache:prepare_photo(resolved_file_key, function(album_photo)
      if not self:_is_async_context_valid(request_npc_id) then
        return
      end
      self:_open_share_dialog(view_data, entry_cfg, style_cfg, type_cfg, album_photo)
    end)
  end)
end

function M:on_card_photo_preview(view_data, entry_cfg)
  if view_data == nil or entry_cfg == nil then
    return
  end
  local request_npc_id = self._npc_id
  self:_resolve_photo_file_key(entry_cfg.photoAlias or "", view_data.fileKey or "", function(resolved_file_key)
    if not string.is_valid(resolved_file_key) then
      return
    end
    self._photo_cache:prepare_photo(resolved_file_key, function(album_photo)
      if not self:_is_async_context_valid(request_npc_id) or is_null(album_photo) then
        return
      end
      UIManagerInstance:open("UI/Photography/PhotoPreviewDialog", {
        photo_list = {album_photo},
        index = 1,
        mode = photo_module.PreviewMode.AlbumPhoto,
        hide_delete = true,
        hide_favorite = true,
        action = function()
          if not self:_is_async_context_valid(request_npc_id) then
            return
          end
          self._photo_cache:invalidate_texture(resolved_file_key)
          self:_refresh_page()
        end
      })
    end)
  end)
end

return M
