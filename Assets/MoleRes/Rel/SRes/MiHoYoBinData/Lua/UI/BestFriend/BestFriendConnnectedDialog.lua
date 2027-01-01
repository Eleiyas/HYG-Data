local MOMENT_ID_GROUP_PHOTO = 1
local MOMENT_ID_SELF_PHOTO = {
  [28] = true,
  [29] = true
}
local MOMENT_ID_FALLBACK = 0
local M = G.Class("BestFriendConnnectedDialog", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "/UI/Social/PlayerIntimacyConnectInfo"
  self.config.type = EUIType.Dialog
  self._is_close = false
  self.config.input_penetrate = false
  self._photo_refresh_version = 0
  self.friend_data = nil
  self._from_uid = nil
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
end

function M:on_enable()
  base.on_enable(self)
  social_module:friend_bestie_all_moment_req(self._extra_data.uid)
  self:refresh_view()
  self:refresh_photo()
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:on_disable()
  self._photo_refresh_version = self._photo_refresh_version + 1
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.friend_bestie_all_moment_rsp, function(uid)
    if uid == self._extra_data.uid then
      self:refresh_view()
      self:refresh_photo()
    end
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_bf_space, pack(self, M._on_bf_space_btn_click))
  self:bind_callback(self._btn_close, pack(self, M._on_close_btn_click))
end

function M:_on_close_btn_click()
  self:close_self()
end

function M:refresh_view()
  player_module:set_player_icon(self._img_player_head, self:get_load_proxy())
  if is_null(self._extra_data) then
    return
  end
  local from_uid = self._extra_data.uid
  self._from_uid = from_uid
  self.friend_data = social_module:get_friend_info_by_uid(from_uid)
  if is_null(self.friend_data) then
    Logger.LogError("[BestFriendConnnected] friend_data 为空，跳过刷新 uid=" .. tostring(from_uid))
    return
  end
  self:_set_head_icon()
  local time = self.friend_data:get_became_bestie_time()
  if is_null(time) then
    Logger.LogError("[BestFriendConnnected] 挚友时间未就绪（挚友关系尚未同步）uid=" .. tostring(from_uid) .. " is_best_friend=" .. tostring(self.friend_data:is_best_friend()))
    UIUtil.set_text(self._txt_time, "")
  else
    local timestamp = math.floor(time)
    local date_time = TimeUtil.ChangeServerUtcTimeToServerLocalTime(timestamp)
    UIUtil.set_text(self._txt_time, TextMapFormatUtil.FormatDateYMD(date_time))
  end
  UIUtil.set_text_by_id(self._txt_tag, "BEST_FRIEND_LOG_PIN_BESTFRIEND")
  UIUtil.set_active(self._trans_inner_photo, true)
  UIUtil.set_active(self._img_photo, false)
end

function M:_set_head_icon()
  local head_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), self.friend_data.avatar_id)
  if head_cfg then
    UIUtil.set_image(self._img_friend_head, head_cfg.respath, self:get_load_proxy())
  end
end

function M:_set_photo(photo_data, refresh_version)
  photo_data:LoadPhotoTextureAsync(function(has_tex)
    if refresh_version ~= self._photo_refresh_version then
      return
    end
    if has_tex then
      UIUtil.set_active(self._trans_inner_photo, false)
      UIUtil.set_active(self._img_photo, true)
      if not_null(photo_data.photoSprite) then
        UIUtil.set_image(self._img_photo, photo_data.photoSprite, self:get_load_proxy())
        self._need_refresh_sprite = false
      else
        self._need_refresh_sprite = true
      end
    end
  end)
end

function M:_on_bf_space_btn_click()
  local extra_data = {
    view_type = social_module.open_view_type.friend,
    sub_view_type = social_module.open_sub_view_type.bestie_space,
    uid = self._from_uid
  }
  UIManagerInstance:open("UI/Friend/StarFriendSocialPage", extra_data)
  self:close_self()
end

function M:refresh_photo()
  self._photo_refresh_version = self._photo_refresh_version + 1
  local refresh_version = self._photo_refresh_version
  if is_null(self.friend_data) then
    return
  end
  if is_null(self.friend_data.moment_list) then
    return
  end
  local moment_list = list_to_table(self.friend_data.moment_list)
  local moment = self:_find_become_bestie_moment(moment_list)
  if is_null(moment) then
    return
  end
  local photo_data = CsAlbumManagerUtil.GetOrCreateMomentPhoto(moment.MomentPhotoUrl)
  if photo_data then
    self:_set_photo(photo_data, refresh_version)
  end
end

function M:_find_become_bestie_moment(moment_list)
  local self_uid = tostring(player_module:get_player_uid())
  local group_moment, self_moment, fallback_moment
  for _, moment in ipairs(moment_list) do
    if string.is_valid(moment.MomentPhotoUrl) then
      local moment_id = tonumber(moment.MomentId)
      if moment_id == MOMENT_ID_GROUP_PHOTO then
        group_moment = group_moment or moment
      elseif MOMENT_ID_SELF_PHOTO[moment_id] then
        local log_uid = moment.LogUid
        if not is_null(log_uid) then
          log_uid = tostring(log_uid)
        end
        if log_uid == self_uid then
          self_moment = moment
        elseif is_null(self_moment) and (is_null(log_uid) or log_uid == "" or log_uid == "0") then
          self_moment = moment
        end
      elseif moment_id == MOMENT_ID_FALLBACK and not fallback_moment then
        fallback_moment = moment
      end
    end
  end
  return group_moment or self_moment or fallback_moment
end

return M
