local M = G.Class("UINavigator")
M._cname = "UINavigator"

function M.enter_photograph(enter_mode, before_open)
  if not photo_module:check_can_enter_camera_with_tip() then
    return false
  end
  if before_open ~= nil then
    before_open()
  end
  UIManagerInstance:open("UI/Photography/PhotographyPage")
  return true
end

function M.enter_phone_page(app_entrance_id, guide_open_type)
  if app_entrance_id then
    local opened_phone_page = UIManagerInstance:is_show("UI/Phone/PhonePage")
    if opened_phone_page ~= nil and opened_phone_page.scroll_to_app ~= nil and opened_phone_page:scroll_to_app(app_entrance_id, true) then
      return true
    end
  end
  if GameplayUtilities_Avatar.ShouldShowPhonePageUnavailableTip() then
    return false
  end
  if not Lua3CUtil.can_enter_function_entrance(FunctionEntranceType.Phone, true) then
    return false
  end
  if phone_module.in_exit_state == true or phone_module.in_enter_state == true then
    return false
  end
  local _, phone_page = UIManagerInstance:open("UI/Phone/PhonePage", {app_entrance_id = app_entrance_id, guide_open_type = guide_open_type})
  M.visible_phone_page(true)
  return true
end

function M.visible_phone_page(b_show)
  local phone_page = UIManagerInstance:is_show("UI/Phone/PhonePage")
  if is_null(phone_page) or is_null(phone_page.trans) then
    return
  end
  phone_page:set_alpha_visible(b_show)
end

function M.set_phone_enter_anim_speed(speed)
  local phone_page = UIManagerInstance:is_show("UI/Phone/PhonePage")
  if is_null(phone_page) then
    return
  end
  if is_null(phone_page.binder) then
    return
  end
  phone_page.binder:SetEnterAnimSpeed(speed)
end

function M.open_luca_heart_page()
  luca_heart_module:enter_luca_heart()
end

return M
