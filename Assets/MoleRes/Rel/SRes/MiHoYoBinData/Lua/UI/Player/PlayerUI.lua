player_module = player_module or {}

function player_module:set_player_icon(img, proxy, is_big)
  if is_null(proxy) then
    return
  end
  local avatar_id = player_module:get_player_data().playerServerData.AvatarID
  local head_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), avatar_id)
  if head_cfg and not is_null(img) then
    UIUtil.set_image(img, head_cfg.respath, proxy)
  end
end

function player_module:open_player_buff_dialog(buff_id, parent)
  buff_id = buff_id or 0
  if 0 < buff_id then
    UIManagerInstance:open("UI/Player/PlayerBuffInfoDialog", {buff_id = buff_id, parent = parent})
  end
end

function player_module:get_buff_effect_text(buff_id)
  buff_id = buff_id or 0
  local buff_cfg = CsGameplayUtilitiesBuffUtil.GetBuffConfig(buff_id)
  if is_null(buff_cfg) or buff_cfg.IconShowType == 0 then
    return ""
  end
  local txt_id = buff_cfg.DescriptionId
  if not string.is_valid(txt_id) then
    txt_id = ""
  end
  local duration = buff_cfg.DurationSettings.Duration
  if 0 < duration then
    return UIUtil.handle_text(buff_cfg.BuffDescription, tostring(math.floor(duration)))
  end
  local stack_limit = buff_cfg.StackSettings.DefaultStackCountOnApplied
  if 1 < stack_limit then
    return UIUtil.handle_text(buff_cfg.BuffDescription, tostring(stack_limit))
  end
  return ""
end

return player_module
