mail_full_module = mail_full_module or {}
mail_full_module.Source = {Mail = "mail", Letter = "letter"}
mail_full_module.IconSlot = {
  None = 0,
  Profile = 1,
  Item = 2
}

local function _build_mail_vm(mail_data)
  if is_null(mail_data) then
    return nil
  end
  local attachment = not is_null(mail_data.attachment) and mail_data.attachment or {}
  local rewards = not is_null(attachment.item_list) and attachment.item_list or {}
  return {
    source = mail_full_module.Source.Mail,
    key = mail_data.mail_id,
    recv_time = mail_data.send_time or 0,
    expire_at = mail_data.expiry_time or 0,
    is_read = mail_data.is_read == true,
    rewards = rewards,
    is_taken = attachment.is_taken == true,
    raw = mail_data
  }
end

local function _build_letter_vm(letter_data)
  if is_null(letter_data) then
    return nil
  end
  local rewards = {}
  for _, reward in ipairs(letter_data.Rewards or {}) do
    if not is_null(reward) then
      table.insert(rewards, {
        id = reward.ItemConfigId,
        count = reward.Count
      })
    end
  end
  return {
    source = mail_full_module.Source.Letter,
    key = letter_data.Guid,
    recv_time = letter_data.SendTime,
    expire_at = letter_data.ExpiryTime,
    is_read = letter_data.IsRead,
    rewards = rewards,
    is_taken = letter_data.IsRewardTaken,
    raw = letter_data
  }
end

local _vm_cache = {}

local function _build_mail_vms()
  local vms = {}
  for _, mail_data in pairs(mails_module._mail_datas) do
    table.insert(vms, _build_mail_vm(mail_data))
  end
  return vms
end

local function _build_letter_vms()
  local vms = {}
  for _, letter_data in pairs(in_game_letter_module._letter_data_dict) do
    if not is_null(letter_data) and not letter_data.IsBuffered then
      table.insert(vms, _build_letter_vm(letter_data))
    end
  end
  return vms
end

local function _get_cached_vms(source)
  local is_letter = source == mail_full_module.Source.Letter
  local version = is_letter and in_game_letter_module:get_data_version() or mails_module:get_data_version()
  local cache = _vm_cache[source]
  if cache == nil or cache.version ~= version then
    cache = {
      version = version,
      vms = is_letter and _build_letter_vms() or _build_mail_vms()
    }
    _vm_cache[source] = cache
  end
  return cache.vms
end

local function _copy_array(arr)
  local ret = {}
  for i = 1, #arr do
    ret[i] = arr[i]
  end
  return ret
end

function mail_full_module:get_mail_vms()
  return _copy_array(_get_cached_vms(self.Source.Mail))
end

function mail_full_module:get_letter_vms()
  return _copy_array(_get_cached_vms(self.Source.Letter))
end

function mail_full_module:vm_has_reward_not_taken(vm)
  if vm == nil then
    return false
  end
  return #vm.rewards > 0 and vm.is_taken == false
end

function mail_full_module:vm_has_rewards(vm)
  return vm ~= nil and #vm.rewards > 0
end

function mail_full_module:get_display_name(vm)
  if vm == nil then
    return ""
  end
  if vm.source == self.Source.Letter then
    local letter_name = vm.raw:get_letter_name()
    if string.is_valid(letter_name) then
      return letter_name
    end
    return vm.raw:get_letter_from_str()
  end
  local title = vm.raw.text_data.title
  if string.is_valid(title) then
    return title
  end
  return vm.raw.text_data.sender
end

function mail_full_module:get_letter_npc_name_text(vm)
  if vm == nil or vm.source ~= self.Source.Letter then
    return ""
  end
  return vm.raw:get_letter_from_str()
end

local DEFAULT_ICON_BG = {
  [mail_full_module.Source.Mail] = {
    closed = "UISprite/Load/Mall/Img_Mail_MailIcon_14_Close.png",
    opened = "UISprite/Load/Mall/Img_Mail_MailIcon_14_Open.png"
  },
  [mail_full_module.Source.Letter] = {
    closed = "UISprite/Load/Mall/Img_Mail_MailIcon_15_Close.png",
    opened = "UISprite/Load/Mall/Img_Mail_MailIcon_15_Open.png"
  }
}

function mail_full_module:get_item_icon(vm)
  if vm == nil then
    return nil, self.IconSlot.None
  end
  if vm.source == self.Source.Letter then
    local icon_path = vm.raw:get_icon()
    if string.is_valid(icon_path) then
      return icon_path, self.IconSlot.Profile
    end
  end
  local reward_icon = self:_get_top_quality_reward_icon(vm.rewards)
  if reward_icon == nil then
    return nil, self.IconSlot.None
  end
  return reward_icon, self.IconSlot.Item
end

function mail_full_module:get_item_icon_background(vm)
  if vm == nil then
    return nil
  end
  if vm.source == self.Source.Letter then
    local bg_path
    if vm.is_read then
      bg_path = vm.raw:get_icon_background_opened()
    else
      bg_path = vm.raw:get_icon_background()
    end
    if string.is_valid(bg_path) then
      return bg_path
    end
  end
  local default_bg = DEFAULT_ICON_BG[vm.source]
  if default_bg == nil then
    return nil
  end
  return vm.is_read and default_bg.opened or default_bg.closed
end

function mail_full_module:_get_top_quality_reward_icon(rewards)
  local top_reward
  local top_quality = -1
  for _, reward in ipairs(rewards or {}) do
    local quality = item_module:get_item_quality_by_id(reward.id)
    if top_quality < quality then
      top_quality = quality
      top_reward = reward
    end
  end
  if top_reward == nil then
    return nil
  end
  local icon_path = item_module:get_item_icon(top_reward.id)
  if string.is_valid(icon_path) then
    return icon_path
  end
  return nil
end

local DEFAULT_LETTER_PAPER = "UISprite/Load/BigPic/MailPaper/Img_Mail_MailPage_03.png"

function mail_full_module:get_letter_paper_bg(vm)
  if vm == nil or vm.source ~= self.Source.Letter then
    return nil
  end
  local bg_path = vm.raw:get_letter_bg_img()
  if string.is_valid(bg_path) then
    return bg_path
  end
  return DEFAULT_LETTER_PAPER
end

function mail_full_module:get_red_point_state(vm)
  if vm == nil then
    return RedPointType.None
  end
  if self:vm_has_reward_not_taken(vm) then
    return RedPointType.GiftRP
  end
  if not vm.is_read then
    return RedPointType.NewRp
  end
  return RedPointType.None
end

function mail_full_module:get_receiver(vm)
end

function mail_full_module:get_new_mail_summary(source)
  local vms = _get_cached_vms(source)
  local red_point_type = RedPointType.None
  local latest_recv_time = 0
  for _, vm in ipairs(vms) do
    if vm.source == "mail" and mails_module:is_mail_blocked() then
    else
      local t = self:get_red_point_state(vm)
      if t ~= RedPointType.None then
        if latest_recv_time < vm.recv_time then
          latest_recv_time = vm.recv_time
        end
        if t == RedPointType.GiftRP then
          red_point_type = RedPointType.GiftRP
        elseif red_point_type == RedPointType.None then
          red_point_type = RedPointType.NewRp
        end
      end
    end
  end
  return red_point_type, latest_recv_time
end

function mail_full_module:get_deletable_read_vms(source)
  local vms = _get_cached_vms(source)
  local result = {}
  for _, vm in ipairs(vms) do
    if vm.is_read and not self:vm_has_reward_not_taken(vm) then
      table.insert(result, vm)
    end
  end
  return result
end

function mail_full_module:get_claimable_vms(source)
  local vms = _get_cached_vms(source)
  local result = {}
  for _, vm in ipairs(vms) do
    if self:vm_has_reward_not_taken(vm) then
      table.insert(result, vm)
    end
  end
  return result
end

function mail_full_module:batch_delete_read(source)
  local vms = self:get_deletable_read_vms(source)
  if #vms == 0 then
    return false
  end
  self:delete(vms)
  return true
end

function mail_full_module:batch_claim_reward(source)
  local vms = _get_cached_vms(source)
  local reward_vms, unread_reward_vms = {}, {}
  for _, vm in ipairs(vms) do
    if self:vm_has_reward_not_taken(vm) then
      table.insert(reward_vms, vm)
      if not vm.is_read then
        table.insert(unread_reward_vms, vm)
      end
    end
  end
  if 0 < #unread_reward_vms then
    self:mark_read(unread_reward_vms)
  end
  if 0 < #reward_vms then
    self:take_reward(reward_vms)
  end
  return reward_vms
end

local function _group_keys_by_source(vms)
  local mail_keys = {}
  local letter_keys = {}
  for _, vm in ipairs(vms) do
    if vm ~= nil then
      if vm.source == mail_full_module.Source.Mail then
        table.insert(mail_keys, vm.key)
      elseif vm.source == mail_full_module.Source.Letter then
        table.insert(letter_keys, vm.key)
      end
    end
  end
  return mail_keys, letter_keys
end

function mail_full_module:mark_read(vms)
  local unread_vms = {}
  for _, vm in ipairs(vms) do
    if vm ~= nil and not vm.is_read then
      table.insert(unread_vms, vm)
    end
  end
  local mail_keys, letter_keys = _group_keys_by_source(unread_vms)
  if 0 < #mail_keys and mails_module:read_mail_req(mail_keys) then
    mails_module:mark_mail_read_local(mail_keys)
  end
  if 0 < #letter_keys then
    in_game_letter_module:req_read_letters_batch(letter_keys)
    for _, guid in ipairs(letter_keys) do
      in_game_letter_module:mark_letter_read(guid, true)
    end
  end
end

function mail_full_module:take_reward(vms)
  local mail_keys, letter_keys = _group_keys_by_source(vms)
  if 0 < #mail_keys then
    mails_module:take_mail_attachment_req(mail_keys)
  end
  if 0 < #letter_keys then
    in_game_letter_module:req_take_letter_rewards_batch(letter_keys)
  end
end

function mail_full_module:delete(vms)
  local mail_keys, letter_keys = _group_keys_by_source(vms)
  if 0 < #mail_keys then
    mails_module:del_mail_req(mail_keys)
  end
  if 0 < #letter_keys then
    in_game_letter_module:req_delete_letters_batch(letter_keys)
  end
end

function mail_full_module:check_unread()
end

return mail_full_module or {}
