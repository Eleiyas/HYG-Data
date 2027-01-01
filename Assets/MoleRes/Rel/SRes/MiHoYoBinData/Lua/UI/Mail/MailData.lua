mails_module = mails_module or {}
mails_module._cname = "mails_module"

function mails_module:is_mail_blocked()
  return CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseMail)
end

function mails_module:is_mail_entry_hidden()
  return self:is_mail_blocked() and CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchHideMode(EmergencySwitchType.EmergencySwitchCloseMail)
end

function mails_module:try_block_mail_with_tip()
  if not self:is_mail_blocked() then
    return false
  end
  CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
  return true
end

function mails_module:open_mail_page()
  UIManagerInstance:open("UI/MailFull/MailFullPage", {
    entry_source = mail_full_module.Source.Mail
  })
  return true
end

local function _has_mail_text(value)
  return value ~= nil and value ~= ""
end

function mails_module:mail_has_reward_not_taken(mail_data)
  if is_null(mail_data) then
    return false
  end
  local has_reward_not_taken = mail_data.attachment ~= nil and mail_data.attachment.item_list ~= nil and #mail_data.attachment.item_list > 0 and mail_data.attachment.is_taken == false
  return has_reward_not_taken
end

function mails_module:mail_has_rewards(mail_data)
  if is_null(mail_data) then
    return false
  end
  local has_reward = mail_data.attachment ~= nil and mail_data.attachment.item_list ~= nil and #mail_data.attachment.item_list > 0
  return has_reward
end

function mails_module:has_mail()
  return #self._mail_datas > 0
end

function mails_module:_get_mail_cfg(config_id)
  if config_id == nil or config_id <= 0 then
    return nil
  end
  local cfg = ExcelDataUtil.get_value(typeof(BMailCfg), config_id)
  if cfg == nil or cfg.__empty then
    Logger.LogWarning("[MailData] mail cfg missing, config_id:" .. tostring(config_id))
    return nil
  end
  return cfg
end

function mails_module:_get_birthday_mail_cfg(birthday_mail_cfg_id)
  if birthday_mail_cfg_id == nil or birthday_mail_cfg_id <= 0 then
    return nil
  end
  local cfg = ExcelDataUtil.get_value(typeof(BBirthdayMailCfg), birthday_mail_cfg_id)
  if cfg == nil or cfg.__empty then
    Logger.LogWarning("[MailData] birthday mail cfg missing, id:" .. tostring(birthday_mail_cfg_id))
    return nil
  end
  return cfg
end

local function _apply_text_map_mail_text(text_data, title, content, sender)
  if _has_mail_text(title) then
    text_data.title = title
  end
  if _has_mail_text(content) then
    text_data.content = content
    text_data.content_from_text_map = true
  end
  if _has_mail_text(sender) then
    text_data.sender = sender
  end
end

function mails_module:normalize_mail_text_data(text_data, config_id)
  if text_data == nil then
    return nil
  end
  local mail_cfg = self:_get_mail_cfg(config_id)
  if mail_cfg ~= nil then
    _apply_text_map_mail_text(text_data, mail_cfg.title, mail_cfg.content, mail_cfg.sender)
    return text_data
  end
  local birthday_mail_cfg = self:_get_birthday_mail_cfg(text_data.birthday_mail_cfg_id)
  if birthday_mail_cfg ~= nil then
    _apply_text_map_mail_text(text_data, birthday_mail_cfg.mailtitle, birthday_mail_cfg.mailcontent, birthday_mail_cfg.sender)
  end
  return text_data
end

function mails_module:format_mail_content(text_data)
  if text_data == nil or text_data.content == nil then
    return ""
  end
  local argument_list = text_data.argument_list
  if argument_list == nil or #argument_list <= 0 then
    return text_data.content
  end
  if text_data.content_from_text_map then
    return UIUtil.handle_text(text_data.content, table.unpack(argument_list))
  end
  return string.format(text_data.content, table.unpack(argument_list))
end

function mails_module:get_data_version()
  return self._data_version or 0
end

function mails_module:_bump_data_version()
  self._data_version = (self._data_version or 0) + 1
end

function mails_module:mark_mail_read_local(id_list)
  if id_list == nil then
    return
  end
  self:_bump_data_version()
  for _, mail_id in pairs(id_list) do
    local mail_data = self._mail_datas[mail_id]
    if mail_data ~= nil then
      mail_data.is_read = true
    end
  end
end

function mails_module:_get_mail_red_point(mail_data)
  local red_num = 0
  if not mail_data.is_read then
    return RedPointType.NewRp, red_num
  end
  local mail_has_reward_not_taken = mails_module:mail_has_reward_not_taken(mail_data)
  if mail_has_reward_not_taken then
    return RedPointType.StrongRP, red_num
  end
  return RedPointType.None, red_num
end

return mails_module or {}
