local M = G.Class("BlueprintAssessPage", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Blueprint/BlueprintAssessPage"
  self.config.type = EUIType.Page
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self:refresh_view()
end

function M:on_disable()
  base.on_disable(self)
  local is_new_record = self._extra_data.Rewards and self._extra_data.Rewards.RewardItemList and self._extra_data.Rewards.RewardItemList.Length > 0
  if is_new_record then
    self:_show_reward_dialog(self._extra_data)
  end
  self._extra_data = nil
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:refresh_view()
  local data = self:get_extra_data()
  self._bp_guid = data.BpGuid
  self._score = data.Score
  self._star_level = data.StarLevel
  local success, blueprint_data = CsBlueprintModuleUtil.SceneBlueprintMap:TryGetValue(self._bp_guid)
  if not success or not blueprint_data then
    return
  end
  local config_id = blueprint_data.BasicData.ConfigId
  local level = blueprint_data.BasicData.Level
  local blueprint_cfg = ExcelDataUtil.get_value(typeof(BBlueprintCfg), config_id)
  local item_id = blueprint_cfg and blueprint_cfg.itemid
  local item_cfg = ExcelDataUtil.get_value(typeof(BItemCfg), item_id)
  local score_cfg = ExcelDataUtil.get_value(typeof(BScoreBlueprintCfg), config_id, level)
  self._blueprint_cfg = blueprint_cfg
  self._item_cfg = item_cfg
  if not blueprint_cfg or not item_cfg then
    return
  end
  UIUtil.set_text(self._txt_name, item_cfg.name)
  local tip_text = self:_get_tip_text()
  UIUtil.set_active(self._trans_tip, tip_text ~= nil)
  if tip_text then
    UIUtil.set_text_by_id(self._txt_tip, tip_text)
  end
  local comment_id_list = lua_str_split(score_cfg.npccomment, ";", true)
  local showcase_npc_id_list = list_to_table(CsBlueprintModuleUtil.ShowcaseNpcCache)
  local index = math.random(1, #showcase_npc_id_list)
  local npc_id = showcase_npc_id_list[index]
  local npc_cfg = npc_module:get_npc_cfg(npc_id)
  local comment_cfg
  for _, comment_id in ipairs(comment_id_list) do
    local cfg = ExcelDataUtil.get_value(typeof(BNpcCommentCfg), comment_id)
    if cfg and cfg.npcid == npc_id then
      comment_cfg = cfg
      break
    end
  end
  UIUtil.set_active(self._trans_npc_talk, npc_cfg ~= nil and comment_cfg ~= nil)
  if npc_cfg then
    UIUtil.set_image(self._img_npc_icon, npc_cfg.iconnamesmall, self:get_load_proxy())
  end
  local comment_text
  if self._extra_data.StarLevel == 1 then
    comment_text = comment_cfg and comment_cfg.onestarcomment
    UIUtil.set_text_by_id(self._txt_grade, "Blueprint_Result_OneStar")
  elseif self._extra_data.StarLevel == 2 then
    comment_text = comment_cfg and comment_cfg.twostarcomment
    UIUtil.set_text_by_id(self._txt_grade, "Blueprint_Result_TwoStar")
  elseif self._extra_data.StarLevel == 3 then
    comment_text = comment_cfg and comment_cfg.threestarcomment
    UIUtil.set_text_by_id(self._txt_grade, "Blueprint_Result_ThreeStar")
  end
  if comment_text then
    UIUtil.set_text_by_id(self._txt_npc_talk, comment_text)
  end
  local is_new_record = self._extra_data.Rewards and self._extra_data.Rewards.RewardItemList and self._extra_data.Rewards.RewardItemList.Length > 0
  UIUtil.set_active(self._obj_new_record, is_new_record)
  local star_num = data.StarLevel
  self._state_star:SetState(star_num)
end

function M:_show_reward_dialog(data)
  local items = {}
  local reward_list = list_to_table(data.Rewards.RewardItemList) or {}
  for _, reward_data in ipairs(reward_list) do
    table.insert(items, {
      id = reward_data.ItemConfigId,
      num = reward_data.Count
    })
  end
  if #items <= 0 then
    return
  end
  local item_cfg = self._item_cfg
  common_ui_module:show_reward_dialog(item_cfg and item_cfg.name, item_cfg and item_cfg.icon, items)
end

function M:_get_tip_text()
  local success, blueprint_data = CsBlueprintModuleUtil.SceneBlueprintMap:TryGetValue(self._bp_guid)
  if not success or not blueprint_data then
    return
  end
  if self._extra_data.StarLevel == 3 then
    return
  end
  local condition_guids = list_to_table(blueprint_data.conditionGUIDs)
  local total_count = 0
  for index, guid in ipairs(condition_guids) do
    local condition_data = CsConditionModuleUtil.GetConditionByGuid(guid)
    if condition_data then
      total_count = total_count + condition_data.GoalCount or 0
    end
  end
  if total_count == 0 then
    return ExcelDataUtil.get_value(typeof(BBlueprintRangeCfg), 10).paramslist
  end
  if self._extra_data.TagEntityCount / total_count < tonumber(ExcelDataUtil.get_value(typeof(BBlueprintRangeCfg), 4).paramslist) then
    return ExcelDataUtil.get_value(typeof(BBlueprintRangeCfg), 7).paramslist
  elseif self._extra_data.Rank2EntityCount / total_count < tonumber(ExcelDataUtil.get_value(typeof(BBlueprintRangeCfg), 5).paramslist) then
    return ExcelDataUtil.get_value(typeof(BBlueprintRangeCfg), 8).paramslist
  elseif self._extra_data.Rank3EntityCount / total_count < tonumber(ExcelDataUtil.get_value(typeof(BBlueprintRangeCfg), 6).paramslist) then
    return ExcelDataUtil.get_value(typeof(BBlueprintRangeCfg), 9).paramslist
  end
  return ExcelDataUtil.get_value(typeof(BBlueprintRangeCfg), 10).paramslist
end

function M:_add_ui_listener()
  self:bind_close_btn(self._btn_close)
end

return M
