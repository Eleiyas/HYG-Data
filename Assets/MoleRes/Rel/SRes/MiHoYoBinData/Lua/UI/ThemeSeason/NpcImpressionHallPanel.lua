local M = G.Class("NpcImpressionHallPanel", G.UIPanel)
local base = G.UIPanel
local normal_item_cls = "UI/ThemeSeason/NpcImpressionHallNormalItem"
local premium_item_cls = "UI/ThemeSeason/NpcImpressionHallPremiumItem"
local graduation_item_cls = "UI/ThemeSeason/NpcImpressionHallGraduationItem"
local model_preview_view_cls = "UI/CommonUI/CommonModelPreviewView"
local LEVEL_STATE = theme_season_module.LEVEL_STATE
local GRADUATE_EXCHANGE_STATE = theme_season_module.GRADUATE_EXCHANGE_STATE
local STORY_BTN_STATE = theme_season_module.STORY_BTN_STATE
local MODEL_POSITION = {GRADUATION = 0, EXCHANGE = 1}
local COST_COLOR_ENOUGH = "CommonPriceDefault_Light"
local COST_COLOR_LACK = "CommonPriceRed_Light"
local OBTAINED_TEXT_ID = "ThemeSeason_UI_031"
local COLLECTION_TITLE_TEXT_ID = "ThemeSeason_UI_NpcCollectionTitle"
local BP_OWNED_TEXT_ID = "ThemeSeason_UI_BpOwnedTip"
local BP_NOT_OWNED_TEXT_ID = "ThemeSeason_UI_BpNotOwnedTip"
local WAIT_NEXT_ENCOUNTER_TEXT_ID = "ThemeSeason_UI_WaitNextEncounter"
local EXCHANGE_BTN_TEXT_ID = "ThemeSeason_UI_UnlockCurrentLevel"
local REPEAT_EXCHANGE_BTN_TEXT_ID = "ThemeSeason_UI_RepeatExchange"
local REPEAT_EXCHANGE_TITLE_TEXT_ID = "ThemeSeason_UI_RepeatExchangeTitle"
local EXCHANGE_CONFIRM_TEXT_ID = "ThemeSeason_UI_041"
local EXCHANGE_CONFIRM_DOUBLE_TEXT_ID = "ThemeSeason_UI_041_A"
local EXCHANGE_CONFIRM_REPEAT_HINT_TEXT_ID = "ThemeSeason_UI_041_B"

function M:init()
  base.init(self)
  self._is_star_bay_mode = false
  self._cur_npc_data = nil
  self._selected_item_data = nil
  self._normal_item_panels = {}
  self._premium_item_panels = {}
  self._graduation_item_panels = {}
  self._is_graduation = false
  self._is_story_open = nil
  self._model_preview_view = nil
  self._last_remain_seconds = -1
  self._need_item_enter_anim = false
  self._need_scroll_to_current = false
  self._stage = nil
  self._perform_canvas_group = nil
  self._selection_memory = {}
  self._txt_preview_item_name = nil
  self._btn_preview_item_info = nil
  self._btn_preview_item = nil
  self._txt_remain_time = nil
  self._trans_preview_view = nil
  self._img_quality = nil
  self._ui_state_quality = nil
  self._ui_state_model = nil
  self._scroll_season = nil
  self._scroll_normal = nil
  self._list_item_season = nil
  self._list_item_normal = nil
  self._btn_get_all = nil
  self._txt_btn_get_all = nil
  self._btn_get_all_red_point = nil
  self._btn_exchange_red_point = nil
  self._btn_exchange = nil
  self._txt_btn_exchange = nil
  self._trans_coin_group = nil
  self._img_icon_coin = nil
  self._txt_exchange_need_num = nil
  self._btn_buy = nil
  self._trans_img_get = nil
  self._txt_img_get = nil
  self._trans_img_unlock = nil
  self._txt_img_unlock = nil
  self._trans_owned = nil
  self._txt_owned_time = nil
  self._trans_not_owned = nil
  self._txt_not_owned_time = nil
  self._trans_npc_collection_num = nil
  self._txt_collection_title = nil
  self._txt_collection_num = nil
  self._img_npc_head = nil
  self._tog_track = nil
  self._trans_npc_exhibit_group = nil
  self._anim_npc_exhibit_group = nil
  self._trans_graduation_group = nil
  self._btn_go_to = nil
  self._scroll_graduation = nil
  self._list_item_graduation = nil
end

function M:on_create()
  base.on_create(self)
  self:_create_model_preview_view()
  self:_bind_callbacks()
  if not_null(self._img_quality) then
    self._ui_state_quality = self._img_quality:GetComponent(typeof(UIStateChangeGroup))
  end
  if not_null(self._btn_preview_item) then
    UIUtil.set_active(self._btn_preview_item, false)
  end
end

function M:set_star_bay_mode(enabled)
  self._is_star_bay_mode = enabled and true or false
end

function M:set_stage(stage)
  self._stage = stage
  if stage then
    stage:bind_npc_click(pack(self, M._on_stage_npc_clicked))
  end
end

function M:get_stage()
  return self._stage
end

function M:clear_selection_memory()
  self._selection_memory = {}
end

function M:on_open()
  base.on_open(self)
end

function M:on_enable()
  base.on_enable(self)
  if self._has_binder then
    self.binder:PlayEnterAnim(nil)
  end
  if not theme_season_module:is_npc_bonus_performing() then
    self:set_perform_hidden(false)
  end
  self._need_item_enter_anim = true
  self._need_scroll_to_current = true
end

function M:on_disable()
  self._need_item_enter_anim = false
  self._need_scroll_to_current = false
  if self._stage and not theme_season_module:is_npc_bonus_performing() then
    self._stage:reset_mode_silently()
  end
  base.on_disable(self)
end

function M:play_exit_anims()
  if self._has_binder then
    self.binder:PlayExitAnim(nil)
  end
end

function M:set_perform_hidden(hidden)
  local canvas_group = self:_get_perform_canvas_group()
  if not_null(canvas_group) then
    canvas_group.alpha = hidden and 0 or 1
    canvas_group.blocksRaycasts = not hidden
  end
  if hidden then
    self:hide_model_preview()
  elseif self._selected_item_data and self._selected_item_data.item_id then
    self:_refresh_model_preview(self._selected_item_data.item_id)
  end
end

function M:_get_perform_canvas_group()
  if not_null(self._perform_canvas_group) then
    return self._perform_canvas_group
  end
  if not self._has_binder or is_null(self.binder) then
    return nil
  end
  local go = self.binder.gameObject
  local canvas_group = go:GetComponent(typeof(CanvasGroup))
  if is_null(canvas_group) then
    canvas_group = go:AddComponent(typeof(CanvasGroup))
  end
  self._perform_canvas_group = canvas_group
  return canvas_group
end

function M:replay_enter_anims()
  if self._has_binder then
    self.binder:PlayEnterAnim(nil)
  end
  if not self._is_graduation and self._cur_npc_data then
    self:_play_exhibit_group_enter_anim()
    self:_play_item_enter_anims()
  end
end

function M:on_close()
  base.on_close(self)
  self._selected_item_data = nil
end

function M:on_destroy()
  self._stage = nil
  self._perform_canvas_group = nil
  self._ui_state_quality = nil
  self._selection_memory = {}
  self._cur_npc_data = nil
  self._selected_item_data = nil
  self._normal_item_panels = {}
  self._premium_item_panels = {}
  self._graduation_item_panels = {}
  self._model_preview_view = nil
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.on_npc_goods_exchanged, pack(self, M._on_exchange_rsp))
  self:add_lua_listener(lua_event_module.event_type.on_theme_bp_graduate_exchanged, pack(self, M._on_graduate_exchange_rsp))
  self:add_lua_listener(lua_event_module.event_type.on_theme_bp_purchased, pack(self, M._on_bp_purchased))
  self:add_lua_listener(lua_event_module.event_type.on_theme_season_data_changed, pack(self, M._on_season_data_changed))
  self:add_evt_listener(EventID.UpdateCoinData, pack(self, M._on_coin_data_update))
  self:add_evt_listener(EventID.RemoteSaveDataChanged, pack(self, M._on_remote_save_changed))
end

function M:_on_remote_save_changed()
  self:_refresh_track_toggle()
  self:_refresh_rows_red_point()
end

function M:_on_season_data_changed()
  self._last_remain_seconds = -1
  self:_refresh_remain_time_visibility()
  self:_refresh_rows_red_point()
  self:_refresh_exchange_button_state()
  self:_refresh_bp_ownership()
  if self._is_graduation then
    self:_refresh_go_to_btn()
  end
end

function M:_on_coin_data_update(virtual_item)
  if is_null(virtual_item) then
    return
  end
  self:_refresh_rows_cost_color()
  self:_refresh_rows_red_point()
  local data = self._selected_item_data
  if not data then
    return
  end
  local cost_id = self:_get_display_cost_id(data)
  if cost_id <= 0 or virtual_item.ConFigID ~= cost_id then
    return
  end
  self:_refresh_exchange_button_state()
end

function M:_get_display_cost_id(data)
  if not data then
    return 0
  end
  if theme_season_module:can_repeat_exchange(data) then
    return data.repeat_cost_item_id
  end
  return data.cost_item_id or 0
end

function M:_refresh_rows_cost_color()
  if self._is_graduation then
    for _, panel in ipairs(self._graduation_item_panels) do
      if panel and panel.is_active then
        panel:refresh_cost()
      end
    end
    return
  end
  for _, panel in ipairs(self:_collect_active_item_panels()) do
    panel:refresh_condition_tips()
  end
end

function M:_refresh_rows_red_point()
  if self._is_graduation then
    return
  end
  for _, panel in ipairs(self:_collect_active_item_panels()) do
    if panel.refresh_red_point then
      panel:refresh_red_point()
    end
  end
  self:_refresh_exchange_btn_red_point()
end

function M:_create_model_preview_view()
  if not_null(self._trans_preview_view) then
    self._model_preview_view = self:add_panel(model_preview_view_cls, self._trans_preview_view)
    if self._model_preview_view then
      self._model_preview_view:set_skip_dressup_holdable(true)
      self._model_preview_view:set_force_icon_item_ids({
        [back_bag_module.coin_type.gold] = true
      })
    end
  end
end

function M:_bind_callbacks()
  if not_null(self._btn_exchange) then
    self:bind_callback(self._btn_exchange, pack(self, M._on_btn_exchange_click))
  end
  if not_null(self._btn_get_all) then
    self:bind_callback(self._btn_get_all, pack(self, M._on_btn_get_all_click))
  end
  if not_null(self._btn_buy) then
    self:bind_callback(self._btn_buy, pack(self, M._on_btn_buy_bp_click))
  end
  if not_null(self._btn_preview_item_info) then
    self:bind_callback(self._btn_preview_item_info, pack(self, M._on_btn_preview_item_info_click))
  end
  if not_null(self._tog_track) then
    self:bind_callback(self._tog_track, pack(self, M._on_track_toggle_changed))
  end
  if not_null(self._btn_go_to) then
    self:bind_callback(self._btn_go_to, pack(self, M._on_btn_go_to_click))
  end
end

function M:_on_btn_go_to_click()
  theme_season_module:open_current_chapter_detail()
end

function M:_refresh_go_to_btn()
  if is_null(self._btn_go_to) then
    return
  end
  local is_open = theme_season_module:get_story_btn_state() == STORY_BTN_STATE.OPEN
  if is_open == self._is_story_open then
    return
  end
  self._is_story_open = is_open
  UIUtil.set_active(self._btn_go_to, is_open)
end

function M:_is_season_closed()
  if not theme_season_module:is_season_active() then
    UIUtil.show_tips_by_text_id("ThemeSeason_UI_007")
    return true
  end
  return false
end

function M:_is_cur_npc_season_over()
  if not self._cur_npc_data or not self._cur_npc_data.is_season then
    return false
  end
  return theme_season_module:is_season_ended()
end

function M:_is_season_exchange_blocked()
  if not self._cur_npc_data or not self._cur_npc_data.is_season then
    return false
  end
  return self:_is_season_closed()
end

function M:_try_block_season_npc_emergency_switch()
  if not self._cur_npc_data or not self._cur_npc_data.is_season then
    return false
  end
  return theme_season_module:try_block_theme_season_with_tip()
end

function M:_get_item_gate(data)
  if not data then
    return false, false, nil
  end
  if (data.get_state or 0) == 2 then
    return true, false, nil
  end
  if data.is_premium then
    if (data.lock_state or 0) == 1 then
      return false, true, nil
    end
    local tip = not theme_season_module:has_purchased_bp() and "ThemeSeason_UI_034" or "ThemeSeason_UI_035"
    return false, false, tip
  end
  if (data.get_state or 0) == 1 then
    return false, true, nil
  end
  return false, false, "ThemeSeason_UI_035"
end

function M:_get_unlock_basic_of_premium(data)
  if not data or not data.is_premium then
    return nil
  end
  if (data.lock_state or 0) == 1 or (data.get_state or 0) == 2 then
    return nil
  end
  if not theme_season_module:has_purchased_bp() then
    return nil
  end
  for _, row in ipairs(self:_get_season_rows()) do
    if row.premium_item and row.premium_item.config_id == data.config_id then
      local basic = row.basic_item
      if basic and (basic.get_state or 0) == 1 then
        return basic
      end
      return nil
    end
  end
  return nil
end

function M:_get_claimable_premium_items()
  if not self._cur_npc_data or not self._cur_npc_data.is_season then
    return {}
  end
  local result = {}
  for _, row in ipairs(self:_get_season_rows()) do
    local p = row and row.premium_item
    if p and (p.lock_state or 0) == 1 and (p.get_state or 0) == 1 and (p.cost_item_count or 0) == 0 then
      result[#result + 1] = p
    end
  end
  return result
end

function M:_check_cost_enough(items)
  local need = {}
  for _, d in ipairs(items) do
    local cid = d.cost_item_id or 0
    local cc = d.cost_item_count or 0
    if 0 < cid and 0 < cc then
      need[cid] = (need[cid] or 0) + cc
    end
  end
  for cid, total in pairs(need) do
    if total > back_bag_module:get_coin_or_item_num(cid) then
      common_ui_module:show_coin_lack_dialog(cid)
      return false
    end
  end
  return true
end

function M:_build_coin_sprite_tag(cost_id)
  if not cost_id or cost_id <= 0 then
    return ""
  end
  local cfg = item_module:get_cfg_by_id(cost_id)
  local icon = cfg and cfg.icon or nil
  if not string.is_valid(icon) then
    return ""
  end
  return string.format("<dynamicsprite=%s>", icon)
end

function M:_get_exchange_item_name(data)
  local item_cfg = data and item_module:get_cfg_by_id(data.item_id or 0) or nil
  return item_cfg and item_cfg.name or ""
end

function M:_find_first_repeatable_item(items)
  for _, d in ipairs(items) do
    if 0 < (d.repeat_cost_item_id or 0) and 0 < (d.repeat_cost_item_count or 0) then
      return d
    end
  end
  return nil
end

function M:_build_exchange_confirm_text(items)
  local total_cost = 0
  local cost_id = 0
  for _, d in ipairs(items) do
    local cid = d.cost_item_id or 0
    if 0 < cid then
      if cost_id == 0 then
        cost_id = cid
      end
      if cid == cost_id then
        total_cost = total_cost + (d.cost_item_count or 0)
      end
    end
  end
  local coin_sprite = self:_build_coin_sprite_tag(cost_id)
  local coin_cfg = 0 < cost_id and item_module:get_cfg_by_id(cost_id) or nil
  local coin_name = coin_cfg and coin_cfg.name or ""
  local cost_str = tostring(total_cost)
  local text
  if 2 <= #items then
    text = UIUtil.get_text_by_id(EXCHANGE_CONFIRM_DOUBLE_TEXT_ID, coin_sprite, coin_name, cost_str, self:_get_exchange_item_name(items[1]), self:_get_exchange_item_name(items[2]))
  else
    text = UIUtil.get_text_by_id(EXCHANGE_CONFIRM_TEXT_ID, coin_sprite, coin_name, cost_str, self:_get_exchange_item_name(items[1]))
  end
  local repeatable = self:_find_first_repeatable_item(items)
  if repeatable then
    local hint = UIUtil.get_text_by_id(EXCHANGE_CONFIRM_REPEAT_HINT_TEXT_ID, self:_get_exchange_item_name(repeatable))
    if string.is_valid(hint) then
      text = text .. [[


]] .. hint
    end
  end
  return text
end

function M:_confirm_exchange(items)
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(self:_build_exchange_confirm_text(items), UIUtil.get_text_by_id("Common_Confirm"), UIUtil.get_text_by_id("Common_No"), UIUtil.get_text_by_id("ThemeSeason_UI_GiftTitle"))
  popup:set_callbacks(function()
    self:_do_exchange(items)
  end)
  popup:show()
end

function M:_do_exchange(items)
  local send_ids = {}
  local sent_id_set = {}
  for _, d in ipairs(items) do
    local cid = d.config_id
    if cid and 0 < cid and not sent_id_set[cid] then
      sent_id_set[cid] = true
      send_ids[#send_ids + 1] = cid
    end
  end
  if #send_ids == 0 then
    return
  end
  theme_season_module:send_npc_goods_exchange(send_ids)
end

function M:_on_btn_exchange_click()
  if self:_try_block_season_npc_emergency_switch() then
    return
  end
  if self:_is_season_exchange_blocked() then
    return
  end
  local selected = self._selected_item_data
  if theme_season_module:can_repeat_exchange(selected) then
    self:_try_repeat_exchange(selected)
    return
  end
  local unlock_basic = self:_get_unlock_basic_of_premium(selected)
  if unlock_basic then
    self:_try_exchange_single(unlock_basic)
    return
  end
  if not selected or selected.is_premium and (selected.cost_item_count or 0) == 0 then
    return
  end
  self:_try_exchange_single(selected)
end

function M:_try_exchange_single(data)
  if not data then
    return
  end
  local is_obtained, is_exchangeable, lock_tip = self:_get_item_gate(data)
  if is_obtained then
    return
  end
  if not is_exchangeable then
    UIUtil.show_tips_by_text_id(lock_tip)
    return
  end
  local items = data.is_premium and {data} or self:_collect_same_level_bundle(data)
  if not self:_check_cost_enough(items) then
    return
  end
  if 0 < (data.cost_item_count or 0) then
    self:_confirm_exchange(items)
  else
    self:_do_exchange(items)
  end
end

function M:_try_repeat_exchange(data)
  local cost_id = data.repeat_cost_item_id
  local unit_price = data.repeat_cost_item_count
  local owned = back_bag_module:get_coin_or_item_num(cost_id)
  if unit_price > owned then
    common_ui_module:show_coin_lack_dialog(cost_id)
    return
  end
  local config_id = data.config_id
  UIManagerInstance:open("UI/ConfirmView/CommonConfirmBuyItemDialog", {
    title_text = UIUtil.get_text_by_id(REPEAT_EXCHANGE_TITLE_TEXT_ID),
    buy_text = UIUtil.get_text_by_id("Common_Confirm"),
    cfg_id = data.item_id,
    item_group_num = data.count,
    coin_id = cost_id,
    unit_price = unit_price,
    max_num = math.floor(owned / unit_price),
    available_balance_func = function()
      return back_bag_module:get_coin_or_item_num(cost_id)
    end,
    buy_callback = function(count)
      theme_season_module:send_npc_goods_repeat_exchange(config_id, count)
    end
  })
end

function M:_collect_same_level_bundle(basic_data)
  local items = {basic_data}
  if not self._cur_npc_data or not self._cur_npc_data.is_season then
    return items
  end
  if not theme_season_module:has_purchased_bp() then
    return items
  end
  local basic_id = basic_data.config_id or 0
  for _, row in ipairs(self:_get_season_rows()) do
    if row.basic_item and row.basic_item.config_id == basic_id then
      local p = row.premium_item
      if not row.is_final and p and (p.get_state or 0) ~= 2 and (p.cost_item_count or 0) == 0 then
        items[#items + 1] = p
      end
      break
    end
  end
  return items
end

function M:_on_btn_get_all_click()
  if self:_try_block_season_npc_emergency_switch() then
    return
  end
  if self:_is_season_exchange_blocked() then
    return
  end
  local selected = self._selected_item_data
  if not selected or not selected.is_premium then
    return
  end
  local claimables = self:_get_claimable_premium_items()
  if (selected.cost_item_count or 0) == 0 and 2 <= #claimables then
    local is_obtained, is_exchangeable = self:_get_item_gate(selected)
    if is_obtained or not is_exchangeable then
      return
    end
    self:_do_exchange(claimables)
    return
  end
  self:_try_exchange_single(selected)
end

function M:_on_exchange_rsp()
  if not self._cur_npc_data then
    return
  end
  self:_refresh_data_only()
  self:_select_default_item()
  self:_scroll_to_selected_item()
end

function M:_on_btn_buy_bp_click()
  if self:_is_season_closed() then
    return
  end
  theme_season_module:open_bp_pay_page()
end

function M:_on_btn_preview_item_info_click()
  if not self._selected_item_data then
    return
  end
  local item_id = self._selected_item_data.item_id or 0
  if 0 < item_id then
    item_module:open_item_info_dialog(item_id, back_bag_module:get_coin_or_item_num(item_id))
  end
end

function M:_on_track_toggle_changed(is_on)
  local npc_id = self._cur_npc_data and self._cur_npc_data.config_id or 0
  if npc_id <= 0 then
    return
  end
  if theme_season_module:is_npc_exchange_track_enabled(npc_id) == is_on then
    return
  end
  theme_season_module:set_npc_exchange_track_enabled(npc_id, is_on)
  UIUtil.show_tips_by_text_id(is_on and "ThemeSeason_UI_ExchangeTrackOn" or "ThemeSeason_UI_ExchangeTrackOff", self._cur_npc_data.name or "")
end

function M:_refresh_group_visibility()
  UIUtil.set_active(self._trans_npc_exhibit_group, not self._is_graduation)
  UIUtil.set_active(self._trans_graduation_group, self._is_graduation)
  if not_null(self._ui_state_model) then
    self._ui_state_model:SetState(self._is_graduation and MODEL_POSITION.GRADUATION or MODEL_POSITION.EXCHANGE)
  end
end

function M:refresh(npc_data)
  local prev_npc_id = self._cur_npc_data and self._cur_npc_data.config_id or 0
  if (npc_data and npc_data.config_id or 0) ~= prev_npc_id or self._is_graduation then
    self._need_item_enter_anim = true
    self._need_scroll_to_current = true
  end
  self._is_graduation = false
  self._cur_npc_data = npc_data
  self._selected_item_data = nil
  self._last_remain_seconds = -1
  if self._stage then
    self._stage:set_npc_visible(true)
  end
  self:_refresh_group_visibility()
  self:_refresh_remain_time_visibility()
  self:_refresh_bp_ownership()
  self:_refresh_collection_num()
  self:_refresh_track_toggle()
  self:_refresh_exchange_line_visibility()
  self:_refresh_exchange_items()
  self:_restore_selection_or_idle()
  if self._need_item_enter_anim then
    self._need_item_enter_anim = false
    self:_play_exhibit_group_enter_anim()
    self:_play_item_enter_anims()
  end
  if self._need_scroll_to_current then
    self._need_scroll_to_current = false
    self:_scroll_to_current_level()
  end
end

function M:_refresh_data_only()
  self._selected_item_data = nil
  self:_refresh_exchange_items()
  self:_refresh_collection_num()
end

function M:refresh_as_graduation()
  theme_season_module:update_season_time_state()
  self._is_graduation = true
  self._cur_npc_data = nil
  self._selected_item_data = nil
  self._last_remain_seconds = -1
  if self._stage then
    self._stage:set_mode(theme_season_module.EXCHANGE_STAGE_MODE.PREVIEW)
    self._stage:set_npc_visible(false)
  end
  self:_refresh_group_visibility()
  self:_refresh_remain_time_visibility()
  self._is_story_open = nil
  self:_refresh_go_to_btn()
  self:_refresh_bp_ownership()
  self:_refresh_collection_num()
  self:_refresh_track_toggle()
  self:_refresh_graduation_items()
  self:_select_default_graduation_item()
end

function M:_refresh_graduation_items()
  local items = theme_season_module:get_graduation_items()
  local on_select = pack(self, M._on_graduation_item_clicked)
  local on_exchange = pack(self, M._on_graduation_exchange_click)
  for i = 1, #items do
    local panel = self._graduation_item_panels[i]
    if panel == nil then
      panel = self:_create_row_panel(self._list_item_graduation, graduation_item_cls)
      self._graduation_item_panels[i] = panel
    end
    if panel then
      panel:refresh(items[i], i, on_select, on_exchange)
      panel:set_active(true)
    end
  end
  self:_hide_extra_panels(self._graduation_item_panels, #items)
end

function M:_select_default_graduation_item()
  local items = theme_season_module:get_graduation_items()
  if #items == 0 then
    return
  end
  local target
  local selected_id = self._selected_item_data and self._selected_item_data.item_id or 0
  if 0 < selected_id then
    for _, data in ipairs(items) do
      if data.item_id == selected_id then
        target = data
        break
      end
    end
  end
  if target == nil then
    for _, data in ipairs(items) do
      if (data.exchange_state or GRADUATE_EXCHANGE_STATE.LOCKED) ~= GRADUATE_EXCHANGE_STATE.EXCHANGED then
        target = data
        break
      end
    end
  end
  self:_on_graduation_item_clicked(target or items[1])
end

function M:_on_graduation_item_clicked(data)
  if not data then
    return
  end
  local item_id = data.item_id or 0
  local is_same_item = self:_is_graduation_item_previewing(item_id)
  self._selected_item_data = data
  if is_same_item then
    self:_refresh_preview_info(item_id)
    self:_refresh_bp_ownership()
    self:_refresh_exchange_button_state()
  else
    self:_refresh_preview(item_id)
  end
  self:_refresh_selection_visual()
end

function M:_is_graduation_item_previewing(item_id)
  local selected = self._selected_item_data
  if not (not (item_id <= 0) and selected) or selected.item_id ~= item_id then
    return false
  end
  if self._pending_model_item_id == item_id then
    return true
  end
  local view = self._model_preview_view
  return view ~= nil and view:is_showing() and view:get_current_item_id() == item_id
end

function M:_on_graduation_exchange_click(data)
  if not data or self:_is_season_closed() then
    return
  end
  self:_on_graduation_item_clicked(data)
  local state = data.exchange_state or GRADUATE_EXCHANGE_STATE.LOCKED
  if state == GRADUATE_EXCHANGE_STATE.EXCHANGED then
    return
  end
  if state == GRADUATE_EXCHANGE_STATE.LOCKED then
    UIUtil.show_tips_by_text_id("ThemeSeason_UI_025", data.required_story_count or 0)
    return
  end
  if state == GRADUATE_EXCHANGE_STATE.LACKED_COIN then
    common_ui_module:show_coin_lack_dialog(data.cost_item_id or 0)
    return
  end
  local config_id = data.config_id or 0
  if config_id <= 0 then
    return
  end
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(self:_build_graduation_confirm_text(data), UIUtil.get_text_by_id("Common_Confirm"), UIUtil.get_text_by_id("Common_No"), UIUtil.get_text_by_id("ThemeSeason_UI_GraduationExchangeTitle"))
  popup:set_callbacks(function()
    if self:_is_season_closed() then
      return
    end
    CsThemeSeasonModuleUtil.SendGraduateExchangeReq(config_id)
  end)
  popup:show()
end

function M:_build_graduation_confirm_text(data)
  local cost_id = data.cost_item_id or 0
  local coin_cfg = 0 < cost_id and item_module:get_cfg_by_id(cost_id) or nil
  local item_cfg = item_module:get_cfg_by_id(data.item_id or 0)
  return UIUtil.get_text_by_id("ThemeSeason_UI_042", self:_build_coin_sprite_tag(cost_id), coin_cfg and coin_cfg.name or "", tostring(data.cost_item_count or 0), item_cfg and item_cfg.name or "")
end

function M:_on_graduate_exchange_rsp()
  if not self._is_graduation then
    return
  end
  self:_refresh_graduation_items()
  self:_select_default_graduation_item()
end

function M:_on_bp_purchased()
  if self._is_graduation then
    self:refresh_as_graduation()
  elseif self._cur_npc_data then
    self:refresh(self._cur_npc_data)
  end
end

function M:_play_exhibit_group_enter_anim()
  local anim = self._anim_npc_exhibit_group
  if is_null(anim) or not anim.gameObject.activeInHierarchy then
    return
  end
  anim:Stop()
  anim:Play()
  anim:Sample()
end

function M:_play_item_enter_anims()
  for _, panel in ipairs(self:_collect_active_item_panels()) do
    panel:play_row_enter_anim()
  end
end

function M:_collect_active_item_panels()
  local ordered = {}
  if not self._cur_npc_data then
    return ordered
  end
  local panels = self:_get_active_item_panels()
  for _, panel in ipairs(panels) do
    if panel and panel.is_active then
      ordered[#ordered + 1] = panel
    end
  end
  return ordered
end

function M:_refresh_bp_ownership()
  local selected = self._selected_item_data
  local is_premium = selected ~= nil and not self._is_graduation and (selected.is_premium or false)
  if not is_premium or theme_season_module:is_season_ended() then
    UIUtil.set_active(self._trans_owned, false)
    UIUtil.set_active(self._trans_not_owned, false)
    return
  end
  local purchased = theme_season_module:has_purchased_bp()
  UIUtil.set_active(self._trans_owned, purchased)
  UIUtil.set_active(self._trans_not_owned, not purchased)
  if not_null(self._txt_owned_time) then
    UIUtil.set_text_by_id(self._txt_owned_time, BP_OWNED_TEXT_ID)
  end
  if not_null(self._txt_not_owned_time) then
    UIUtil.set_text_by_id(self._txt_not_owned_time, BP_NOT_OWNED_TEXT_ID)
  end
end

function M:_refresh_collection_num()
  if is_null(self._trans_npc_collection_num) then
    return
  end
  local npc_data = not self._is_graduation and self._cur_npc_data or nil
  local obtained, total = theme_season_module:get_npc_exchange_progress(npc_data and npc_data.config_id or 0)
  UIUtil.set_active(self._trans_npc_collection_num, 0 < total)
  if total <= 0 then
    return
  end
  if not_null(self._txt_collection_title) then
    UIUtil.set_text_by_id(self._txt_collection_title, COLLECTION_TITLE_TEXT_ID, npc_data.name or "")
  end
  if not_null(self._txt_collection_num) then
    UIUtil.set_text(self._txt_collection_num, string.format("<size=50>%d</size>/%d", obtained, total))
  end
  if not_null(self._img_npc_head) then
    local icon = npc_data.icon or ""
    UIUtil.set_active(self._img_npc_head, icon ~= "")
    if icon ~= "" then
      UIUtil.set_image(self._img_npc_head, icon, self:get_load_proxy())
    end
  end
end

function M:_refresh_track_toggle()
  if is_null(self._tog_track) then
    return
  end
  local npc_id = self._cur_npc_data and self._cur_npc_data.config_id or 0
  if npc_id <= 0 or self._is_star_bay_mode then
    UIUtil.set_active(self._tog_track, false)
    return
  end
  UIUtil.set_active(self._tog_track, true)
  self._tog_track.isOnValue = theme_season_module:is_npc_exchange_track_enabled(npc_id)
end

function M:_refresh_exchange_line_visibility()
  local is_season = self._cur_npc_data and self._cur_npc_data.is_season or false
  UIUtil.set_active(self._scroll_season, is_season)
  UIUtil.set_active(self._scroll_normal, not is_season)
end

function M:_refresh_exchange_items()
  if not self._cur_npc_data then
    return
  end
  if self._cur_npc_data.is_season then
    self:_refresh_season_rows()
  else
    self:_refresh_normal_rows()
  end
end

function M:_refresh_season_rows()
  local rows = self:_get_season_rows()
  local on_click = pack(self, M._on_exchange_item_clicked)
  local count = #rows
  for i = 1, count do
    local row = rows[i]
    local panel = self._premium_item_panels[i]
    if panel == nil then
      panel = self:_create_row_panel(self._list_item_season, premium_item_cls)
      self._premium_item_panels[i] = panel
      if panel then
        panel:set_red_point_ignore_track(self._is_star_bay_mode)
      end
    end
    if panel then
      panel:set_row_position(i == 1, i == count)
      if row.is_final then
        panel:refresh_as_final(row, on_click)
      else
        panel:refresh(row, row.level or i, on_click)
      end
      panel:set_active(true)
      if panel.set_first_exchange_item_tutorial_key then
        panel:set_first_exchange_item_tutorial_key(not self._is_star_bay_mode and i == 1)
      end
    end
  end
  self:_hide_extra_panels(self._premium_item_panels, count)
end

function M:_refresh_normal_rows()
  local rows = self:_get_normal_rows()
  local on_click = pack(self, M._on_exchange_item_clicked)
  local count = #rows
  for i = 1, count do
    local data = rows[i]
    local panel = self._normal_item_panels[i]
    if panel == nil then
      panel = self:_create_row_panel(self._list_item_normal, normal_item_cls)
      self._normal_item_panels[i] = panel
      if panel then
        panel:set_red_point_ignore_track(self._is_star_bay_mode)
      end
    end
    if panel then
      panel:set_row_position(i == 1, i == count)
      panel:refresh(data, data.level or i, on_click)
      panel:set_active(true)
      if panel.set_first_exchange_item_tutorial_key then
        panel:set_first_exchange_item_tutorial_key(self._is_star_bay_mode and i == 1)
      end
    end
  end
  self:_hide_extra_panels(self._normal_item_panels, count)
end

function M:_hide_extra_panels(panels, used_count)
  for i = used_count + 1, #panels do
    local panel = panels[i]
    if panel then
      if panel.set_first_exchange_item_tutorial_key then
        panel:set_first_exchange_item_tutorial_key(false)
      end
      panel:set_active(false)
    end
  end
end

function M:_create_row_panel(list_binder, cls)
  if is_null(list_binder) then
    return nil
  end
  local obj = list_binder:AddItem(0)
  if is_null(obj) then
    return nil
  end
  return self:add_panel(cls, obj)
end

function M:_get_active_item_panels()
  local is_season = self._cur_npc_data and self._cur_npc_data.is_season or false
  return is_season and self._premium_item_panels or self._normal_item_panels
end

function M:_scroll_to_current_level()
  local is_season = self._cur_npc_data and self._cur_npc_data.is_season or false
  local scroll = is_season and self._scroll_season or self._scroll_normal
  if is_null(scroll) then
    return
  end
  local rows = is_season and self:_get_season_rows() or self:_get_normal_rows()
  local count = #rows
  if count <= 1 then
    return
  end
  local target = 1
  for i, row in ipairs(rows) do
    if row.level_state == LEVEL_STATE.CURRENT then
      target = i
      break
    end
  end
  scroll.verticalNormalizedPosition = math.clamp(1 - (target - 1) / (count - 1), 0, 1)
end

function M:_scroll_to_selected_item()
  local selected = self._selected_item_data
  if not selected or not self._cur_npc_data then
    return
  end
  local scroll = self._cur_npc_data.is_season and self._scroll_season or self._scroll_normal
  if is_null(scroll) then
    return
  end
  local index = self:_find_row_index_by_config_id(selected.config_id)
  local panel = index and self:_get_active_item_panels()[index] or nil
  local row = panel and panel.rect_trans or nil
  local content = scroll.content
  local viewport = scroll.viewport
  if is_null(row) or is_null(content) or is_null(viewport) then
    return
  end
  local anim_state = self:_get_playing_exhibit_group_anim_state()
  local anim_time = anim_state and anim_state.normalizedTime or 0
  if anim_state then
    anim_state.normalizedTime = 1
    self._anim_npc_exhibit_group:Sample()
  end
  LayoutRebuilder.ForceRebuildLayoutImmediate(content)
  self:_apply_scroll_to_reveal_row(scroll, content, viewport, row)
  if anim_state then
    anim_state.normalizedTime = anim_time
    self._anim_npc_exhibit_group:Sample()
    LayoutRebuilder.ForceRebuildLayoutImmediate(content)
  end
end

function M:_apply_scroll_to_reveal_row(scroll, content, viewport, row)
  local view_height = viewport.rect.height
  local scrollable = content.rect.height - view_height
  if scrollable <= 0 then
    return
  end
  local row_height = row.rect.height
  local pivot_y = content:InverseTransformPoint(row.position).y
  local row_top = content.rect.yMax - (pivot_y + row_height * (1 - row.pivot.y))
  local row_bottom = row_top + row_height
  local offset = (1 - scroll.verticalNormalizedPosition) * scrollable
  local target = offset
  if row_top < offset then
    target = row_top
  elseif row_bottom > offset + view_height then
    target = row_bottom - view_height
  end
  if target == offset then
    return
  end
  scroll:StopMovement()
  scroll.verticalNormalizedPosition = 1 - math.clamp(target / scrollable, 0, 1)
end

function M:_get_playing_exhibit_group_anim_state()
  local anim = self._anim_npc_exhibit_group
  if is_null(anim) or not anim.isPlaying then
    return nil
  end
  local clip = anim.clip
  if is_null(clip) then
    return nil
  end
  return anim:get_Item(clip.name)
end

function M:_find_row_index_by_config_id(config_id)
  if not config_id or not self._cur_npc_data then
    return nil
  end
  if self._cur_npc_data.is_season then
    for i, row in ipairs(self:_get_season_rows()) do
      if row.basic_item and row.basic_item.config_id == config_id or row.premium_item and row.premium_item.config_id == config_id then
        return i
      end
    end
  else
    for i, item in ipairs(self:_get_normal_rows()) do
      if item.config_id == config_id then
        return i
      end
    end
  end
  return nil
end

function M:_on_exchange_item_clicked(item_data)
  if not item_data then
    return
  end
  local item_id = item_data.item_id
  if not item_id or item_id <= 0 then
    return
  end
  self._selected_item_data = item_data
  local npc_id = self._cur_npc_data and self._cur_npc_data.config_id or 0
  if 0 < npc_id and item_data.config_id then
    self._selection_memory[npc_id] = item_data.config_id
  end
  if self._stage then
    self._stage:set_mode(theme_season_module.EXCHANGE_STAGE_MODE.PREVIEW)
  end
  self:_refresh_preview(item_id)
  self:_refresh_selection_visual()
  self:_refresh_remain_time_visibility()
  lua_event_module:send_event(lua_event_module.event_type.on_npc_exchange_item_selected, self:_get_display_cost_id(item_data))
end

function M:_restore_selection_or_idle()
  if not self._stage or not self._stage:is_presenting() then
    self:_select_default_item()
    return
  end
  local npc_id = self._cur_npc_data and self._cur_npc_data.config_id or 0
  local memo_config_id = self._selection_memory[npc_id]
  local target = memo_config_id and self:_find_item_by_config_id(memo_config_id) or nil
  if target then
    self:_on_exchange_item_clicked(target)
  else
    self:_enter_idle()
  end
end

function M:_enter_idle()
  self._selected_item_data = nil
  local npc_id = self._cur_npc_data and self._cur_npc_data.config_id or 0
  if 0 < npc_id then
    self._selection_memory[npc_id] = nil
  end
  self:hide_model_preview(true)
  self:_refresh_preview_info(0)
  self:_refresh_bp_ownership()
  self:_refresh_selection_visual()
  self:_refresh_exchange_button_state()
  self:_refresh_remain_time_visibility()
  lua_event_module:send_event(lua_event_module.event_type.on_npc_exchange_item_selected, 0)
  if self._stage then
    self._stage:set_mode(theme_season_module.EXCHANGE_STAGE_MODE.IDLE)
  end
end

function M:_on_stage_npc_clicked()
  if self._is_graduation or not self._selected_item_data then
    return
  end
  self:_enter_idle()
end

function M:_find_item_by_config_id(config_id)
  if not self._cur_npc_data or not config_id then
    return nil
  end
  if self._cur_npc_data.is_season then
    for _, row in ipairs(self:_get_season_rows()) do
      if row.basic_item and row.basic_item.config_id == config_id then
        return row.basic_item
      end
      if row.premium_item and row.premium_item.config_id == config_id then
        return row.premium_item
      end
    end
  else
    for _, item in ipairs(self:_get_normal_rows()) do
      if item.config_id == config_id then
        return item
      end
    end
  end
  return nil
end

function M:_refresh_selection_visual()
  local sel_id = self._selected_item_data and self._selected_item_data.config_id or nil
  if self._is_graduation then
    for _, panel in ipairs(self._graduation_item_panels) do
      if panel then
        local data = panel:get_data()
        panel:set_selected(data ~= nil and data.config_id == sel_id)
      end
    end
    return
  end
  for _, panel in ipairs(self._normal_item_panels) do
    if panel then
      panel:sync_selection(sel_id)
    end
  end
  for _, panel in ipairs(self._premium_item_panels) do
    if panel then
      panel:sync_selection(sel_id)
    end
  end
end

function M:_refresh_preview(item_id)
  self:_refresh_model_preview(item_id)
  self:_refresh_preview_info(item_id)
  self:_refresh_bp_ownership()
  self:_refresh_exchange_button_state()
end

function M:_refresh_model_preview(item_id)
  if not self._model_preview_view then
    return
  end
  if self:_should_defer_model_preview() then
    self._pending_model_item_id = item_id
    self._model_preview_view:hide_preview(true)
    return
  end
  self._pending_model_item_id = nil
  self._model_preview_view:show_item(item_id, self:get_load_proxy())
end

function M:_should_defer_model_preview()
  if theme_season_module:is_npc_bonus_performing() then
    return true
  end
  return self._stage ~= nil and self._stage:is_camera_settling()
end

function M:_flush_pending_model_preview()
  local item_id = self._pending_model_item_id
  if item_id == nil or self:_should_defer_model_preview() then
    return
  end
  self._pending_model_item_id = nil
  if self._model_preview_view then
    self._model_preview_view:show_item(item_id, self:get_load_proxy())
  end
end

function M:hide_model_preview(instant)
  self._pending_model_item_id = nil
  if self._model_preview_view then
    self._model_preview_view:hide_preview(instant)
  end
end

function M:_refresh_preview_info(item_id)
  local item_cfg = item_id and 0 < item_id and item_module:get_cfg_by_id(item_id) or nil
  if not_null(self._txt_preview_item_name) then
    UIUtil.set_text(self._txt_preview_item_name, item_cfg and item_cfg.name or "")
  end
  if not_null(self._btn_preview_item_info) then
    UIUtil.set_active(self._btn_preview_item_info, item_cfg ~= nil)
  end
  self:_refresh_preview_quality(item_cfg)
end

function M:_refresh_preview_quality(item_cfg)
  if is_null(self._img_quality) then
    return
  end
  if not item_cfg then
    UIUtil.set_active(self._img_quality, false)
    return
  end
  UIUtil.set_active(self._img_quality, true)
  if not_null(self._ui_state_quality) then
    self._ui_state_quality:SetState(item_cfg.rank or 0)
  end
end

function M:_refresh_exchange_button_state()
  if self._is_graduation then
    return
  end
  self:_apply_exchange_button_state()
end

function M:_refresh_exchange_btn_red_point()
  if is_null(self._btn_exchange_red_point) then
    return
  end
  local selected = self._selected_item_data
  local target = self:_get_unlock_basic_of_premium(selected) or selected
  local rp = theme_season_module:get_exchange_item_red_point(target, self._is_star_bay_mode)
  self._btn_exchange_red_point:ShowRedPoint(rp == RedPointType.StrongRP and RedPointType.StrongRP or RedPointType.None)
end

function M:_set_tip_frames(show_got, unlock_text_id)
  if show_got and not_null(self._txt_img_get) then
    UIUtil.set_text_by_id(self._txt_img_get, OBTAINED_TEXT_ID)
  end
  UIUtil.set_active(self._trans_img_get, show_got)
  local has_unlock = string.is_valid(unlock_text_id)
  if has_unlock and not_null(self._txt_img_unlock) then
    UIUtil.set_text_by_id(self._txt_img_unlock, unlock_text_id)
  end
  UIUtil.set_active(self._trans_img_unlock, has_unlock)
end

function M:_apply_exchange_button_state()
  if self._is_star_bay_mode and self:_is_cur_npc_season_over() then
    if not_null(self._btn_get_all_red_point) then
      self._btn_get_all_red_point:ShowRedPoint(RedPointType.None)
    end
    if not_null(self._btn_exchange_red_point) then
      self._btn_exchange_red_point:ShowRedPoint(RedPointType.None)
    end
    UIUtil.set_active(self._btn_exchange, false)
    UIUtil.set_active(self._btn_get_all, false)
    UIUtil.set_active(self._btn_buy, false)
    UIUtil.set_active(self._trans_coin_group, false)
    self:_set_tip_frames(false, WAIT_NEXT_ENCOUNTER_TEXT_ID)
    return
  end
  local claimables = self:_get_claimable_premium_items()
  if not_null(self._btn_get_all_red_point) then
    local has_claimable = 0 < #claimables
    self._btn_get_all_red_point:ShowRedPoint(has_claimable and RedPointType.GiftRP or RedPointType.None)
  end
  self:_refresh_exchange_btn_red_point()
  local selected = self._selected_item_data
  if not selected then
    UIUtil.set_active(self._btn_exchange, false)
    UIUtil.set_active(self._btn_get_all, false)
    UIUtil.set_active(self._btn_buy, false)
    UIUtil.set_active(self._trans_coin_group, false)
    self:_set_tip_frames(false, nil)
    return
  end
  local is_obtained, is_exchangeable, lock_tip = self:_get_item_gate(selected)
  if is_obtained then
    UIUtil.set_active(self._btn_buy, false)
    UIUtil.set_active(self._btn_get_all, false)
    if theme_season_module:can_repeat_exchange(selected) then
      self:_set_tip_frames(false, nil)
      UIUtil.set_active(self._btn_exchange, true)
      UIUtil.set_text_by_id(self._txt_btn_exchange, REPEAT_EXCHANGE_BTN_TEXT_ID)
      self:_refresh_exchange_coin_area({
        cost_item_id = selected.repeat_cost_item_id,
        cost_item_count = selected.repeat_cost_item_count
      })
      return
    end
    UIUtil.set_active(self._btn_exchange, false)
    UIUtil.set_active(self._trans_coin_group, false)
    self:_set_tip_frames(true, nil)
    return
  end
  local is_premium = selected.is_premium or false
  local show_buy = is_premium and not theme_season_module:has_purchased_bp() and not self:_is_cur_npc_season_over()
  UIUtil.set_active(self._btn_buy, show_buy)
  if is_premium and not theme_season_module:has_purchased_bp() then
    UIUtil.set_active(self._btn_exchange, false)
    UIUtil.set_active(self._btn_get_all, false)
    UIUtil.set_active(self._trans_coin_group, false)
    self:_set_tip_frames(false, nil)
    return
  end
  local unlock_basic = self:_get_unlock_basic_of_premium(selected)
  if unlock_basic then
    self:_set_tip_frames(false, nil)
    UIUtil.set_active(self._btn_get_all, false)
    UIUtil.set_active(self._btn_exchange, true)
    UIUtil.set_text_by_id(self._txt_btn_exchange, EXCHANGE_BTN_TEXT_ID)
    self:_refresh_exchange_coin_area(unlock_basic)
    return
  end
  if not is_exchangeable then
    UIUtil.set_active(self._btn_exchange, false)
    UIUtil.set_active(self._btn_get_all, false)
    UIUtil.set_active(self._trans_coin_group, false)
    self:_set_tip_frames(false, lock_tip)
    return
  end
  self:_set_tip_frames(false, nil)
  if is_premium and (selected.cost_item_count or 0) == 0 then
    UIUtil.set_active(self._btn_exchange, false)
    UIUtil.set_active(self._btn_get_all, true)
    local is_batch = 2 <= #claimables
    UIUtil.set_text(self._txt_btn_get_all, UIUtil.get_text_by_id(is_batch and "ThemeSeason_UI_043" or "ThemeSeason_UI_028"))
  else
    UIUtil.set_active(self._btn_get_all, false)
    UIUtil.set_active(self._btn_exchange, true)
    UIUtil.set_text_by_id(self._txt_btn_exchange, EXCHANGE_BTN_TEXT_ID)
  end
  self:_refresh_exchange_coin_area()
end

function M:_refresh_exchange_coin_area(cost_data)
  local data = cost_data or self._selected_item_data
  if not data then
    UIUtil.set_active(self._trans_coin_group, false)
    return
  end
  local cost_count = data.cost_item_count or 0
  if cost_count == 0 then
    UIUtil.set_active(self._trans_coin_group, false)
    return
  end
  UIUtil.set_active(self._trans_coin_group, true)
  local cost_id = data.cost_item_id or 0
  if 0 < cost_id then
    item_module:set_item_icon(self._img_icon_coin, cost_id, nil, nil, self:get_load_proxy())
  end
  local owned = 0 < cost_id and back_bag_module:get_coin_or_item_num(cost_id) or 0
  UIUtil.set_text(self._txt_exchange_need_num, TextMapFormatUtil.FormatInteger(cost_count), cost_count <= owned and COST_COLOR_ENOUGH or COST_COLOR_LACK)
end

function M:_select_default_item()
  if not self._cur_npc_data then
    return
  end
  local target_item = self:_get_selectable_final_item()
  if not target_item then
    if self._cur_npc_data.is_season then
      target_item = self:_find_best_season_item()
    else
      target_item = self:_find_best_normal_item()
    end
  end
  if target_item then
    self:_on_exchange_item_clicked(target_item)
  end
end

function M:_get_selectable_final_item()
  if not self._cur_npc_data then
    return nil
  end
  local npc_id = self._cur_npc_data.config_id or 0
  local exchange_data = theme_season_module:get_npc_exchange_data(npc_id)
  if self._cur_npc_data.is_season then
    local final_row = exchange_data.premium_final
    local premium_item = final_row and final_row.premium_item or nil
    if premium_item and (premium_item.get_state or 0) == 1 then
      return premium_item
    end
  else
    local final_data = exchange_data.free_final
    if final_data and (final_data.get_state or 0) == 1 then
      return final_data
    end
  end
  return nil
end

function M:_find_best_season_item()
  local rows = self:_get_season_rows()
  if #rows == 0 then
    return nil
  end
  for _, d in ipairs(rows) do
    if d.basic_item and d.basic_item.get_state == 1 then
      return d.basic_item
    end
    if d.premium_item and d.premium_item.lock_state == 1 and d.premium_item.get_state ~= 2 then
      return d.premium_item
    end
  end
  return self:_pick_season_row_item(self:_find_current_level_row(rows)) or self:_pick_season_row_item(rows[1])
end

function M:_pick_season_row_item(row)
  if not row then
    return nil
  end
  if row.is_final then
    return row.premium_item
  end
  local basic, premium = row.basic_item, row.premium_item
  if basic and (basic.get_state or 0) ~= 2 then
    return basic
  end
  if premium and (premium.get_state or 0) ~= 2 then
    return premium
  end
  return basic or premium
end

function M:_find_current_level_row(rows)
  for i, row in ipairs(rows) do
    if row.level_state == LEVEL_STATE.CURRENT then
      return row, i
    end
  end
  return nil, nil
end

function M:_find_best_normal_item()
  local rows = self:_get_normal_rows()
  if #rows == 0 then
    return nil
  end
  local current_row, current_index = self:_find_current_level_row(rows)
  if current_row then
    if current_row.get_state == 1 then
      return current_row
    end
    if current_index < #rows then
      return rows[current_index + 1]
    end
  end
  return current_row or rows[1]
end

function M:_get_season_rows()
  local npc_id = self._cur_npc_data and self._cur_npc_data.config_id or 0
  local exchange_data = theme_season_module:get_npc_exchange_data(npc_id)
  local rows = {}
  for _, row in ipairs(exchange_data.premium_items or {}) do
    rows[#rows + 1] = row
  end
  if exchange_data.premium_final then
    rows[#rows + 1] = exchange_data.premium_final
  end
  return rows
end

function M:_get_normal_rows()
  local npc_id = self._cur_npc_data and self._cur_npc_data.config_id or 0
  local exchange_data = theme_season_module:get_npc_exchange_data(npc_id)
  local rows = {}
  for _, item in ipairs(exchange_data.free_items or {}) do
    rows[#rows + 1] = item
  end
  if exchange_data.free_final then
    rows[#rows + 1] = exchange_data.free_final
  end
  return rows
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  self:refresh_remaining_time(theme_season_module:get_remaining_seconds())
  if self._stage then
    self._stage:tick(deltaTime)
  end
  self:_flush_pending_model_preview()
end

function M:_can_show_remain_time()
  if self._is_star_bay_mode and not self._selected_item_data then
    return false
  end
  local is_season = self._is_graduation or self._cur_npc_data and self._cur_npc_data.is_season or false
  return is_season and theme_season_module:is_season_active()
end

function M:_refresh_remain_time_visibility()
  if is_null(self._txt_remain_time) then
    return
  end
  local can_show = self:_can_show_remain_time()
  UIUtil.set_active(self._txt_remain_time, can_show)
  if can_show then
    self._last_remain_seconds = -1
  end
end

function M:refresh_remaining_time(remain_seconds)
  if remain_seconds == self._last_remain_seconds then
    return
  end
  self._last_remain_seconds = remain_seconds
  if not self:_can_show_remain_time() then
    return
  end
  if not_null(self._txt_remain_time) then
    local time_text = theme_season_module:format_season_remaining_time(remain_seconds)
    UIUtil.set_text(self._txt_remain_time, time_text)
  end
end

return M
