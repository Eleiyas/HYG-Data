local friend_data = G.Class("FriendData", "Social/FriendDataBase")
local base = G.FriendDataBase

function friend_data:init_with_server_data(server_data, friend_data_type)
  base.init_with_server_data(self, server_data.PlayerInfo, friend_data_type)
  if is_null(server_data) then
    return
  end
  self.is_public = false
  self.is_direct_add = server_data.IsDirectAdd
  self.last_online_time = server_data.PlayerInfo.LastOnlineTime
  self.main_land_name = server_data.PlayerInfo.MainLandName
  self.signature = server_data.PlayerInfo.Signature
  self:update_friend_relation(server_data.FriendRelation)
  self.last_chat_time = server_data.LastChatTime
  self.become_friend_time = server_data.BecomeFriendTime
  self.read_sequence = server_data.ReadSequence
  self.max_sequence = server_data.MaxSequence
  self.letter_text = server_data.LetterText
  self.little_planet = server_data.PlayerInfo.LittlePlanet
  if self:is_best_friend() then
    self.bestie_moment_version = server_data.FriendRelation.Best.MomentDataVersion
  end
  local best_time = self:is_best_friend() and self.friend.Best.Time or nil
  Logger.Log("[FriendDataSync] 好友数据更新 uid=" .. tostring(self.uid) .. " is_best_friend=" .. tostring(self:is_best_friend()) .. " bestTime=" .. tostring(best_time) .. " momentVersion=" .. tostring(self.bestie_moment_version) .. " type=" .. tostring(friend_data_type))
end

function friend_data:update_friend_relation(relation)
  self.friend = relation
  self.bestie_remove_cd_end_time = 0
  if not_null(relation) then
    local cd_left_seconds = tonumber(relation.BestieRemoveCdLeftSeconds) or 0
    if 0 < cd_left_seconds then
      self.bestie_remove_cd_end_time = CsServerTimeModuleUtil.ServerUtcNowTimeStamp() + cd_left_seconds
    end
  end
end

function friend_data:get_bestie_remove_cd_left_seconds()
  if not self.bestie_remove_cd_end_time or self.bestie_remove_cd_end_time <= 0 then
    return 0
  end
  return math.max(0, self.bestie_remove_cd_end_time - CsServerTimeModuleUtil.ServerUtcNowTimeStamp())
end

function friend_data:get_nick_name_with_remark_name()
  local remark_name = self:get_remark_name()
  if remark_name == "" then
    return self.nick_name
  end
  return string.format("%s(%s)", self.nick_name, remark_name)
end

function friend_data:get_remark_name()
  if is_null(self.friend) then
    return ""
  end
  return self.friend.RemarkName
end

function friend_data:get_signature()
  return string.is_valid(self.signature) and self.signature or UIUtil.get_text_by_id("Signature_Empty")
end

function friend_data:is_best_friend()
  if is_null(self.friend) then
    return false
  end
  return not is_null(self.friend.Best)
end

function friend_data:get_intimacy()
  if is_null(self.friend) then
    return 0
  end
  return self.friend.Intimacy
end

function friend_data:get_main_land_name()
  return self.main_land_name
end

function friend_data:get_read_sequence()
  return self.read_sequence
end

function friend_data:get_max_sequence()
  return self.max_sequence
end

function friend_data:get_moonlets()
  if is_null(self.friend) then
    return nil
  end
  return self.friend.Moonlets
end

function friend_data:get_current_starling()
  if is_null(self.friend) then
    return nil
  end
  return self.friend.CurrentStarling
end

function friend_data:get_became_bestie_time()
  if self:is_best_friend() then
    return self.friend.Best.Time
  end
  return nil
end

function friend_data:get_bestie_brief_moment_list()
  if not self:is_best_friend() then
    return
  end
  return self.friend.Best.BriefMomentList
end

function friend_data:sync_bestie_moment_list(moment_list)
  self.moment_list = moment_list
  self.bestie_moment_version = self.friend.Best.MomentDataVersion
end

function friend_data:remove_moment_by_guid(moment_guid)
  if is_null(self.moment_list) then
    return
  end
  for i = self.moment_list.Count - 1, 0, -1 do
    local moment = self.moment_list[i]
    if moment.MomentGuid == moment_guid then
      self.moment_list:RemoveAt(i)
      break
    end
  end
end

function friend_data:update_moment_comment(moment_guid, comment_id, content, review_status, comment_uid, reason)
  if is_null(self.moment_list) then
    return false
  end
  for i = 0, self.moment_list.Count - 1 do
    local moment = self.moment_list[i]
    if moment.MomentGuid == moment_guid and not_null(moment.CommentList) then
      for j = 0, moment.CommentList.Count - 1 do
        local comment = moment.CommentList[j]
        if comment.CommentId == comment_id then
          comment.Content = content
          comment.ReviewStatus = review_status
          return true
        end
      end
      reason = reason or 0
      if reason ~= 0 and reason ~= 1 then
        return false
      end
      if not (comment_uid and comment_uid ~= 0 and comment_id) or comment_id == 0 then
        return false
      end
      local new_comment = FriendBestieMomentComment()
      new_comment.Uid = comment_uid
      new_comment.CommentId = comment_id
      new_comment.Content = content or ""
      new_comment.ReviewStatus = review_status or 0
      local insert_index = moment.CommentList.Count
      while 0 < insert_index and comment_id < moment.CommentList[insert_index - 1].CommentId do
        insert_index = insert_index - 1
      end
      moment.CommentList:Insert(insert_index, new_comment)
      return true
    end
  end
  return false
end

function friend_data:check_need_update_moment()
  if not self:is_best_friend() then
    return false
  end
  local cur_version = self.friend.Best.MomentDataVersion
  if self.bestie_moment_version == cur_version and not_null(self.moment_list) then
    return false
  end
  return true
end

function friend_data:change_moment_pin_state(moment_guid, is_pin)
  if is_null(self.moment_list) then
    return
  end
  for i = self.moment_list.Count - 1, 0, -1 do
    local moment = self.moment_list[i]
    if moment.MomentGuid == moment_guid then
      moment.IsPin = is_pin
      break
    end
  end
end

return friend_data
