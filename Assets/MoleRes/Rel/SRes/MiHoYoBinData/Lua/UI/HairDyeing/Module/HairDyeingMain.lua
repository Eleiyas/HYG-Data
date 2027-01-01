hair_dyeing_module = hair_dyeing_module or {}
local event_handler_names = {
  [EventID.LuaHairDyeSolidFlowerResult] = "_handle_solid_flower_result",
  [EventID.LuaHairDyeSolidDyeResult] = "_handle_solid_dye_result",
  [EventID.LuaHairDyeGradientFlowerResult] = "_handle_gradient_flower_result",
  [EventID.LuaHairDyeGradientDyeResult] = "_handle_gradient_dye_result",
  [EventID.LuaHairDyeExchangeInspirationResult] = "_handle_exchange_inspiration_result",
  [EventID.LuaHairDyeFragmentExchangeResult] = "_handle_fragment_exchange_result"
}
local FLOWER_WIN_TIP_DELAY = 0.6

function hair_dyeing_module:add_event()
  hair_dyeing_module:remove_event()
  self._events = {}
  for event_id, handler_name in pairs(event_handler_names) do
    self._events[event_id] = function(...)
      return hair_dyeing_module[handler_name](hair_dyeing_module, ...)
    end
  end
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaAddListener(event_id, fun)
  end
end

function hair_dyeing_module:remove_event()
  if self._events == nil then
    return
  end
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaRemoveListener(event_id, fun)
  end
  self._events = nil
end

function hair_dyeing_module:clear_dye_session()
  self:stop_region_brightness_pulse()
  self._cur_style_id = nil
  self._cur_dye_mode = nil
  self._cur_dye_part = nil
  self._cur_dye_type = nil
  self._selected_flower_ids = nil
  self._selected_flower_counts = nil
  self._selected_color_id = nil
  self._exchange_on_result = nil
  self._session_owned_colors = nil
  self:_clear_hair_dyeing_win_tips()
  self:_clear_pending_dye_request()
  self:cancel_rainbow_video_preloads()
end

function hair_dyeing_module:is_dye_request_pending()
  local pending = self._pending_dye_request
  if pending ~= nil and not pending.expired then
    return true
  end
  local page = self:_get_active_page()
  return page ~= nil and page.is_dye_performing ~= nil and page:is_dye_performing()
end

function hair_dyeing_module:_clear_hair_dyeing_win_tips()
  if self._flower_win_tip_delay_co ~= nil then
    CsCoroutineManagerUtil.StopCoroutine(self._flower_win_tip_delay_co)
    self._flower_win_tip_delay_co = nil
  end
  local tips = self._hair_dyeing_win_tips
  if tips == nil then
    return
  end
  self._hair_dyeing_win_tips = nil
  for tip_data in pairs(tips) do
    tip_data.interrupted = true
    tip_data.on_close = nil
    local interrupt = tip_data.interrupt
    tip_data.interrupt = nil
    if type(interrupt) == "function" then
      interrupt()
    end
  end
  hud_info_module:remove_hud_info_ui(hud_info_module.hud_ui_type.hair_dyeing_win_tip)
end

function hair_dyeing_module:_refresh_dye_button_state()
  local page = self:_get_active_page()
  if page ~= nil and page.refresh_dye_button_state then
    page:refresh_dye_button_state()
  end
end

function hair_dyeing_module:_next_dye_request_id()
  self._dye_request_id_seed = (self._dye_request_id_seed or 0) + 1
  return self._dye_request_id_seed
end

function hair_dyeing_module:_clear_pending_dye_request()
  local request_context = self._pending_dye_request
  self._pending_dye_request = nil
  if self._pending_dye_request_timeout_co ~= nil then
    CsCoroutineManagerUtil.StopCoroutine(self._pending_dye_request_timeout_co)
    self._pending_dye_request_timeout_co = nil
  end
  self:_set_rainbow_item_tip_suppressed(false)
  self:_finish_dye_fragment_tips(request_context, nil)
end

function hair_dyeing_module:_set_rainbow_item_tip_suppressed(suppressed)
  if self._rainbow_item_tip_suppressed == suppressed then
    return
  end
  self._rainbow_item_tip_suppressed = suppressed
  item_module:set_get_item_tip_suppressed(self.currency.rainbow_inspiration, suppressed)
end

function hair_dyeing_module:try_defer_fragment_item_tip(item_data)
  local pending = self._pending_dye_request
  if pending == nil or pending.expired then
    return false
  end
  local item_id = pending.dye_mode == self.dye_mode.flower and self.currency.inspiration_active or self.currency.inspiration_paid
  if item_data.ConFigID ~= item_id or item_data.Count <= 0 then
    return false
  end
  pending.fragment_item_tips = pending.fragment_item_tips or {}
  table.insert(pending.fragment_item_tips, {
    item_id = item_id,
    count = item_data.Count
  })
  return true
end

function hair_dyeing_module:_finish_dye_fragment_tips(request_context, rsp)
  local tips = request_context and request_context.fragment_item_tips
  if tips == nil then
    return
  end
  request_context.fragment_item_tips = nil
  local gain_item_id, gain_item_count = 0, 0
  if rsp ~= nil and rsp.Retcode == 0 and (request_context.dye_mode ~= self.dye_mode.flower or rsp.IsExplodedHair ~= true) then
    gain_item_id, gain_item_count = self:_get_rsp_gain_item(rsp)
  end
  for _, tip in ipairs(tips) do
    if tip.item_id ~= gain_item_id or gain_item_count <= 0 then
      local item_data = CS.Proto.Item()
      item_data.ConFigID = tip.item_id
      item_data.Count = tip.count
      item_module:show_get_item_tip(item_data)
    end
  end
end

function hair_dyeing_module:_take_pending_dye_request(rsp)
  local request_context = self._pending_dye_request
  local result_request_id = CsDyeingModuleUtil.GetHairDyeResultRequestId()
  if request_context == nil or request_context.request_id ~= result_request_id then
    Logger.LogWarning("[HairDyeing] ignore stale dye response, response request_id = " .. tostring(result_request_id) .. ", pending request_id = " .. tostring(request_context and request_context.request_id))
    return nil
  end
  self._pending_dye_request = nil
  self:_clear_pending_dye_request()
  self:_finish_dye_fragment_tips(request_context, rsp)
  return request_context
end

function hair_dyeing_module:set_region_brightness_pulse(dye_part, enable)
  self:stop_region_brightness_pulse()
  if not enable then
    return
  end
  if dye_part == self.dye_part.region then
    CsAppearanceManagerUtil.SetTempPlayerHairRegionBrightnessPulse(2, true)
  else
    CsAppearanceManagerUtil.SetTempPlayerHairRegionBrightnessPulse(1, true)
    CsAppearanceManagerUtil.SetTempPlayerHairRegionBrightnessPulse(2, true)
  end
end

function hair_dyeing_module:stop_region_brightness_pulse()
  CsAppearanceManagerUtil.SetTempPlayerHairRegionBrightnessPulse(0, false)
end

function hair_dyeing_module:open_hair_dyeing_page(entry_data)
  self:clear_dye_session()
  if entry_data and entry_data.style_id then
    self:set_cur_style_id(entry_data.style_id)
  end
  UIManagerInstance:open("UI/HairDyeing/HairDyeingPage", entry_data or {})
end

function hair_dyeing_module:open_help_dialog()
  self:report_help_click()
  UIManagerInstance:open("UI/CommonUI/IntroductionDialog", self.help_introduction_id)
end

function hair_dyeing_module:test_close_hair_dyeing_page()
  local page = UIManagerInstance:is_show("UI/HairDyeing/HairDyeingPage")
  if page ~= nil and page.is_active then
    UIManagerInstance:close(page.guid)
  end
end

function hair_dyeing_module:open_exchange_dialog(entry_data)
  local page = UIManagerInstance:is_show("UI/HairDyeing/HairDyeingPage")
  if page ~= nil and page.is_active and page.show_exchange then
    page:show_exchange(entry_data or {})
    return
  end
  Logger.LogWarning("[HairDyeing] HairDyeingPage 未打开，无法进入兑换工作区")
end

function hair_dyeing_module:open_flower_color_filter(entry_data)
  UIManagerInstance:open("UI/HairDyeing/HairDyeingFlowerFilterDialog", entry_data or {})
end

local default_flower_exchange_id = 1

function hair_dyeing_module:get_flower_exchange_config(exchange_id)
  exchange_id = exchange_id or default_flower_exchange_id
  local consume_ranks = list_to_table(CsDyeingModuleUtil.GetHairDyeRabbitExchangeConsumeRanks(exchange_id)) or {}
  local data = {
    exchange_id = exchange_id,
    required_flower_count = CsDyeingModuleUtil.GetHairDyeRabbitExchangeConsumeCount(exchange_id),
    reward_item_id = CsDyeingModuleUtil.GetHairDyeRabbitExchangeRewardItemId(exchange_id),
    reward_item_count = CsDyeingModuleUtil.GetHairDyeRabbitExchangeRewardCount(exchange_id),
    max_exchange_count = CsDyeingModuleUtil.GetHairDyeRabbitExchangeLimit(exchange_id),
    exchange_count = CsDyeingModuleUtil.GetHairDyeRabbitExchangeCount(exchange_id),
    exchange_time = CsDyeingModuleUtil.GetHairDyeRabbitExchangeTime(exchange_id),
    remaining_exchange_count = CsDyeingModuleUtil.GetHairDyeRabbitExchangeRemainingCount(exchange_id),
    consume_ranks = consume_ranks
  }
  if data.required_flower_count <= 0 or data.reward_item_id <= 0 or data.reward_item_count <= 0 or data.max_exchange_count <= 0 or #consume_ranks <= 0 then
    return nil
  end
  return data
end

function hair_dyeing_module:get_flower_exchange_refresh_remain_seconds(exchange_id)
  return CsDyeingModuleUtil.GetHairDyeRabbitExchangeRefreshRemainSeconds(exchange_id or default_flower_exchange_id) or 0
end

function hair_dyeing_module:request_flower_exchange(exchange_id, material_ids, material_counts)
  return CsDyeingModuleUtil.RequestHairDyeRabbitExchange(exchange_id or default_flower_exchange_id, material_ids, material_counts)
end

function hair_dyeing_module:open_flower_exchange_page(entry_data)
  entry_data = entry_data or {}
  local exchange_id = entry_data.exchange_id or default_flower_exchange_id
  local config = self:get_flower_exchange_config(exchange_id)
  if config == nil then
    UIUtil.show_tips_by_text_id("HairDyeing_FlowerExchange_NotReady")
    return
  end
  if config.remaining_exchange_count <= 0 then
    UIUtil.show_tips_by_text_id("HairDyeing_FlowerExchange_CycleLimit")
    return
  end
  entry_data.exchange_id = exchange_id
  UIManagerInstance:open("UI/HairDyeing/HairDyeingFlowerExchangePage", entry_data)
end

function hair_dyeing_module:get_material_num(item_id)
  return back_bag_module:get_coin_or_item_num(item_id)
end

function hair_dyeing_module:is_material_enough(item_id, need_num)
  need_num = need_num or 0
  return need_num <= 0 or need_num <= self:get_material_num(item_id)
end

function hair_dyeing_module:is_skip_dye_perform()
  return CsLocalSaveDataUtil.GetBool(LocalSaveID.HairDyeSkipDyePerform, false) == true
end

function hair_dyeing_module:set_skip_dye_perform(is_skip)
  CsLocalSaveDataUtil.SetBool(LocalSaveID.HairDyeSkipDyePerform, is_skip == true)
end

local FRAGMENT_EXCHANGE_MAX_COUNT = 99

function hair_dyeing_module:get_fragment_exchange_config()
  local cost_item_id = CsDyeingModuleUtil.GetHairDyeFragmentExchangeCostItemId() or 0
  local reward_item_id = CsDyeingModuleUtil.GetHairDyeFragmentExchangeRewardItemId() or 0
  local reward_count = CsDyeingModuleUtil.GetHairDyeFragmentExchangeRewardCount() or 0
  if cost_item_id <= 0 or reward_item_id <= 0 or reward_count <= 0 then
    return nil
  end
  return {
    cost_item_id = cost_item_id,
    reward_item_id = reward_item_id,
    reward_count = reward_count
  }
end

function hair_dyeing_module:is_fragment_exchange_reward(item_id)
  local config = self:get_fragment_exchange_config()
  return config ~= nil and item_id ~= nil and config.reward_item_id == item_id
end

function hair_dyeing_module:open_fragment_exchange_dialog()
  local config = self:get_fragment_exchange_config()
  if config == nil then
    Logger.LogWarning("[HairDyeing] open_fragment_exchange_dialog: fragmentexchange not configured")
    return
  end
  local cost_item_id = config.cost_item_id
  local cost_item_name = item_module:get_item_name_by_id(cost_item_id) or ""
  local reward_item_name = item_module:get_item_name_by_id(config.reward_item_id) or ""
  UIManagerInstance:open("UI/CommonUI/CommonConfirmExchangeDialog", {
    coin_id = config.reward_item_id,
    const_coin_id = cost_item_id,
    cost_step = 1,
    target_per_step = config.reward_count,
    max_num = FRAGMENT_EXCHANGE_MAX_COUNT,
    content_prefix = UIUtil.get_text_by_id("CommonConfirmExchangeDialog_txt_title") .. reward_item_name,
    not_enough_text_id = "HairDyeing_Exchange_NotEnough1",
    not_enough_text_args = {cost_item_name},
    exchange_callback = function(cost_num)
      return self:request_fragment_exchange(cost_num)
    end
  })
end

function hair_dyeing_module:set_cur_style_id(style_id)
  local prev_style_id = self._cur_style_id
  self._cur_style_id = style_id
  if prev_style_id ~= nil and prev_style_id ~= style_id then
    self:_notify_color_owned_changed()
  end
end

function hair_dyeing_module:sync_cur_style_id_from_appearance()
  local style_id = CsDyeingModuleUtil.GetCurrentHairDyeStyleId() or 0
  if 0 < style_id then
    self:set_cur_style_id(style_id)
  else
    self:set_cur_style_id(0)
  end
  return self:get_cur_style_id()
end

function hair_dyeing_module:mark_need_refresh_from_appearance()
  self._need_refresh_from_appearance = true
end

function hair_dyeing_module:consume_need_refresh_from_appearance()
  local need_refresh = self._need_refresh_from_appearance == true
  self._need_refresh_from_appearance = false
  return need_refresh
end

function hair_dyeing_module:get_cur_style_id()
  return self._cur_style_id or 0
end

function hair_dyeing_module:is_current_style_dyeable()
  if CsDyeingModuleUtil.IsFailHairEquipped() == true then
    return false
  end
  local style_id = self:get_cur_style_id()
  return 0 < style_id and CsDyeingModuleUtil.IsHasHairAssetData(style_id) == true
end

function hair_dyeing_module:show_cannot_dye_prompt(on_go_salon)
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id("HairDyeing_Fail_NeedChangeHair"), UIUtil.get_text_by_id("HairDyeing_Fail_GoAppearance"), UIUtil.get_text_by_id("Common_Cancel"), UIUtil.get_text_by_id("HairDyeing_Fail_Title"))
  popup:set_callbacks(function()
    if type(on_go_salon) == "function" then
      on_go_salon()
      return
    end
    appearance_module:open_appearance_page_with_preset({
      type = appearance_module.tab_type.dress,
      preset_attrib_type = appearance_module.appearance_attrib_type.hair_style,
      from_hair_dyeing = true
    })
  end)
  popup:show()
end

function hair_dyeing_module:set_dye_mode(dye_mode)
  self._cur_dye_mode = dye_mode
end

function hair_dyeing_module:set_dye_type(dye_type)
  self._cur_dye_type = dye_type
end

function hair_dyeing_module:set_dye_part(dye_part)
  self._cur_dye_part = dye_part
end

function hair_dyeing_module:set_selected_flowers(flower_ids, flower_counts)
  self._selected_flower_ids = flower_ids
  self._selected_flower_counts = flower_counts
end

function hair_dyeing_module:set_selected_color_id(color_id)
  self._selected_color_id = color_id
end

function hair_dyeing_module:preview_hair_color(color_id, dye_part)
  local style_id = self:get_cur_style_id()
  if style_id <= 0 or color_id == nil or color_id <= 0 then
    return false
  end
  local region_id = dye_part == self.dye_part.region and 2 or 1
  if 1 < region_id then
    CsDyeingModuleUtil.RefreshHairDyeTempPlayerColor()
  end
  return CsAppearanceManagerUtil.PreviewAppearanceColor(style_id, region_id, color_id)
end

function hair_dyeing_module:preview_exchange_hair_color(color_id, dye_part)
  local style_id = self:get_cur_style_id()
  if style_id <= 0 or color_id == nil or color_id <= 0 then
    return false
  end
  local region_id = dye_part == self.dye_part.region and 2 or 1
  return CsAppearanceManagerUtil.PreviewAppearanceColor(style_id, region_id, color_id)
end

function hair_dyeing_module:mark_color_owned(style_id, dye_part, color_id)
  if style_id == nil or style_id <= 0 or color_id == nil or color_id <= 0 then
    return
  end
  dye_part = dye_part or self.dye_part.global
  self._session_owned_colors = self._session_owned_colors or {}
  local color_ids_by_part = self._session_owned_colors[style_id]
  if color_ids_by_part == nil then
    color_ids_by_part = {}
    self._session_owned_colors[style_id] = color_ids_by_part
  end
  local color_ids = color_ids_by_part[dye_part]
  if color_ids == nil then
    color_ids = {}
    color_ids_by_part[dye_part] = color_ids
  end
  color_ids[color_id] = true
  self:_notify_color_owned_changed()
end

function hair_dyeing_module:is_color_owned(style_id, dye_part, color_id)
  local color_ids_by_part = self._session_owned_colors and self._session_owned_colors[style_id] or nil
  local color_ids = color_ids_by_part and color_ids_by_part[dye_part or self.dye_part.global] or nil
  if color_ids ~= nil and color_ids[color_id] == true then
    return true
  end
  return self:is_exchange_color_unlocked(style_id, dye_part, color_id)
end

function hair_dyeing_module:_notify_color_owned_changed()
  lua_event_module:send_event(lua_event_module.event_type.on_hair_dye_color_owned_changed)
end

function hair_dyeing_module:build_dye_req()
  return {
    style_id = self._cur_style_id,
    dye_mode = self._cur_dye_mode,
    dye_part = self._cur_dye_part,
    dye_type = self._cur_dye_type,
    material_ids = self._selected_flower_ids,
    material_counts = self._selected_flower_counts,
    color_id = self._selected_color_id
  }
end

function hair_dyeing_module:_is_repeated_hair_color_result(result_type)
  local rt = self.result_type
  return result_type == rt.inspiration_active or result_type == rt.inspiration_paid
end

function hair_dyeing_module:_is_repeated_dye_result(result_data)
  if result_data == nil then
    return false
  end
  if self:_is_repeated_hair_color_result(result_data.result_type) then
    return true
  end
  return result_data.gain_item_id == self.currency.inspiration_active or result_data.gain_item_id == self.currency.inspiration_paid
end

function hair_dyeing_module:_is_hair_color_win_tip_result(result_type, color_id)
  local rt = self.result_type
  if result_type == rt.fail or result_type == rt.rainbow_inspiration then
    return false
  end
  if result_type == rt.pure_color or result_type == rt.gradient_color or result_type == rt.inspiration_active or result_type == rt.inspiration_paid then
    return true
  end
  return color_id ~= nil and 0 < color_id
end

function hair_dyeing_module:_get_dye_result_color_id(rsp)
  if rsp == nil then
    return 0
  end
  local dye_part = rsp.dye_part or self._cur_dye_part or self.dye_part.global
  if dye_part == self.dye_part.region then
    if rsp.region_color_id ~= nil and 0 < rsp.region_color_id then
      return rsp.region_color_id
    end
    local region_color_ids = rsp.region_color_ids
    if region_color_ids ~= nil and 0 < #region_color_ids then
      return region_color_ids[1] or 0
    end
  end
  if rsp.color_id ~= nil and 0 < rsp.color_id then
    return rsp.color_id
  end
  if rsp.ColorId ~= nil and 0 < rsp.ColorId then
    return rsp.ColorId
  end
  return 0
end

function hair_dyeing_module:_get_dye_part_name(dye_part)
  if dye_part == self.dye_part.region then
    return UIUtil.get_text_by_id("HairDyeing_Result_Global")
  end
  return UIUtil.get_text_by_id("HairDyeing_Result_Region")
end

function hair_dyeing_module:_build_hair_dyeing_win_tip_data(rsp)
  rsp = rsp or {}
  local color_id = self:_get_dye_result_color_id(rsp)
  if not self:_is_hair_color_win_tip_result(rsp and rsp.result_type or nil, color_id) then
    return nil
  end
  if color_id <= 0 then
    return nil
  end
  local dye_part = rsp.dye_part or self._cur_dye_part or self.dye_part.global
  local color_name = self:get_color_name_by_block_id(color_id) or rsp.color_name or UIUtil.get_text_by_id("HairDyeing_Result_NewColor")
  local is_repeat = self:_is_repeated_hair_color_result(rsp.result_type)
  local repeat_tip
  if is_repeat then
    local repeat_text_id = "HairDyeing_Result_DuplicateFlower"
    local item_id = rsp.result_type == self.result_type.inspiration_paid and self.currency.inspiration_paid or self.currency.inspiration_active
    local item_cfg = item_module:get_cfg_by_id(item_id)
    local item_icon = item_cfg ~= nil and string.is_valid(item_cfg.icon) and string.format("<size=160%%><dynamicsprite=%s></size>", item_cfg.icon) or ""
    repeat_tip = UIUtil.get_text_by_id(repeat_text_id, item_icon, rsp.gain_item_count or 0)
  end
  return {
    color_id = color_id,
    color_name = color_name,
    dye_part = dye_part,
    part_name = self:_get_dye_part_name(dye_part),
    is_repeat = is_repeat,
    repeat_tip = repeat_tip
  }
end

function hair_dyeing_module:_show_hair_dyeing_win_tip(rsp, on_close)
  local tip_data = self:_build_hair_dyeing_win_tip_data(rsp or {})
  if tip_data == nil then
    if type(on_close) == "function" then
      on_close()
    end
    return
  end
  self:_clear_hair_dyeing_win_tips()
  self._hair_dyeing_win_tips = self._hair_dyeing_win_tips or {}
  self._hair_dyeing_win_tips[tip_data] = true
  
  function tip_data.on_close()
    if tip_data.interrupted then
      return
    end
    if self._hair_dyeing_win_tips ~= nil then
      self._hair_dyeing_win_tips[tip_data] = nil
    end
    if type(on_close) == "function" then
      on_close()
    end
  end
  
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.hair_dyeing_win_tip, tip_data)
end

function hair_dyeing_module:get_colors_by_color_sys(color_cfg)
  local color_group_id = color_cfg.color
  return CsDyeingModuleUtil.GetColorBlockIdsByGroupId(color_group_id) or {}
end

function hair_dyeing_module:request_dye(req_data, on_result)
  req_data = req_data or {}
  if self:is_dye_request_pending() then
    Logger.LogWarning("[HairDyeing] request_dye blocked: another dye request is pending")
    return false
  end
  if not self:is_current_style_dyeable() then
    Logger.LogWarning("[HairDyeing] request_dye blocked: current style not dyeable, style_id = " .. tostring(self:get_cur_style_id()))
    return false
  end
  local dye_mode = req_data.dye_mode or self._cur_dye_mode
  local page = self:_get_active_page()
  if page ~= nil and page.finish_dye_action then
    page:finish_dye_action(true)
  end
  local request_id = self:_next_dye_request_id()
  local previous_request = self._pending_dye_request
  self:_clear_pending_dye_request()
  self._pending_dye_request = {
    request_id = request_id,
    style_id = req_data.style_id or self:get_cur_style_id(),
    dye_mode = dye_mode,
    color_cfg_id = req_data.color_id or self._selected_color_id,
    expired = false
  }
  self._pending_dye_request_timeout_co = CsCoroutineManagerUtil.Invoke(self.dye_perform.timeout, function()
    self._pending_dye_request_timeout_co = nil
    local pending = self._pending_dye_request
    if pending ~= nil and pending.request_id == request_id then
      Logger.LogWarning("[HairDyeing] dye request timeout, release lock, request_id = " .. tostring(request_id))
      pending.expired = true
      self:_finish_dye_fragment_tips(pending, nil)
      self:_cancel_page_dye_perform(true)
      CsDyeingModuleUtil.CancelHairDyePresentation(request_id)
      self:_clear_pending_dye_request()
      self:_refresh_dye_button_state()
    end
    self:_set_rainbow_item_tip_suppressed(false)
  end)
  if dye_mode == self.dye_mode.dye then
    self:_set_rainbow_item_tip_suppressed(true)
  end
  self:_refresh_dye_button_state()
  local is_success, accepted = pcall(CsDyeingModuleUtil.RequestDyeHair, req_data.style_id or 0, req_data.dye_mode or 0, req_data.dye_part or 0, req_data.dye_type or 0, req_data.material_ids, req_data.material_counts, req_data.color_id or 0, req_data.region or 0, req_data.target_color_id or 0, request_id)
  if not is_success or accepted ~= true then
    self:_clear_pending_dye_request()
    self._pending_dye_request = previous_request
    self:_refresh_dye_button_state()
    if not is_success then
      Logger.LogError("[HairDyeing] RequestDyeHair failed: " .. tostring(accepted))
    end
    return false
  end
  local pending = self._pending_dye_request
  page = self:_get_active_page()
  if pending ~= nil and pending.request_id == request_id and dye_mode == self.dye_mode.dye and page ~= nil and page.begin_dye_perform then
    local display_tag = self.dye_perform_atl[dye_mode] or ""
    if self:is_skip_dye_perform() then
      page:play_dye_action(display_tag, nil, request_id)
    else
      page:begin_dye_perform(display_tag, nil, nil, request_id)
    end
  elseif dye_mode == self.dye_mode.dye and (page == nil or page._dye_action_request_id ~= request_id) then
    CsDyeingModuleUtil.CompleteHairDyePresentation(request_id)
  end
  return true
end

function hair_dyeing_module:_append_failure_fragment(result_data, rsp)
  if result_data == nil or result_data.result_type ~= self.result_type.fail then
    return result_data
  end
  result_data.failure_fragment_id, result_data.failure_fragment_count = self:_get_rsp_failure_fragment(rsp)
  return result_data
end

function hair_dyeing_module:_handle_solid_flower_result(rsp)
  local request_context = self:_take_pending_dye_request(rsp)
  if request_context == nil then
    return
  end
  if not self:_check_dye_result_rsp(rsp) then
    return
  end
  local gain_item_id, gain_item_count = self:_get_rsp_gain_item(rsp)
  local result_type = self.result_type.pure_color
  if self:_is_exploded_hair_result(rsp) then
    result_type = self.result_type.fail
  elseif 0 < gain_item_id then
    result_type = self.result_type.inspiration_active
  end
  local result_data = self:_build_dye_result_data(rsp.ColorId or 0, {}, result_type, gain_item_id, 0, 0, gain_item_count, self.dye_part.global, nil, nil, request_context)
  self:_show_dye_result_data(self:_append_failure_fragment(result_data, rsp))
end

function hair_dyeing_module:_handle_solid_dye_result(rsp)
  local request_context = self:_take_pending_dye_request(rsp)
  if request_context == nil then
    return
  end
  if not self:_check_dye_result_rsp(rsp) then
    return
  end
  local gain_item_id, gain_item_count = self:_get_rsp_gain_item(rsp)
  local rainbow_item_id, rainbow_item_count = self:_get_rsp_rainbow_item(rsp)
  local rainbow_inspiration_guid = rsp.RainbowInspirationGuid or 0
  local rainbow_inspiration_guid_value = tonumber(tostring(rainbow_inspiration_guid)) or 0
  local result_type = self.result_type.pure_color
  if 0 < rainbow_item_id or 0 < rainbow_inspiration_guid_value then
    result_type = self.result_type.rainbow_inspiration
  elseif 0 < gain_item_id then
    result_type = self.result_type.inspiration_paid
  end
  self:_show_dye_result_data(self:_build_dye_result_data(rsp.ColorId or 0, {}, result_type, gain_item_id, rainbow_inspiration_guid, 0, gain_item_count, self.dye_part.global, rainbow_item_id, rainbow_item_count, request_context))
end

function hair_dyeing_module:_handle_gradient_flower_result(rsp)
  local request_context = self:_take_pending_dye_request(rsp)
  if request_context == nil then
    return
  end
  if not self:_check_dye_result_rsp(rsp) then
    return
  end
  local gain_item_id, gain_item_count = self:_get_rsp_gain_item(rsp)
  local result_type = self.result_type.gradient_color
  if self:_is_exploded_hair_result(rsp) then
    result_type = self.result_type.fail
  elseif 0 < gain_item_id then
    result_type = self.result_type.inspiration_active
  end
  local result_data = self:_build_dye_result_data(rsp.ColorId or 0, self:_build_gradient_region_color_ids(rsp), result_type, gain_item_id, 0, rsp.RegionColorId or 0, gain_item_count, self.dye_part.region, nil, nil, request_context)
  self:_show_dye_result_data(self:_append_failure_fragment(result_data, rsp))
end

function hair_dyeing_module:_handle_gradient_dye_result(rsp)
  local request_context = self:_take_pending_dye_request(rsp)
  if request_context == nil then
    return
  end
  if not self:_check_dye_result_rsp(rsp) then
    return
  end
  local gain_item_id, gain_item_count = self:_get_rsp_gain_item(rsp)
  local rainbow_item_id, rainbow_item_count = self:_get_rsp_rainbow_item(rsp)
  local rainbow_inspiration_guid = rsp.RainbowInspirationGuid or 0
  local rainbow_inspiration_guid_value = tonumber(tostring(rainbow_inspiration_guid)) or 0
  local result_type = self.result_type.gradient_color
  if 0 < rainbow_item_id or 0 < rainbow_inspiration_guid_value then
    result_type = self.result_type.rainbow_inspiration
  elseif 0 < gain_item_id then
    result_type = self.result_type.inspiration_paid
  end
  self:_show_dye_result_data(self:_build_dye_result_data(rsp.ColorId or 0, self:_build_gradient_region_color_ids(rsp), result_type, gain_item_id, rainbow_inspiration_guid, rsp.RegionColorId or 0, gain_item_count, self.dye_part.region, rainbow_item_id, rainbow_item_count, request_context))
end

function hair_dyeing_module:_handle_exchange_inspiration_result(rsp)
  local on_result = self._exchange_on_result
  self._exchange_on_result = nil
  if type(on_result) == "function" then
    on_result(rsp)
  end
  if not self:_check_dye_result_rsp(rsp) then
    return
  end
  local style_id = self._cur_style_id
  local dye_part = self._cur_dye_part or self.dye_part.global
  local color_id = rsp.ResultColorId or 0
  
  local function present()
    self:mark_color_owned(style_id, dye_part, color_id)
    self:_show_hair_dyeing_win_tip({color_id = color_id, dye_part = dye_part})
  end
  
  local page = self:_get_active_page()
  if page ~= nil and page.finish_dye_perform then
    page:finish_dye_perform(present)
    return
  end
  present()
end

function hair_dyeing_module:_check_dye_result_rsp(rsp)
  if rsp == nil then
    self:_cancel_page_dye_perform()
    return false
  end
  if rsp.Retcode ~= 0 then
    self:_cancel_page_dye_perform()
    self:_show_dye_result_error(rsp.Retcode)
    return false
  end
  return true
end

function hair_dyeing_module:_get_active_page()
  local page = UIManagerInstance:is_show("UI/HairDyeing/HairDyeingPage")
  if page ~= nil and page.is_active then
    return page
  end
  return nil
end

function hair_dyeing_module:_cancel_page_dye_perform(cancel_request)
  local page = self:_get_active_page()
  if page ~= nil and page.cancel_dye_perform then
    page:cancel_dye_perform(cancel_request)
  end
end

function hair_dyeing_module:_show_dye_result_data(result_data)
  result_data = result_data or {}
  local page = self:_get_active_page()
  if result_data.result_type == self.result_type.fail then
    if page ~= nil and page.hold_fail_expression then
      page:hold_fail_expression()
    end
    self:_present_dye_result(result_data)
    return
  end
  local has_rainbow = self:_has_rainbow_inspiration(result_data)
  if has_rainbow then
    self:_preload_rainbow_videos()
    self:_set_rainbow_item_tip_suppressed(true)
  end
  if page ~= nil and page.finish_dye_perform then
    page:finish_dye_perform(function()
      self:_present_dye_result(result_data)
    end, has_rainbow, result_data.request_id)
    return
  end
  self:_present_dye_result(result_data)
end

function hair_dyeing_module:_present_dye_result(result_data)
  self:_set_rainbow_item_tip_suppressed(false)
  if result_data.result_type == self.result_type.fail then
    local fragment_items = {}
    if 0 < (result_data.failure_fragment_id or 0) and 0 < (result_data.failure_fragment_count or 0) then
      table.insert(fragment_items, {
        id = result_data.failure_fragment_id,
        num = result_data.failure_fragment_count
      })
    end
    
    local function show_fragment_rewards()
      if 0 < #fragment_items then
        self:_show_dye_item_rewards(fragment_items)
      end
    end
    
    local page = self:_get_active_page()
    if page ~= nil then
      page:show_result(result_data, show_fragment_rewards)
    else
      show_fragment_rewards()
    end
    return
  end
  if result_data.dye_mode == self.dye_mode.flower then
    local page = self:_get_active_page()
    if page ~= nil and page.play_flower_dye_action then
      page:play_flower_dye_action(result_data.request_id)
    else
      CsDyeingModuleUtil.CompleteHairDyePresentation(result_data.request_id or 0)
    end
  elseif result_data.dye_mode == self.dye_mode.dye and self:_get_active_page() == nil then
    CsDyeingModuleUtil.CompleteHairDyePresentation(result_data.request_id or 0)
  end
  local has_rainbow_inspiration = self:_has_rainbow_inspiration(result_data)
  local is_repeated = self:_is_repeated_dye_result(result_data)
  local color_id = self:_get_dye_result_color_id(result_data)
  local has_hair_color_result = 0 < color_id
  if has_hair_color_result and not is_repeated then
    self:mark_color_owned(result_data.style_id, result_data.dye_part, color_id)
  end
  
  local function show_color_result(on_after)
    local on_tip_close = on_after
    if has_hair_color_result then
      local win_tip_data = {}
      for key, value in pairs(result_data) do
        win_tip_data[key] = value
      end
      if is_repeated then
        win_tip_data.result_type = result_data.gain_item_id == self.currency.inspiration_active and self.result_type.inspiration_active or self.result_type.inspiration_paid
      elseif has_rainbow_inspiration then
        win_tip_data.result_type = result_data.dye_part == self.dye_part.region and self.result_type.gradient_color or self.result_type.pure_color
      end
      if result_data.dye_mode == self.dye_mode.flower then
        if self._flower_win_tip_delay_co ~= nil then
          CsCoroutineManagerUtil.StopCoroutine(self._flower_win_tip_delay_co)
        end
        self._flower_win_tip_delay_co = CsCoroutineManagerUtil.Invoke(FLOWER_WIN_TIP_DELAY, function()
          self._flower_win_tip_delay_co = nil
          self:_show_hair_dyeing_win_tip(win_tip_data, on_tip_close)
        end)
      else
        self:_show_hair_dyeing_win_tip(win_tip_data, on_tip_close)
      end
    elseif on_tip_close ~= nil then
      on_tip_close()
    end
  end
  
  if not has_rainbow_inspiration then
    show_color_result()
    return
  end
  local rainbow_item = {
    id = 0 < result_data.rainbow_item_id and result_data.rainbow_item_id or self.currency.rainbow_inspiration,
    num = 0 < result_data.rainbow_item_count and result_data.rainbow_item_count or 1
  }
  show_color_result()
  self:_play_rainbow_obtain_flow(rainbow_item, nil)
end

function hair_dyeing_module:_preload_rainbow_videos()
  local perform_cfg = self.dye_perform or {}
  
  local function preload_video(video_path, is_loop)
    if not string.is_valid(video_path) then
      return
    end
    local is_success, error_message = pcall(CsVideoManagerUtil.PreloadVideo, video_path, nil, false, true, is_loop == true)
    if not is_success then
      Logger.LogWarning("[HairDyeing] PreloadVideo failed, path = " .. tostring(video_path) .. ", error = " .. tostring(error_message))
    end
  end
  
  preload_video(perform_cfg.rainbow_video_part01, false)
  preload_video(perform_cfg.rainbow_video_part02, true)
end

function hair_dyeing_module:cancel_rainbow_video_preloads()
  local perform_cfg = self.dye_perform or {}
  if string.is_valid(perform_cfg.rainbow_video_part01) then
    CsVideoManagerUtil.CancelPreload(perform_cfg.rainbow_video_part01)
  end
  if string.is_valid(perform_cfg.rainbow_video_part02) then
    CsVideoManagerUtil.CancelPreload(perform_cfg.rainbow_video_part02)
  end
end

function hair_dyeing_module:_play_rainbow_obtain_flow(rainbow_item, show_color_result)
  local page = self:_get_active_page()
  local dialog_opened = false
  
  local function finish_perform_scene(restore_panel)
    local cur_page = self:_get_active_page()
    if cur_page ~= nil and cur_page.end_dye_perform then
      cur_page:end_dye_perform(restore_panel)
    end
  end
  
  local function open_dialog()
    if dialog_opened then
      return
    end
    dialog_opened = true
    if page ~= nil and page.cancel_cutscene_transition then
      page:cancel_cutscene_transition()
    end
    self:open_rainbow_obtain_dialog({
      item_id = rainbow_item.id,
      item_count = rainbow_item.num,
      on_exchange = function()
        finish_perform_scene(false)
        self:open_exchange_dialog({})
        if type(show_color_result) == "function" then
          show_color_result()
        end
      end,
      on_claim = function()
        finish_perform_scene()
        
        local function claim_rainbow()
          self:_show_dye_item_rewards({rainbow_item})
        end
        
        if type(show_color_result) == "function" then
          show_color_result(claim_rainbow)
        else
          claim_rainbow()
        end
      end
    })
  end
  
  local cutscene_id = self.dye_perform.rainbow_cutscene_id or 0
  if cutscene_id <= 0 then
    open_dialog()
    return
  end
  if page ~= nil and page.mark_cutscene_transition then
    page:mark_cutscene_transition()
  end
  local is_success, error_message = pcall(CsUIUtil.PlayTimeLine, cutscene_id, open_dialog, nil, nil)
  if not is_success then
    Logger.LogError("[HairDyeing] PlayTimeLine failed, id = " .. tostring(cutscene_id) .. ", " .. tostring(error_message))
    open_dialog()
  end
end

function hair_dyeing_module:open_rainbow_obtain_dialog(entry_data)
  UIManagerInstance:open("UI/HairDyeing/HairDyeingRainbowObtainDialog", entry_data or {})
end

function hair_dyeing_module:_has_rainbow_inspiration(result_data)
  if result_data == nil then
    return false
  end
  if result_data.result_type == self.result_type.rainbow_inspiration or 0 < (result_data.rainbow_item_id or 0) or result_data.gain_item_id == self.currency.rainbow_inspiration then
    return true
  end
  return 0 < (tonumber(tostring(result_data.gain_item_guid or 0)) or 0)
end

function hair_dyeing_module:_show_dye_result_error(retcode)
  if retcode == nil or retcode == 0 then
    return
  end
  local ret_str = CsUIUtil.GetEnumStr(typeof(RetCode), retcode)
  if string.is_valid(ret_str) then
    UIUtil.show_tips_by_text_id(ret_str)
    return
  end
  Logger.LogWarning("[HairDyeing] dye result failed, retcode = " .. tostring(retcode))
end

function hair_dyeing_module:_build_dye_result_data(color_id, region_color_ids, result_type, gain_item_id, gain_item_guid, region_color_id, gain_item_count, dye_part, rainbow_item_id, rainbow_item_count, request_context)
  request_context = request_context or {}
  local style_id = request_context.style_id or self._cur_style_id
  local color_cfg_id = request_context.color_cfg_id or self._selected_color_id
  local dye_mode = request_context.dye_mode or self._cur_dye_mode
  return {
    request_id = request_context.request_id,
    result_type = result_type,
    color_id = color_id or 0,
    region_color_id = region_color_id or 0,
    region_color_ids = region_color_ids or {},
    gain_item_id = gain_item_id or 0,
    gain_item_count = gain_item_count or 0,
    gain_item_guid = gain_item_guid or 0,
    rainbow_item_id = rainbow_item_id or 0,
    rainbow_item_count = rainbow_item_count or 0,
    style_id = style_id or 0,
    dye_mode = dye_mode,
    dye_part = dye_part or self._cur_dye_part or hair_dyeing_module.dye_part.global,
    color_cfg_id = color_cfg_id
  }
end

function hair_dyeing_module:_is_exploded_hair_result(rsp)
  if rsp ~= nil and rsp.IsExplodedHair == true then
    return true
  end
  return CsDyeingModuleUtil.IsFailHairEquipped() == true
end

function hair_dyeing_module:_get_rsp_gain_item(rsp)
  local inspiration_item = rsp and rsp.InspirationItem or nil
  if inspiration_item == nil then
    return 0, 0
  end
  return inspiration_item.ItemId or 0, inspiration_item.Count or 0
end

function hair_dyeing_module:_get_rsp_failure_fragment(rsp)
  local failure_fragment = rsp and rsp.FailureFragment or nil
  if failure_fragment == nil then
    return 0, 0
  end
  return failure_fragment.ItemId or 0, failure_fragment.Count or 0
end

function hair_dyeing_module:_get_rsp_rainbow_item(rsp)
  local rainbow_item = rsp and rsp.RainbowItem or nil
  if rainbow_item == nil then
    return 0, 0
  end
  return rainbow_item.ItemId or 0, rainbow_item.Count or 0
end

function hair_dyeing_module:_show_dye_item_reward(item_id, item_count)
  if item_id == nil or item_id <= 0 or item_count == nil or item_count <= 0 then
    return
  end
  self:_show_dye_item_rewards({
    {id = item_id, num = item_count}
  })
end

function hair_dyeing_module:_show_dye_item_rewards(items, after_close)
  if items == nil or #items <= 0 then
    if type(after_close) == "function" then
      after_close()
    end
    return
  end
  if type(after_close) == "function" then
    common_ui_module:show_reward_dialog_with_text_id(nil, nil, nil, items, after_close)
    return
  end
  common_ui_module:show_reward_dialog(nil, nil, items)
end

function hair_dyeing_module:_build_gradient_region_color_ids(rsp)
  local result = {}
  if rsp.RegionColorId ~= nil and rsp.RegionColorId > 0 then
    table.insert(result, rsp.RegionColorId)
  end
  return result
end

function hair_dyeing_module:request_exchange_hair_color(req_data, on_result)
  req_data = req_data or {}
  local color_cfg = req_data.color_cfg or self:get_color_cfg_by_color_id(req_data.color_id)
  local default_item_id, default_item_count = self:parse_exchange_cost(color_cfg)
  local color_cfg_id = req_data.color_cfg_id or color_cfg and color_cfg.color or 0
  local inspiration_item_id = req_data.inspiration_item_id or default_item_id or 0
  local inspiration_item_count = req_data.inspiration_item_count or default_item_count or 0
  local style_id = req_data.style_id or self:get_cur_style_id()
  local dye_part = req_data.dye_part or self.dye_part.global
  self._cur_style_id = style_id
  self._cur_dye_part = dye_part
  self._selected_color_id = color_cfg_id
  self._exchange_on_result = on_result
  local exchange_type = req_data.exchange_type
  if exchange_type == nil then
    local color_group_cfg = self:get_color_group_cfg(color_cfg)
    exchange_type = color_group_cfg and color_group_cfg.drawbydye or nil
  end
  if exchange_type == self.exchange_inspiration_type.rainbow then
    local page = self:_get_active_page()
    if page ~= nil and page.begin_dye_perform then
      local perform_cfg = self.rainbow_exchange_perform
      local exchange_tab_cfg = self:get_tab_cfg("exchange")
      local duration = CsAppearanceManagerUtil.GetTempPlayerATLDuration(perform_cfg.atl) or 0
      if duration <= 0 then
        duration = perform_cfg.min_duration
      end
      page:begin_dye_perform(perform_cfg.atl, duration, exchange_tab_cfg and exchange_tab_cfg.atl or "")
    end
  end
  local is_success, error_message = pcall(CsDyeingModuleUtil.RequestExchangeHairColor, style_id, inspiration_item_id, inspiration_item_count, color_cfg_id, req_data.color_id or 0, dye_part == self.dye_part.global)
  if not is_success then
    self._exchange_on_result = nil
    self:_cancel_page_dye_perform()
    Logger.LogError("[HairDyeing] RequestExchangeHairColor failed: " .. tostring(error_message))
  end
end

function hair_dyeing_module:request_fragment_exchange(count)
  count = math.floor(count or 0)
  if count <= 0 then
    return false
  end
  local config = self:get_fragment_exchange_config()
  if config == nil then
    return false
  end
  local max_count = math.min(self:get_material_num(config.cost_item_id), FRAGMENT_EXCHANGE_MAX_COUNT)
  if count > max_count then
    Logger.LogWarning("[HairDyeing] Invalid fragment exchange count: " .. tostring(count))
    return false
  end
  local is_success, result = pcall(CsDyeingModuleUtil.RequestHairDyeFragmentExchange, count)
  if not is_success then
    Logger.LogError("[HairDyeing] RequestHairDyeFragmentExchange failed: " .. tostring(result))
    return false
  end
  return result == true
end

function hair_dyeing_module:_handle_fragment_exchange_result(rsp)
  if rsp == nil or rsp.Retcode ~= 0 then
    return
  end
  local reward_item = rsp.RewardItem
  if reward_item ~= nil then
    self:_show_dye_item_reward(reward_item.ItemId or 0, reward_item.Count or 0)
  end
end

function hair_dyeing_module:report_page_open()
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.hair_dyeing_page_open, "HairDyeingPageOpen", {})
end

function hair_dyeing_module:report_flower_exchange_page_open()
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.hair_dyeing_flower_exchange_page_open, "HairDyeingFlowerExchangePageOpen", {})
end

function hair_dyeing_module:report_start_dye(is_started)
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.hair_dyeing_start, "HairDyeingStart", {
    result = is_started and 1 or 0
  })
end

function hair_dyeing_module:report_help_click()
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.hair_dyeing_help, "HairDyeingHelp", {})
end

function hair_dyeing_module:report_before_dye(before_dye)
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.hair_dyeing_before_dye, "HairDyeingBeforeDye", {before_dye = before_dye})
end

return hair_dyeing_module
