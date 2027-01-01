gacha_module = gacha_module or {}

function gacha_module:is_gacha_blocked()
  return CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseGacha)
end

function gacha_module:is_gacha_entry_hidden()
  return self:is_gacha_blocked() and CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchHideMode(EmergencySwitchType.EmergencySwitchCloseGacha)
end

function gacha_module:try_block_gacha_with_tip()
  if self:is_in_draw_show() or self:is_request_draw() then
    return false
  end
  if not self:is_gacha_blocked() then
    return false
  end
  CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
  return true
end

function gacha_module:open_main_page(gacha_id)
  if self:is_gacha_entry_hidden() then
    return false
  end
  if self:try_block_gacha_with_tip() then
    return false
  end
  self:set_cur_gacha_id(gacha_id)
  UIManagerInstance:open(GachaConst.page_path.main, {is_request_all_data = true})
  return true
end

function gacha_module:open_exchange_page(exchange_index)
  if self:try_block_gacha_with_tip() then
    return
  end
  self:set_cur_exchange_index(exchange_index)
  UIManagerInstance:open(GachaConst.page_path.exchange)
end

function gacha_module:open_cloth_pool_show_page(cloth_pool_index)
  if self:try_block_gacha_with_tip() then
    return
  end
  self:set_cur_cloth_pool_index(cloth_pool_index)
  UIManagerInstance:open(GachaConst.page_path.cloth_pool_show)
end

function gacha_module:open_process_t1_page(is_cloth)
  local page_path = is_cloth and GachaConst.page_path.process_cloth_t1 or GachaConst.page_path.process_furniture_t1
  UIManagerInstance:open(page_path)
end

function gacha_module:open_rule_history_dialog(tab_index)
  if self:try_block_gacha_with_tip() then
    return
  end
  UIManagerInstance:open(GachaConst.page_path.description, {
    tab = tab_index or GachaConst.rule_tab.inventory
  })
end

function gacha_module:open_performance_controller_page(extra_data)
  local win = UIManagerInstance:get_window_by_class(GachaConst.page_path.performance_controller)
  if win ~= nil and win.is_active then
    win:set_extra_data(extra_data)
    win:refresh_info()
  else
    UIManagerInstance:open(GachaConst.page_path.performance_controller, extra_data)
  end
end

function gacha_module:close_performance_controller_page()
  local win = UIManagerInstance:get_window_by_class(GachaConst.page_path.performance_controller)
  if win ~= nil and win.is_active then
    win:close_self()
  end
end

function gacha_module:open_draw_show_t1()
  UIManagerInstance:open(GachaConst.page_path.draw_show_t1)
end

function gacha_module:open_accum_reward_dialog(gacha_id)
  if self:try_block_gacha_with_tip() then
    return
  end
  self:set_cur_gacha_id(gacha_id)
  UIManagerInstance:open(GachaConst.page_path.accum_reward, {gacha_id = gacha_id})
end

function gacha_module:open_all_collect_banner(gacha_id)
  if self:try_block_gacha_with_tip() then
    return
  end
  UIManagerInstance:open(GachaConst.page_path.all_collect_banner, {gacha_id = gacha_id})
end

function gacha_module:show_draw_transition_cover()
  UIManagerInstance:open(GachaConst.page_path.draw_transition_cover)
end

function gacha_module:show_draw_transition_cover_background()
  local cover = UIManagerInstance:get_window_by_class(GachaConst.page_path.draw_transition_cover)
  if cover ~= nil then
    if cover.is_active then
      cover:show_background()
    else
      cover:set_show_background_flag(true)
    end
  end
end

function gacha_module:hide_draw_transition_cover()
  local cover = UIManagerInstance:get_window_by_class(GachaConst.page_path.draw_transition_cover)
  if cover ~= nil and cover.is_active then
    cover:close_self()
  end
end

return gacha_module
