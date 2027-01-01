local M = G.Class("GalacticBazaarDanceSettlementPage", G.UIWindow)
local base = G.UIWindow
local item_v2_cls = item_module.item_v2_panel_cls_name
local COUNTDOWN_SEC = 10

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/GalacticBazaar/GalacticBazaarDanceSettlementPage"
  self.config.type = EUIType.Page
  self._countdown = 0
end

function M:on_create()
  base.on_create(self)
  self._reward_item_entries = {}
  self._reward_item_list_binder = nil
  self:_add_btn_listener()
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self._countdown = COUNTDOWN_SEC
  self:_refresh_countdown()
  self:refresh_view()
  galactic_bazaar_module:set_match_state_to_open_tool(false)
  galactic_bazaar_module:set_match_state(false)
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_before_close()
  base.on_before_close(self)
  local item_info_dlg = UIManagerInstance:is_show("UI/Item/ItemInfoDialog")
  if item_info_dlg then
    item_info_dlg:close_self()
  end
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_close, function()
    self:close_self()
  end)
end

function M:refresh_view()
  local info = galactic_bazaar_module.cur_player_settlement_info
  local music_info = CsSceneActivityModuleUtil.GetSettleMusic()
  local music_id = music_info.Item1
  local diffi = music_info.Item2
  local music = galactic_bazaar_module:get_dance_music_diffi_cfg(music_id, diffi)
  UIUtil.set_text(self._txt_music, music and music.name or "")
  UIUtil.set_text(self._txt_level, music and music.leveldesc or "")
  if not is_null(self._txt_support) then
    UIUtil.set_active(self._txt_support.transform.parent, false)
  end
  UIUtil.set_image(self._img_music, music and music.theme or "", self:get_load_proxy())
  local appraise = galactic_bazaar_module:get_dance_appraise_by_score(info.CurScore, music_id, diffi)
  UIUtil.set_text(self._txt_appraise, appraise)
  UIUtil.set_active(self._trans_new_record, info.CurScore > info.HighestScore)
  UIUtil.set_text(self._txt_score, info.CurScore)
  UIUtil.set_text(self._txt_best_score, info.HighestScore)
  UIUtil.set_text(self._txt_perfect, info.PerfectCnt)
  UIUtil.set_text(self._txt_good, info.GoodCnt)
  UIUtil.set_text(self._txt_bad, info.MissCnt)
  UIUtil.set_text(self._txt_combos, info.HighestComboCount)
  local max_combos = music and music.totalpoints or 0
  self._combos_all_state:SetState(max_combos <= info.HighestComboCount and 0 or 1)
  local rank_score = galactic_bazaar_module.rank
  if rank_score then
    UIUtil.set_text_by_id(self._txt_in_team_rank, "RhythmShow_Rank", rank_score.rank)
  end
  self._total_score = galactic_bazaar_module.total_score
  UIUtil.set_text(self._txt_team_score, self._total_score)
  local today = CsSceneActivityModuleUtil.BazzarTodayCoinGet()
  local coin_limit = 0
  local stage_cfg = ExcelDataUtil.get_value(typeof(BRhythmShowStageCfg), 2)
  if stage_cfg then
    coin_limit = stage_cfg.value
  end
  local left_coin = math.max(coin_limit - today, 0)
  UIUtil.set_text_by_id(self._txt_coin_limit, "Tabletop_Tutupai_End_JellyRemain", tostring(left_coin))
  self:_refresh_reward_items(info)
end

function M:_add_ui_listener()
  self:bind_close_btn(self._btn_close)
  self:bind_callback(self._btn_team_detail, pack(self, M._on_btn_team_detail_click))
end

function M:_on_btn_team_detail_click()
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self._countdown <= 0 then
    return
  end
  self._countdown = self._countdown - deltaTime
  if self._countdown <= 0 then
    self._countdown = 0
    self:_refresh_countdown()
    self:close_self()
  else
    self:_refresh_countdown()
  end
end

function M:_refresh_countdown()
  UIUtil.set_text_by_id(self._txt_countdown, "AUTO_CLOSE_UI_TEXT", math.ceil(self._countdown))
end

function M:_refresh_reward_items(info)
  local reward_count_by_cfg = {}
  local reward_items = {}
  
  local function _append_reward(item_id, item_count)
    item_id = tonumber(item_id) or 0
    item_count = tonumber(item_count) or 0
    if item_id <= 0 or item_count <= 0 then
      return
    end
    reward_count_by_cfg[item_id] = (reward_count_by_cfg[item_id] or 0) + item_count
  end
  
  _append_reward(200006, info.CoinCnt)
  local exceed_rewards = info.ExceedRewardInfoList
  if exceed_rewards ~= nil then
    local exceed_list = list_to_table(exceed_rewards)
    for _, exceed_reward in ipairs(exceed_list) do
      _append_reward(exceed_reward.ItemId, exceed_reward.ItemCount)
    end
  end
  local extra_rewards = info.ExtraRewards
  if extra_rewards ~= nil then
    local extra_list = list_to_table(extra_rewards)
    for _, extra_reward in ipairs(extra_list) do
      _append_reward(extra_reward.ItemId, extra_reward.ItemCount)
    end
  end
  for cfg_id, num in pairs(reward_count_by_cfg) do
    table.insert(reward_items, {cfg_id = cfg_id, num = num})
  end
  if not is_null(self._item_resultend) then
    UIUtil.set_active(self._item_resultend, 0 < #reward_items)
  end
  local binder = self:_get_reward_item_list_binder()
  if binder == nil then
    return
  end
  for i, reward_item in ipairs(reward_items) do
    local entry = self._reward_item_entries[i]
    if entry == nil then
      local obj = binder:AddItem(0)
      if not_null(obj) then
        local panel = self:add_panel(item_v2_cls, obj)
        entry = {obj = obj, panel = panel}
        self._reward_item_entries[i] = entry
      end
    end
    if entry and not_null(entry.obj) and entry.panel ~= nil then
      UIUtil.set_active(entry.obj, true)
      entry.panel:set_item_data(reward_item.cfg_id, reward_item.num, nil)
      entry.panel:bind_item_info_btn(reward_item.cfg_id)
    end
  end
  for i = #reward_items + 1, #self._reward_item_entries do
    local entry = self._reward_item_entries[i]
    if entry and not_null(entry.obj) then
      UIUtil.set_active(entry.obj, false)
    end
  end
end

function M:_get_reward_item_list_binder()
  if self._reward_item_list_binder ~= nil then
    return self._reward_item_list_binder
  end
  if self._layout_itemlist and self._layout_itemlist.AddItem ~= nil then
    self._reward_item_list_binder = self._layout_itemlist
    return self._reward_item_list_binder
  end
  return nil
end

return M
