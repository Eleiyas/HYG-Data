local M = G.Class("BestieMomentSpacePanel", G.UIPanel)
local base = G.UIPanel
local bestie_pic_cls = "UI/BestFriend/BestieMomentPicture"
local bestie_moment_item_cls = "UI/BestFriend/BestieMomentItem"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Social/PlayerIntimacyMemories"
  self._cur_friend_data = nil
  self._friend_bestie_moment_list = {}
  self._bestie_pic = nil
  self.moment_items = {}
  self._cur_index = 1
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self._bestie_pic = self:add_panel(bestie_pic_cls, self._trans_common_picture)
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
  if self._cur_friend_data then
    CsSocialModuleUtil.TryAutoMarkBestieAllRead(self._cur_friend_data.uid)
  end
end

function M:update(deltaTime)
  base.update(self, deltaTime)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.FriendMomentEditPhotoComplete, function(args)
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      self._circularlist_moment:Reload(#self._friend_bestie_moment_list, pack(self, M.refresh_moment_item))
    end)
  end)
  self:add_evt_listener(EventID.FriendMomentDelete, function(args)
    if not self._cur_friend_data then
      return
    end
    self._cur_friend_data:remove_moment_by_guid(args.MomentGuid)
    local page_index = star_friend_social_module:get_moment_sphere_page_index(self._cur_friend_data.uid)
    self._friend_bestie_moment_list = star_friend_social_module:rebuild_moment_sphere_pages(self._cur_friend_data.uid, page_index) or {}
    self._cur_index = math.min(self._cur_index, #self._friend_bestie_moment_list)
    self._circularlist_moment:Reload(#self._friend_bestie_moment_list, pack(self, M.refresh_moment_item))
  end)
  self:add_evt_listener(EventID.FriendMomentCommentAdd, function(args)
    star_friend_social_module:refresh_all_photo_new_state(self._cur_friend_data.uid)
  end)
  self:add_evt_listener(EventID.FriendMomentEditTitleComplete, function(args)
    if self._friend_bestie_moment_list and self._cur_index then
      local cur_moment_data = self._friend_bestie_moment_list[self._cur_index]
      if self._cur_friend_data and self._cur_friend_data.uid == args.Uid and cur_moment_data.MomentGuid == args.MomentGuid then
        self:show_pic_detail(cur_moment_data)
      end
    end
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close_normal)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close_normal, pack(self, M._on_close_btn_click))
  self:bind_callback(self._btn_edit, pack(self, M.edit_moment))
end

function M:_on_close_btn_click()
  self:change_state(EUIState.Hide)
  self.holder:on_close_bestie_space()
end

function M:_clear_all_moment_texture()
end

function M:refresh_view(friend_data, page_moment_list, select_key)
  self._friend_bestie_moment_list = page_moment_list or {}
  self._cur_friend_data = friend_data
  table.clear(self.moment_items)
  self._circularlist_moment:Init(#self._friend_bestie_moment_list, pack(self, M.refresh_moment_item), select_key and select_key - 1 or 0, pack(self, M.select_moment))
  UIUtil.set_active(self._trans_common_picture, false)
end

function M:select_moment(transform, index)
  index = index + 1
  local moment_data = self._friend_bestie_moment_list[index]
  local moment_id = moment_data.MomentId
  self._cur_moment_data = moment_data
  self:show_pic_detail(moment_data)
  local timestamp = moment_data.MomentTime
  local date_time = TimeUtil.ChangeServerUtcTimeToServerLocalTime(timestamp)
  local date = TextMapFormatUtil.FormatDateYMD(date_time)
  UIUtil.set_text(self._txt_time, date)
  UIUtil.set_text(self._txt_time_log, date)
  self:refresh_index(index)
  self:show_pic(moment_data)
  self:refresh_item_select(index)
  local uid = self._cur_friend_data.uid
  local guid = moment_data.MomentGuid
  if CsSocialModuleUtil.HasMomentNewComment(uid, guid) then
    CsSocialModuleUtil.MarkMomentAllCommentsRead(uid, guid)
  elseif CsSocialModuleUtil.IsMomentUnread(uid, guid) then
    CsSocialModuleUtil.SendFriendBestieMomentReadReq(uid, guid, 0)
  end
  star_friend_social_module:set_photo_new(uid, index, false)
end

function M:show_pic_detail(moment_data)
  local url = moment_data.MomentPhotoUrl
  local state = string.is_valid(url)
  local ui_state = state and 0 or 1
  self._ui_state_group_pic:SetState(ui_state)
  local desc = CsSocialModuleUtil.GetSharedMomentKeepingGroupDesc(moment_data.MomentId)
  local title_desc = moment_data.MomentCustomName
  if not string.is_valid(title_desc) and desc then
    title_desc = CsSocialModuleUtil.FormatDesc(desc:ToStringExplicit(), moment_data.LogData)
  end
  local text = CsSocialModuleUtil.FormatDesc(title_desc, moment_data.LogData)
  if state then
    self._bestie_pic:refresh_view(moment_data)
    CsSocialModuleUtil.SetTextWithEmoji(self._txt_tag, text)
  else
    CsSocialModuleUtil.SetTextWithEmoji(self._txt_details, text)
  end
end

function M:refresh_index(index)
  local txt = "<size=46>%d</size>/%d"
  local final_txt = string.format(txt, index, #self._friend_bestie_moment_list)
  UIUtil.set_text(self._txt_num, final_txt)
end

function M:refresh_moment_item(game_object, index)
  index = index + 1
  UIUtil.set_active(game_object, true)
  local instance_id = game_object:GetInstanceID()
  local moment_item = self.moment_items[instance_id]
  local moment_data = self._friend_bestie_moment_list[index]
  if not moment_item then
    moment_item = self:add_panel(bestie_moment_item_cls, game_object)
    self.moment_items[instance_id] = moment_item
  end
  moment_item:refresh_view(moment_data, self._cur_friend_data.uid, index)
end

function M:show_pic(moment_data)
  self._bestie_pic:refresh_view(moment_data)
end

function M:refresh_item_select(index)
  self._cur_index = index
  for i, item in pairs(self.moment_items) do
    item:on_select_item(index)
  end
end

function M:edit_moment()
  local extra_data = {
    moment_list = self._friend_bestie_moment_list,
    index = self._cur_index,
    uid = self._cur_friend_data.uid
  }
  UIManagerInstance:open("UI/BestFriend/BestieMomentEditDialog", extra_data)
end

function M:select_moment_item(index)
  if is_null(self._circularlist_moment) then
    return
  end
  self._circularlist_moment:SetCenterIndex(index)
end

return M
