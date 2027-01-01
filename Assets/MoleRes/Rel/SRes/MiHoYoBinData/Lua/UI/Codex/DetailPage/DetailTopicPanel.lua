local M = G.Class("DetailTopicPanel", "UI/Codex/DetailPage/DetailInfoPanelBase")
local base = G.DetailInfoPanelBase
local medal_item_class = "UI/Codex/DetailPage/Component/DetailTopicRewardItem"
local topic_item_class = "UI/Codex/DetailPage/Component/DetailTopicItem"

function M:init()
  base.init(self)
  self.data = nil
  self.topic_data = nil
  self._medal_statics = nil
  self._medal_data_list = {}
  self._topic_data_list = {}
  self._topic_describe_list = {}
  self._done_non_mandatory_topics = 0
  self._done_mandatory_topics = 0
  self._medal_iter = 0
  self._topic_iter = 0
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self:_add_layout_config()
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_ui_listener()
end

function M:_add_layout_config()
  table.insert(self._layout_config, {
    type = codex_module.detail_item_type.topic_quest,
    data_extractor = M._topic_data_extractor
  })
  table.insert(self._layout_config, {
    type = codex_module.detail_item_type.topic_quest,
    data_extractor = M._topic_data_extractor
  })
  table.insert(self._layout_config, {
    type = codex_module.detail_item_type.topic_quest,
    data_extractor = M._topic_data_extractor
  })
  table.insert(self._layout_config, {
    type = codex_module.detail_item_type.title,
    data_extractor = M._title_data_extractor
  })
  table.insert(self._layout_config, {
    type = codex_module.detail_item_type.topic_reward,
    data_extractor = M._medal_data_extractor
  })
  table.insert(self._layout_config, {
    type = codex_module.detail_item_type.topic_reward,
    data_extractor = M._medal_data_extractor
  })
  table.insert(self._layout_config, {
    type = codex_module.detail_item_type.topic_reward,
    data_extractor = M._medal_data_extractor
  })
end

function M:_title_data_extractor(item_data)
  return true, UIUtil.get_text_by_id("Codex_TopicReward")
end

function M:_topic_obj_generator()
  local obj = UIUtil.load_prefab_set_parent(self._trans_quest, self._trans_quest_list)
  return not_null(obj), obj.transform
end

function M:_topic_data_extractor(item_data)
  self._topic_iter = self._topic_iter + 1
  if not self._topic_data_list or #self._topic_data_list == 0 or self._topic_iter > #self._topic_data_list then
    return false, nil
  end
  local topic_data = self._topic_data_list[self._topic_iter]
  local ui_topic_data = {
    topic_data = topic_data,
    index = self._topic_iter,
    topic_describe = self._topic_describe_list[self._topic_iter]
  }
  return true, ui_topic_data
end

function M:_medal_obj_generator()
  local obj = UIUtil.load_prefab_set_parent(self._trans_tag_reward, self._trans_tips_base)
  return not_null(obj), obj.transform
end

function M:_medal_data_extractor(item_data)
  self._medal_iter = self._medal_iter + 1
  if not self._medal_data_list or #self._medal_data_list == 0 or self._medal_iter > #self._medal_data_list then
    return false, nil
  end
  local index = self._medal_iter
  local medal_data = self._medal_data_list[index]
  local task_rank_cfg = codex_module:get_task_rank_cfg_by_medal_level(index, index == #self._medal_data_list)
  local ui_medal_data = {
    cfg = task_rank_cfg,
    data_id = self.data.IdCfg.id,
    medal_data = medal_data,
    on_reward_taken = function()
      self:_on_reward_taken(medal_data)
    end,
    state = self:_get_medal_state(index),
    texts = {
      title = task_rank_cfg.name
    }
  }
  if index == #self._medal_data_list then
    ui_medal_data.texts.num = self._done_non_mandatory_topics
    ui_medal_data.texts.num_max = medal_data.NeedTopicNum - medal_data.NeedMandatoryNum
    ui_medal_data.texts.num_required = self._done_mandatory_topics
    ui_medal_data.texts.num_required_max = medal_data.NeedMandatoryNum
  else
    ui_medal_data.texts.num = self._done_mandatory_topics + self._done_non_mandatory_topics
    ui_medal_data.texts.num_max = medal_data.NeedTopicNum
  end
  return true, ui_medal_data
end

function M:refresh(data)
  base.refresh(self, data)
  if is_null(data) then
    return
  end
  self:_init_topic_data(data)
  self._topic_iter = 0
  self._medal_iter = 0
  self:refresh_components()
end

function M:show()
  base.show(self)
  self.is_real_showing = true
end

function M:hide()
  base.hide(self)
  self.is_real_showing = false
end

function M:is_showing()
  return self.is_real_showing
end

function M:_init_topic_data(data)
  self.data = data
  self._topic_describe_list = {
    [1] = self.data.CodexCfg.subjectdescribe1,
    [2] = self.data.CodexCfg.subjectdescribe2,
    [3] = self.data.CodexCfg.subjectdescribe3
  }
  if is_null(data.ServerData.Topic) then
    return
  end
  local medal_list = list_to_table(data.ServerData.Topic.MedalList)
  table.sort(medal_list, function(a, b)
    return a.Level < b.Level
  end)
  self._medal_data_list = medal_list
  self._topic_data_list = list_to_table(data.ServerData.Topic.TrackerList)
  self.topic_data = data.ServerData.Topic
  self._done_non_mandatory_topics = codex_module:get_accomplished_topic_count_by_data(data.ServerData, false)
  self._done_mandatory_topics = codex_module:get_accomplished_topic_count_by_data(data.ServerData, true)
  self._medal_statics = codex_module:get_medal_statics_by_id(self.data.IdCfg.id)
end

function M:_get_medal_state(index)
  local medal_data = self._medal_data_list[index]
  if medal_data.IsRewardsTaken then
    return 2
  end
  if self._medal_statics[index] == 1 then
    return 1
  end
  return 0
end

function M:check_components()
  for i = 1, #self._layout_config do
    local component = self._components[i]
    if component == nil then
      self:_create_one_component(i)
    end
    component = self._components[i]
    if component then
      component:check_parent_and_sort(self._trans_unlock)
    end
  end
end

function M:_on_reward_taken(medal_data)
  self.holder:refresh_topic_tog_red_point()
end

return M
