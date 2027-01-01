theme_season_module = theme_season_module or {}
local MAIN_PAGE_CLS = "UI/ThemeSeason/ThemeSeasonMainPage"
local IMPRESSION_HALL_PAGE_CLS = "UI/ThemeSeason/ThemeSeasonNpcImpressionHallPage"
local PRELOAD_TIMEOUT_SEC = 8
local GIFT_CONFIRM_TEXT_ID = "ThemeSeason_UI_047"
local GIFT_DIALOG_TITLE_TEXT_ID = "ThemeSeason_UI_050"
local CONFIRM_TITLE_TEXT_ID = "ThemeSeason_UI_065"

function theme_season_module:is_theme_season_blocked()
  return CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseThemeSeason)
end

function theme_season_module:is_theme_season_entry_hidden()
  return self:is_theme_season_blocked() and CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchHideMode(EmergencySwitchType.EmergencySwitchCloseThemeSeason)
end

function theme_season_module:try_block_theme_season_with_tip()
  if not self:is_theme_season_blocked() then
    return false
  end
  CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
  return true
end

function theme_season_module:open_theme_season_main_page()
  if self:is_theme_season_entry_hidden() then
    return
  end
  if self:try_block_theme_season_with_tip() then
    return
  end
  local guid = UIManagerInstance:open(MAIN_PAGE_CLS)
  self._main_page_guid = guid
end

function theme_season_module:_ensure_season_active()
  if not self:is_season_active() then
    UIUtil.show_tips_by_text_id("ThemeSeason_UI_010")
    return false
  end
  return true
end

function theme_season_module:on_coin_item_add_click(coin_id)
  if not coin_id or coin_id <= 0 then
    return
  end
  common_ui_module:show_coin_lack_dialog(coin_id)
end

function theme_season_module:try_block_bp_shop_with_tip()
  if not CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseBpShop) and not CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseCurioShopBp) then
    return false
  end
  CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
  return true
end

function theme_season_module:open_bp_pay_page()
  if self:try_block_theme_season_with_tip() then
    return
  end
  if self:try_block_bp_shop_with_tip() then
    return
  end
  if not self:_ensure_season_active() then
    return
  end
  UIManagerInstance:open("UI/ThemeSeason/ThemeSeasonBPPayPage")
end

function theme_season_module:open_plot_page()
  if self:try_block_theme_season_with_tip() then
    return
  end
  if not self:_ensure_season_active() then
    return
  end
  UIManagerInstance:open("UI/ThemeSeason/ThemeSeasonPlotPage")
end

function theme_season_module:open_daily_page()
  if self:try_block_theme_season_with_tip() then
    return
  end
  if not self:_ensure_season_active() then
    return
  end
  UIManagerInstance:open("UI/ThemeSeason/ThemeSeasonDailyPage")
end

function theme_season_module:open_npc_impression_hall_page()
  if self:try_block_theme_season_with_tip() then
    return
  end
  if not self:_ensure_season_active() then
    return
  end
  if UIManagerInstance:is_singleton_window_busy(IMPRESSION_HALL_PAGE_CLS) then
    local hall_page = UIManagerInstance:get_window_by_class(IMPRESSION_HALL_PAGE_CLS)
    if hall_page ~= nil and hall_page.switch_to_npc_tab ~= nil then
      hall_page:switch_to_npc_tab()
    end
  end
  self:_open_impression_hall_with_preload(nil)
end

function theme_season_module:_open_impression_hall_with_preload(extra_data)
  if self._hall_open_input_locked then
    return
  end
  local npc_id = self:get_default_impression_hall_npc_id()
  local star_cfg = 0 < npc_id and companion_star_module:get_star_map_cfg_by_npc_id(npc_id) or nil
  if star_cfg == nil or 0 < CsNPCSphereLandManagerUtil.GetCurStarId() then
    UIManagerInstance:open(IMPRESSION_HALL_PAGE_CLS, extra_data)
    return
  end
  self:cancel_open_impression_hall()
  local seq = self._hall_open_seq
  InputManagerIns:lock_input(input_lock_from.Common)
  self._hall_open_input_locked = true
  UIManagerInstance:pre_open(IMPRESSION_HALL_PAGE_CLS, extra_data)
  companion_star_module:_init_screen_setting_obj(nil)
  
  local function open_page(start_star_load)
    if seq ~= self._hall_open_seq then
      return
    end
    self._hall_open_seq = self._hall_open_seq + 1
    InputManagerIns:unlock_input(input_lock_from.Common)
    self._hall_open_input_locked = false
    if start_star_load and CsNPCSphereLandManagerUtil.curMap ~= nil then
      CsNPCSphereLandManagerUtil.ShowStar(star_cfg.npcstarid)
    end
    UIManagerInstance:open(IMPRESSION_HALL_PAGE_CLS, extra_data)
  end
  
  CsCoroutineManagerUtil.Invoke(PRELOAD_TIMEOUT_SEC, function()
    if seq == self._hall_open_seq then
      Logger.LogWarning("[ThemeSeason] impression hall map preload timeout, open page directly")
    end
    open_page(false)
  end)
  CsNPCSphereLandManagerUtil.LoadMap(star_cfg.npcstarmapid, function()
    if seq ~= self._hall_open_seq then
      if CsNPCSphereLandManagerUtil.GetCurStarId() == 0 and UIManagerInstance:is_in_stack(IMPRESSION_HALL_PAGE_CLS) == nil and UIManagerInstance:is_in_stack("UI/CompanionStarDetail/StarBayPage") == nil then
        CsNPCSphereLandManagerUtil.UnloadAll()
      end
      return
    end
    open_page(true)
  end)
end

function theme_season_module:cancel_open_impression_hall()
  self._hall_open_seq = (self._hall_open_seq or 0) + 1
  if self._hall_open_input_locked then
    InputManagerIns:unlock_input(input_lock_from.Common)
    self._hall_open_input_locked = false
  end
end

function theme_season_module:open_season_codex_page()
  if self:try_block_theme_season_with_tip() then
    return false
  end
  local season_id = self:get_cur_season_id()
  if season_id == 0 then
    return false
  end
  UIManagerInstance:open("UI/Codex/SeasonCodex/SeasonCodexMainPage", {season_id = season_id})
  return true
end

function theme_season_module:open_graduation_dialog()
  if self:try_block_theme_season_with_tip() then
    return
  end
  if not self:_ensure_season_active() then
    return
  end
  self:_open_impression_hall_with_preload({tab = "graduation"})
end

function theme_season_module:open_bp_gift_dialog(gift_item_id)
  if self:try_block_theme_season_with_tip() then
    return false
  end
  if not self:_ensure_season_active() then
    return false
  end
  if gift_item_id == nil or gift_item_id <= 0 then
    return false
  end
  common_ui_module:open_gift_friend_select_dialog({
    title_key = GIFT_DIALOG_TITLE_TEXT_ID,
    gift_item_id = gift_item_id,
    gift_item_num = theme_season_module.GIFT_ITEM_NUM,
    confirm_title_key = CONFIRM_TITLE_TEXT_ID,
    build_confirm_text = function(target)
      return UIUtil.get_text_by_id(GIFT_CONFIRM_TEXT_ID, item_module:get_item_name_by_id(gift_item_id), target and target.name or "", self:get_gift_bp_unlock_name(gift_item_id))
    end,
    build_targets = function()
      return self:build_gift_target_list()
    end,
    validate = function()
      if not self:is_season_active() then
        UIUtil.show_tips_by_text_id("ThemeSeason_UI_007")
        return false
      end
      if self:is_season_closing(self.CONST_TYPE.FORBID_GIFT_BP_MINUTES) then
        local time_str = UIUtil.format_left_time(self:get_remaining_seconds())
        UIUtil.show_tips_by_text_id("ThemeSeason_UI_086", time_str)
        return false
      end
      return true
    end,
    on_info = function()
      common_ui_module:show_introduction_dialog(common_ui_module.introduction_dialog_type.bp_gift)
    end,
    on_sent = function()
      self:open_bp_gift_giving_page()
    end
  })
  return true
end

function theme_season_module:try_use_unlock_bp_item(item_data)
  if is_null(item_data) then
    return
  end
  if self:try_block_theme_season_with_tip() then
    return
  end
  local item_id = item_data.ConFigID
  local item_guid = item_data.GUID
  if self:try_block_unlock_bp_with_tip(item_id) then
    return
  end
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(self:get_unlock_bp_use_confirm_text(item_id), UIUtil.get_text_by_id("Common_Confirm"), UIUtil.get_text_by_id("Common_Cancel"), UIUtil.get_text_by_id(CONFIRM_TITLE_TEXT_ID))
  popup:set_callbacks(function()
    if self:try_block_theme_season_with_tip() then
      return
    end
    if self:try_block_unlock_bp_with_tip(item_id) then
      return
    end
    local cur_item = back_bag_module:get_item_by_guid(item_guid)
    if is_null(cur_item) then
      Logger.LogWarning(string.format("通用BP券%s在二确期间已不在背包中，取消本次使用", tostring(item_guid)))
      return
    end
    item_module:play_eate_req(cur_item)
  end)
  popup:show()
end

function theme_season_module:open_bp_gift_giving_page()
  if self:try_block_theme_season_with_tip() then
    return
  end
  UIManagerInstance:open("UI/ThemeSeason/ThemeSeasonBpGiftGivingPage")
end

function theme_season_module:open_bp_gift_receive_dialog(ctx)
  if self:try_block_theme_season_with_tip() then
    return
  end
  if ctx == nil or ctx.gift_id == nil or ctx.gift_id <= 0 then
    return
  end
  UIManagerInstance:open("UI/ThemeSeason/ThemeSeasonBpGiftReceiveDialog", ctx)
end

function theme_season_module:open_npc_goods_reward_dialog(reward_items, on_close)
  if reward_items == nil or #reward_items == 0 then
    if on_close then
      on_close()
    end
    return
  end
  UIManagerInstance:open("UI/ThemeSeason/NpcImpressionHallRewardDialog", {items = reward_items, on_close = on_close})
end

local BONUS_ARCHPOR_COUNT = 3

function theme_season_module:get_npc_bonus_archpor_ids(npc_id, reward_items)
  local archpor_id = CsCompanionStarModuleUtil.GetNpcArchporItemId(npc_id or 0)
  local ids = {}
  for _ = 1, BONUS_ARCHPOR_COUNT do
    ids[#ids + 1] = archpor_id
  end
  return ids
end

function theme_season_module:get_npc_bonus_perform_id(npc_id, reward_items, is_batch)
  if is_batch then
    return self:_get_multi_reward_perform_id()
  end
  local goods_cfg = self:_find_bonus_goods_cfg_by_reward(npc_id, reward_items)
  return goods_cfg and goods_cfg.rewardperformid or 0
end

function theme_season_module:_get_multi_reward_perform_id()
  local param = self:get_const_param(self.CONST_TYPE.MULTI_REWARD_PERFORM_ID)
  return math.tointeger(tonumber(param)) or 0
end

function theme_season_module:_find_bonus_goods_cfg_by_reward(npc_id, reward_items)
  if reward_items == nil or npc_id == nil or npc_id <= 0 then
    return nil
  end
  local rows = self:_get_npc_goods_cfg_index()[npc_id]
  if rows == nil then
    return nil
  end
  for i = 1, #reward_items do
    local entry = reward_items[i]
    if entry.bonus == true and 0 < (entry.id or 0) then
      for j = 1, #rows do
        local cfg = rows[j]
        if cfg.bonus == true and cfg.itemid == entry.id then
          return cfg
        end
      end
    end
  end
  return nil
end

function theme_season_module:_save_bonus_reward_snapshot(npc_id, reward_items)
  local item_ids = CS.System.Collections.Generic.List(CS.System.UInt32)()
  if reward_items ~= nil then
    for i = 1, #reward_items do
      local entry = reward_items[i]
      if entry.bonus == true and 0 < (entry.id or 0) then
        item_ids:Add(entry.id)
      end
    end
  end
  CsThemeSeasonModuleUtil.SetBonusRewardSnapshot(npc_id, item_ids)
end

function theme_season_module:start_npc_bonus_perform(npc_id, reward_items, is_batch, on_finish)
  local stage = self:get_active_exchange_stage()
  if stage == nil then
    return false
  end
  if stage.get_npc_id and stage:get_npc_id() ~= npc_id then
    Logger.LogWarning("[ThemeSeason] bonus perform stage npc mismatch, stage: " .. tostring(stage:get_npc_id()) .. " npc: " .. tostring(npc_id))
    return false
  end
  if self._bonus_perform_flow and not self._bonus_perform_flow:is_finished() then
    return false
  end
  self:_save_bonus_reward_snapshot(npc_id, reward_items)
  local flow_cls = require("UI/ThemeSeason/Stage/NpcBonusPerformFlow")
  local flow = G.New(flow_cls, {
    stage = stage,
    reward_items = reward_items,
    archpor_ids = self:get_npc_bonus_archpor_ids(npc_id, reward_items),
    performance_id = self:get_npc_bonus_perform_id(npc_id, reward_items, is_batch),
    prev_mode = theme_season_module.EXCHANGE_STAGE_MODE.PREVIEW,
    on_finish = function()
      self._bonus_perform_flow = nil
      CsThemeSeasonModuleUtil.ClearBonusRewardSnapshot()
      if on_finish then
        on_finish()
      end
    end
  })
  self._bonus_perform_flow = flow
  flow:start()
  return true
end

function theme_season_module:is_npc_bonus_performing()
  return self._bonus_perform_flow ~= nil and not self._bonus_perform_flow:is_finished()
end

function theme_season_module:abort_npc_bonus_perform()
  if self._bonus_perform_flow then
    self._bonus_perform_flow:abort()
    self._bonus_perform_flow = nil
  end
end

function theme_season_module:debug_start_npc_bonus_perform(item_id, is_batch)
  local stage = self:get_active_exchange_stage()
  if stage == nil then
    return false, "没有就位的兑换舞台，先打开印象馆页或星湾兑换页签"
  end
  local npc_id = stage.get_npc_id and stage:get_npc_id() or 0
  local reward_items
  if item_id and 0 < item_id then
    reward_items = {
      {
        id = item_id,
        num = 1,
        bonus = true
      }
    }
  else
    local goods_cfg = self:get_npc_bonus_goods_cfg(npc_id)
    if goods_cfg == nil then
      return false, "当前 NPC 没有配 bonus 商品，请在参数里指定物品 id"
    end
    reward_items = {
      {
        id = goods_cfg.itemid,
        num = goods_cfg.itemcount or 1,
        bonus = true
      }
    }
  end
  if not self:start_npc_bonus_perform(npc_id, reward_items, is_batch, nil) then
    return false, "演出未启动：星球未就位，或已有演出在播"
  end
  return true, ""
end

function theme_season_module:get_npc_bonus_goods_cfg(npc_id)
  if npc_id == nil or npc_id <= 0 then
    return nil
  end
  local rows = self:_get_npc_goods_cfg_index()[npc_id]
  if rows == nil then
    return nil
  end
  for i = 1, #rows do
    local cfg = rows[i]
    if cfg.bonus == true and 0 < (cfg.itemid or 0) then
      return cfg
    end
  end
  return nil
end

function theme_season_module:open_bp_purchase_success_dialog(product_id)
  if product_id == nil or product_id <= 0 then
    return
  end
  local info = self:get_bp_purchase_info(product_id)
  if info.coupon_only and 0 < info.gift_item_id then
    common_ui_module:show_reward_dialog(nil, nil, {
      {
        id = info.gift_item_id,
        num = info.gift_item_count
      }
    })
    return
  end
  local page = (info.is_double or info.is_luxury) and "UI/ThemeSeason/ThemeSeasonBpRewardPage" or "UI/ThemeSeason/ThemeSeasonBpRewardPage2"
  UIManagerInstance:open(page, {info = info})
end

function theme_season_module:open_chapter_detail_page(chapters, selected_index)
  if self:try_block_theme_season_with_tip() then
    return
  end
  UIManagerInstance:open("UI/ThemeSeason/ThemeSeasonChapterDetailPage", {chapters = chapters, selected_index = selected_index})
end

function theme_season_module:open_current_chapter_detail()
  if self:try_block_theme_season_with_tip() then
    return
  end
  if not self:_ensure_season_active() then
    return
  end
  if not self:is_story_unlocked() then
    self:open_plot_page()
    return
  end
  local acts = self:build_story_acts_data()
  if acts == nil or #acts == 0 then
    self:open_plot_page()
    return
  end
  local target_chapters, target_index = nil, 0
  local fallback_chapters, fallback_index = nil, 0
  for _, act in ipairs(acts) do
    local chapters = act.chapters or {}
    for i = 1, #chapters do
      local cfg = self:get_theme_season_story_task_cfg_by_id(chapters[i].id)
      if cfg then
        if self:is_chapter_in_progress(cfg) then
          target_chapters, target_index = chapters, i
          break
        elseif cfg.endtask and 0 < cfg.endtask and task_module:task_is_finish(cfg.endtask) then
          fallback_chapters, fallback_index = chapters, i
        end
      end
    end
    if 0 < target_index then
      break
    end
  end
  if target_index <= 0 then
    target_chapters = fallback_chapters or acts[1].chapters
    target_index = 0 < fallback_index and fallback_index or 1
  end
  if target_chapters and 0 < #target_chapters then
    self:open_chapter_detail_page(target_chapters, target_index)
  else
    self:open_plot_page()
  end
end

function theme_season_module:goto_season_task_in_memo(story_task_id)
  if self:try_block_theme_season_with_tip() then
    return
  end
  self:_open_season_memo_at_task(self:get_season_memo_task_id(story_task_id))
end

function theme_season_module:goto_season_task_in_memo_by_task_id(task_id)
  if self:try_block_theme_season_with_tip() then
    return
  end
  self:_open_season_memo_at_task(self:is_task_in_season_memo(task_id) and task_id or 0)
end

function theme_season_module:_open_season_memo_at_task(task_id)
  self:close_all_season_pages()
  if 0 < task_id then
    memo_module:open_memo_page(false, memo_module.tab_type.task, self:_get_season_memo_category_id(), task_id)
  else
    memo_module:open_memo_page(false)
  end
end

function theme_season_module:format_unlock_remaining_time(remain_seconds)
  return UIUtil.get_text_by_id("ThemeSeason_UI_036", UIUtil.format_left_time(remain_seconds))
end

function theme_season_module:format_season_remaining_time(remain_seconds)
  return UIUtil.get_text_by_id("ThemeSeason_UI_014", UIUtil.format_left_time(remain_seconds))
end

theme_season_module._season_end_popup_pending = false
local SEASON_PAGE_CLASSES = {
  "UI/ThemeSeason/ThemeSeasonBPPayPage",
  "UI/ThemeSeason/ThemeSeasonPlotPage",
  "UI/ThemeSeason/ThemeSeasonDailyPage",
  "UI/ThemeSeason/ThemeSeasonChapterDetailPage",
  "UI/ThemeSeason/ThemeSeasonNpcImpressionHallPage"
}

function theme_season_module:_get_opened_main_page()
  if self._main_page_guid == nil then
    return nil
  end
  return UIManagerInstance:get_windows_by_guid(self._main_page_guid)
end

function theme_season_module:_has_showing_season_page()
  local main_page = self:_get_opened_main_page()
  if main_page and main_page.is_active then
    return true
  end
  for _, class_path in ipairs(SEASON_PAGE_CLASSES) do
    local page = UIManagerInstance:get_window_by_class(class_path)
    if page and page.is_active then
      return true
    end
  end
  return false
end

function theme_season_module:close_all_season_pages()
  if self._main_page_guid then
    UIManagerInstance:close(self._main_page_guid)
    self._main_page_guid = nil
  end
  for _, class_path in ipairs(SEASON_PAGE_CLASSES) do
    local page = UIManagerInstance:get_window_by_class(class_path)
    if page then
      page:close_self()
    end
  end
end

function theme_season_module:mark_season_end_popup_pending()
  self._season_end_popup_pending = true
  self:try_show_season_expired_popup()
end

function theme_season_module:clear_season_end_popup_pending()
  self._season_end_popup_pending = false
end

function theme_season_module:try_show_season_expired_popup()
  if not self._season_end_popup_pending then
    return false
  end
  if not self:_has_showing_season_page() then
    return false
  end
  self._season_end_popup_pending = false
  local popup = UIUtil.get_confirm_popup()
  popup:set_style(ConfirmPopupStyle.ForcedPopup)
  popup:set_texts(UIUtil.get_text_by_id("ThemeSeason_UI_011"), UIUtil.get_text_by_id("Common_Yes"), nil, nil)
  popup:set_callbacks(function()
    self:close_all_season_pages()
  end)
  popup:show()
  return true
end

function theme_season_module:try_show_memo_expired_task_dialog(on_confirm)
  if not self:has_pending_expired_dialog() then
    return false
  end
  local expired_ids = self:get_expired_season_task_ids()
  if expired_ids == nil or #expired_ids <= 0 then
    return false
  end
  local task_names = {}
  for _, task_id in ipairs(expired_ids) do
    local step_cfg = task_module:get_task_step_cfg_by_id(task_id)
    if step_cfg and step_cfg.isshowintaskwindow then
      if step_cfg.name_l10n then
        table.insert(task_names, step_cfg.name_l10n:ToString())
      else
        table.insert(task_names, tostring(task_id))
      end
    end
  end
  if #task_names <= 0 then
    self:on_expired_dialog_shown()
    return false
  end
  UIManagerInstance:open("UI/ThemeSeason/BattlePassSeasonEndDialog", {
    task_names = task_names,
    on_confirm = function()
      self:on_expired_dialog_shown()
      if on_confirm then
        on_confirm()
      end
    end
  })
  return true
end

function theme_season_module:report_page_reach(page_id)
  if page_id == nil or page_id <= 0 then
    return
  end
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.theme_season_page_reach, "theme_season_page_reach", {page_id = page_id})
end

return theme_season_module
