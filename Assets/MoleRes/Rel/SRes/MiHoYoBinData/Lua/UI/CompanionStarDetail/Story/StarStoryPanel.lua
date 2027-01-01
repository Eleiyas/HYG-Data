local M = G.Class("StarStoryPanel", G.StarPanelBase)
local base = G.StarPanelBase
local title_tog_cls = "UI/CompanionStarDetail/Story/StarStoryTitleTogItem"
local content_item_cls = "UI/CompanionStarDetail/Story/StarStoryContentItem"
local StoryContentType = {
  text = 1,
  image = 2,
  both = 3
}
local state = {unlocked = 0, locked = 1}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/CompanionStar/StarBay/StarBayStoryPanel"
  self.config.input_penetrate = false
  self._title_togs = {}
  self._all_content_txt = {}
  self._all_content_img = {}
  self._all_content_vertical_img = {}
  self._all_content_img_txt = {}
  self._all_content_txt_img = {}
end

function M:on_create()
  base.on_create(self)
  self._reward_item = item_module:init_item_cls(UIUtil.find_rect_trans(self._obj_reward_item, "content"), item_module.quality_ui_type.def)
  self._locked_reward_item = item_module:init_item_cls(UIUtil.find_rect_trans(self._obj_locked_reward_item, "content"), item_module.quality_ui_type.def)
  self:bind_callback(self._btn_get_reward, function()
    if companion_star_module:try_block_stellar_bay_with_tip() then
      return
    end
    if not CsGameplayUtilitiesWorldUtil.IsSelfWorld() then
      UIUtil.show_tips_by_text_id("NpcStar_Online_ProhibitedReceive")
      return
    end
    CsNpcGrowthModuleUtil.RequestStoryReward(self.npc_id, self.cur_story.story_order, function(rsp)
      if rsp and rsp.Retcode == 0 then
        local is_got_reward = CsNpcGrowthModuleUtil.IsStoryRewardGot(self.npc_id, self.cur_story.story_order)
        UIUtil.set_active(self._obj_got_reward_tip, is_got_reward)
        UIUtil.set_active(self._btn_get_reward, not is_got_reward)
        UIUtil.set_active(self._obj_reward_item, not is_got_reward)
        self._scroller_redpoint:SetRedPointVisible(not is_got_reward)
        self.holder:refresh_info_red_point()
        self.holder:refresh_handicon_red_point()
        self:_refresh_tog_red_point()
      end
    end)
  end)
  self:bind_callback(self._btn_back, function()
    self.holder:play_animation("anim_starbaypage_in")
    self.holder:show_panel(companion_star_module.panel_type.info_panel)
  end)
  UIUtil.set_active(self._obj_story_tag, false)
end

function M:on_enable()
  base.on_enable(self)
end

function M:show()
  base.show(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
end

function M:unregister_events()
  base.unregister_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_back)
end

function M:play_exit(callback)
  callback()
end

function M:set_camera()
  companion_star_module:change_camera_state(companion_star_module.camera_state.NpcLike)
end

function M:refresh()
  if self.holder.cur_star_data then
    local star_data = self.holder.cur_star_data
    self.npc_id = star_data.npcid
    self.all_story = companion_star_module:get_npc_story(self.npc_id)
    local favour_lv = CsNpcGrowthModuleUtil.GetNpcFavourLv(self.npc_id)
    for i = 1, #self._title_togs do
      self._title_togs[i]:set_active(false)
    end
    self._cur_select_story_index = -1
    if self.all_story == nil or #self.all_story == 0 then
      self:_refresh_select()
      return
    end
    self._cur_select_story_index = 1
    for i, story in ipairs(self.all_story) do
      if i > #self._title_togs then
        local obj = UIUtil.load_prefab_set_parent(self._obj_story_tag, self._trans_all_tag)
        local item = self:add_panel(title_tog_cls, obj)
        table.insert(self._title_togs, item)
      end
      local item = self._title_togs[i]
      item:set_active(true)
      item:refresh(story, self._cur_select_story_index == i, i, favour_lv >= story.favor_lv, self.npc_id)
    end
    for i = 1, #self.all_story do
      self._title_togs[i]:set_select(i == self._cur_select_story_index)
    end
    self:_refresh_select()
  end
end

function M:_refresh_select()
  if self._cur_select_story_index == -1 then
    UIUtil.set_active(self._trans_content, false)
    return
  end
  UIUtil.set_active(self._trans_content, true)
  UIUtil.set_active(self._obj_content_detail, false)
  self.cur_story = self.all_story[self._cur_select_story_index]
  local favour_lv = CsNpcGrowthModuleUtil.GetNpcFavourLv(self.npc_id)
  if favour_lv >= self.cur_story.favor_lv then
    self._content_story_state:SetState(state.unlocked)
    UIUtil.set_text(self._txt_title, self.cur_story.title_cfg.storytitle)
    local count_txt = 0
    local count_img = 0
    local count_vertical_img = 0
    local count_img_txt = 0
    local count_txt_img = 0
    for i, data in ipairs(self.cur_story.list) do
      local cfg = data
      if string.is_valid(cfg.text) and string.is_valid(cfg.image) then
        local go_instance
        if cfg.isimageleft ~= 1 then
          if i > #self._all_content_txt_img then
            local obj = UIUtil.load_prefab_set_parent(self._txt_pic_group, self._trans_story_content)
            local item = self:add_panel(content_item_cls, obj)
            item:set_type(StoryContentType.both)
            table.insert(self._all_content_txt_img, item)
          end
          count_txt_img = count_txt_img + 1
          go_instance = self._all_content_txt_img[count_txt_img]
        else
          if i > #self._all_content_img_txt then
            local obj = UIUtil.load_prefab_set_parent(self._pic_txt_group, self._trans_story_content)
            local item = self:add_panel(content_item_cls, obj)
            item:set_type(StoryContentType.both)
            table.insert(self._all_content_img_txt, item)
          end
          count_img_txt = count_img_txt + 1
          go_instance = self._all_content_img_txt[count_img_txt]
        end
        go_instance:set_active(true)
        go_instance:refresh_pic_and_content(cfg.image, cfg.text)
      elseif string.is_valid(cfg.text) then
        if i > #self._all_content_txt then
          local obj = UIUtil.load_prefab_set_parent(self._obj_content_detail, self._trans_story_content)
          local item = self:add_panel(content_item_cls, obj)
          item:set_type(StoryContentType.text)
          table.insert(self._all_content_txt, item)
        end
        count_txt = count_txt + 1
        local item = self._all_content_txt[count_txt]
        item:set_active(true)
        item:refresh(cfg.text)
      elseif string.is_valid(cfg.image) then
        if cfg.isvertical == 1 then
          if i > #self._all_content_vertical_img then
            local obj = UIUtil.load_prefab_set_parent(self._obj_content_vertical_pic, self._trans_story_content)
            local item = self:add_panel(content_item_cls, obj)
            item:set_type(StoryContentType.image)
            table.insert(self._all_content_vertical_img, item)
          end
          count_vertical_img = count_vertical_img + 1
          local item = self._all_content_vertical_img[count_vertical_img]
          item:set_active(true)
          item:refresh(cfg.image)
        else
          if i > #self._all_content_img then
            local obj = UIUtil.load_prefab_set_parent(self._obj_content_pic, self._trans_story_content)
            local item = self:add_panel(content_item_cls, obj)
            item:set_type(StoryContentType.image)
            table.insert(self._all_content_img, item)
          end
          count_img = count_img + 1
          local item = self._all_content_img[count_img]
          item:set_active(true)
          item:refresh(cfg.image)
        end
      end
    end
    if count_txt < #self._all_content_txt then
      for i = count_txt + 1, #self._all_content_txt do
        self._all_content_txt[i]:set_active(false)
      end
    end
    if count_img < #self._all_content_img then
      for i = count_img + 1, #self._all_content_img do
        self._all_content_img[i]:set_active(false)
      end
    end
    if count_vertical_img < #self._all_content_vertical_img then
      for i = count_vertical_img + 1, #self._all_content_vertical_img do
        self._all_content_vertical_img[i]:set_active(false)
      end
    end
    if count_img_txt < #self._all_content_img_txt then
      for i = count_img_txt + 1, #self._all_content_img_txt do
        self._all_content_img_txt[i]:set_active(false)
      end
    end
    if count_txt_img < #self._all_content_txt_img then
      for i = count_txt_img + 1, #self._all_content_txt_img do
        self._all_content_txt_img[i]:set_active(false)
      end
    end
    LayoutRebuilder.ForceRebuildLayoutImmediate(self._trans_story_content)
    local is_got_reward = CsNpcGrowthModuleUtil.IsStoryRewardGot(self.npc_id, self.cur_story.story_order)
    UIUtil.set_active(self._obj_got_reward_tip, is_got_reward)
    UIUtil.set_active(self._btn_get_reward, not is_got_reward)
    UIUtil.set_active(self._obj_reward_item, not is_got_reward)
    self._scroller_redpoint:SetRedPointVisible(not is_got_reward)
    item_module:set_item_cls(self._reward_item, self.cur_story.reward_id, self.cur_story.reward_count, self:get_load_proxy())
    self._scroll_view.verticalNormalizedPosition = 1
  else
    self._content_story_state:SetState(state.locked)
    item_module:set_item_cls(self._locked_reward_item, self.cur_story.reward_id, self.cur_story.reward_count, self:get_load_proxy())
    UIUtil.set_text_by_id(self._txt_unlock, "Npc_Story_Unlock_Tip", tostring(self.cur_story.favor_lv))
  end
  LayoutRebuilder.ForceRebuildLayoutImmediate(self._trans_content)
end

function M:on_title_tog_press(index)
  self._cur_select_story_index = index
  self:_refresh_select()
end

function M:_refresh_tog_red_point()
  for _, tog in ipairs(self._title_togs) do
    if tog and tog.is_active then
      tog:refresh_red_dot()
    end
  end
end

return M
