local M = G.Class("ConfirmDialog", G.UIWindow)
local base = G.UIWindow
local PopupStyle = ConfirmPopupStyle
local coin_item_view_cls = common_ui_module.common_coin_item_view_cls
local _active_instances = setmetatable({}, {__mode = "k"})

local function get_state_index(style, only_cancel, has_yes_cb, has_no_cb)
  if only_cancel then
    return 2
  end
  if style == PopupStyle.ForcedPopup then
    return 1
  elseif style == PopupStyle.NormalWithClose then
    return 3
  elseif style == PopupStyle.ItemNumberPopUp then
    if has_yes_cb and has_no_cb then
      return 0
    elseif has_yes_cb then
      return 1
    elseif has_no_cb then
      return 2
    else
      return 0
    end
  else
    return 0
  end
end

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/ConfirmPopup"
  self.config.type = EUIType.Dialog
  self.config.is_singleton = false
  self._yes_callback = nil
  self._no_callback = nil
  self._close_callback = nil
  self._countdown_callback = nil
  self._countdown_text_func = nil
  self._countdown_use_info2 = false
  self._countdown_accum = 0
  self._countdown_active = false
  self._force_confirm = false
  self._is_close = false
  self._currency_items = {}
  _active_instances[self] = true
end

function M:_is_priority_protected()
  local data = self._extra_data
  return self._force_confirm or data and (data.force_confirm or data.priority_confirm or data.style == PopupStyle.ForcedPopup)
end

function M.dismiss_all_ordinary()
  local dismissed = 0
  local snapshot = {}
  for dialog in pairs(_active_instances) do
    if not dialog._is_close and not dialog:_is_priority_protected() then
      table.insert(snapshot, dialog)
    end
  end
  for _, dialog in ipairs(snapshot) do
    if dialog:dismiss_by_others() then
      dismissed = dismissed + 1
    end
  end
  return dismissed
end

function M:on_release()
  _active_instances[self] = nil
  base.on_release(self)
end

function M:on_create()
  base.on_create(self)
  self:bind_callback(self._close_button, function()
    if self._force_confirm then
      return
    end
    self:_press_btn(self._close_callback)
  end)
  self:bind_callback(self._yes_button, function()
    self:_press_btn(self._yes_callback)
  end)
  self:bind_callback(self._no_button, function()
    self:_press_btn(self._no_callback)
  end)
  self:bind_callback(self._close_button2, function()
    if self._force_confirm then
      return
    end
    self:_press_btn(self._close_callback)
  end)
end

function M:set_active(active)
  if active then
    self.trans:SetAsLastSibling()
  end
  if self.is_active == active then
    return
  end
  if active then
    self:_inner_set_active(true)
    self:on_enable()
    self:play_enter_anim()
  else
    self:play_exit_anim()
  end
  if not active then
    self:play_close_sfx()
    self:resume_page_bgm()
  end
end

function M:dismiss_by_others()
  if self._is_close then
    return false
  end
  local extra_data = self._extra_data
  if self:_is_priority_protected() then
    return false
  end
  local callback = self._close_callback or self._no_callback
  if callback == nil and extra_data then
    callback = extra_data.close_callback or extra_data.no_callback
  end
  self:_press_btn(callback)
  return true
end

function M:on_before_close()
  if self._is_close then
    return
  end
  local extra_data = self._extra_data
  local callback = self._close_callback or self._no_callback
  if callback == nil and extra_data then
    callback = extra_data.close_callback or extra_data.no_callback
  end
  self._is_close = true
  if callback then
    callback()
  end
end

function M:_press_btn(callback)
  if self._is_close then
    return
  end
  self._is_close = true
  self:close_self()
  if callback then
    callback()
  end
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  local cont = self._extra_data
  if not cont.style then
    cont.style = PopupStyle.Normal
  end
  if cont.style == PopupStyle.ItemNumberPopUp or cont.style == PopupStyle.ItemNumberPopUpWithCancel then
    UIUtil.set_active(self._trans_item_num_panel, true)
    if cont.icon_path then
      UIUtil.set_image(self._img_item_icon, cont.icon_path, self:get_load_proxy())
    end
    self:_set_text(self._txt_item_cur_num, tostring(cont.current_number), "0")
    self:_set_text(self._txt_item_max_num, tostring(cont.max_number), "0")
  else
    UIUtil.set_active(self._trans_item_num_panel, false)
  end
  local has_title = not_null(cont.title_txt) and string.is_valid(cont.title_txt)
  self:_set_text(self._title_text, cont.title_txt, UIUtil.get_text_by_id("Common_Information_Tip"))
  if has_title then
    self:_set_text(self._info2_text, cont.info_txt, "")
  else
    self:_set_text(self._info_text, cont.info_txt, "")
  end
  if cont.icon_info then
    UIUtil.set_active(self._img_info_icon, true)
    UIUtil.set_image(self._img_info_icon, cont.icon_info, self:get_load_proxy())
  end
  self:_set_text(self._yes_text, cont.yes_txt, "Yes")
  self:_set_text(self._no_text, cont.no_txt, "No")
  UIUtil.set_active(self._info_text, not has_title)
  UIUtil.set_active(self._info2_text, has_title and cont.style ~= PopupStyle.ItemNumberPopUp)
  if not_null(self._state_group) then
    local idx = get_state_index(cont.style, cont.only_cancel, cont.yes_callback ~= nil, cont.no_callback ~= nil)
    self._state_group:SetState(idx)
  end
  self:_set_callback(cont.yes_callback, cont.no_callback, cont.close_callback, cont.countdown_callback)
  self:_set_countdown(cont.countdown_time)
  self._force_confirm = cont.force_confirm or false
  self:_refresh_currency_item()
  self._countdown_text_func = cont.countdown_text_func
  self._countdown_use_info2 = has_title and cont.style ~= PopupStyle.ItemNumberPopUp
  self._countdown_accum = 0
  self._countdown_active = self._countdown_time ~= nil and 0 < self._countdown_time
  if self._countdown_active and self._countdown_text_func then
    self:_refresh_countdown_text(self._countdown_time)
  end
  if self._shortcutinfo then
    self._shortcutinfo.joyPadKeyTip = self._force_confirm and JoyPadKeyTip.Button2 or JoyPadKeyTip.Button3
    self._shortcutinfo:RefreshShortCut()
  end
end

function M:update(deltaTime)
  if not self._countdown_active then
    return
  end
  self._countdown_time = self._countdown_time - deltaTime
  if self._countdown_time < 0 then
    self._countdown_time = 0
  end
  self._countdown_accum = self._countdown_accum + deltaTime
  if self._countdown_accum >= 1 then
    self._countdown_accum = self._countdown_accum - 1
    self:_refresh_countdown_text(self._countdown_time)
  end
  if self._countdown_time <= 0 then
    self._countdown_active = false
    self:_refresh_countdown_text(0)
    self:_press_btn(self._countdown_callback)
  end
end

function M:_set_callback(yes_callback, no_callback, close_callback, countdown_callback)
  self._yes_callback = yes_callback
  self._no_callback = no_callback
  self._close_callback = close_callback
  self._countdown_callback = countdown_callback
end

function M:_set_text(text, txt, default_txt)
  if text then
    if string.is_valid(txt) then
      local filtered_text = UIUtil.layout_text_filter(txt)
      UIUtil.set_text_with_dynamic_sprite(text, filtered_text)
    elseif string.is_valid(default_txt) then
      UIUtil.set_text(text, default_txt)
    end
  end
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.Back, function()
    if self._force_confirm then
      if InputManagerIns:is_joystick() and self._no_button.gameObject.activeInHierarchy then
        self._no_button.onClick:Invoke()
      end
      return
    end
    local cont = self._extra_data
    if not cont.style or cont.style == PopupStyle.Normal or cont.style == PopupStyle.ItemNumberPopUp or cont.style == PopupStyle.NormalWithClose then
      if self._close_callback then
        self:_press_btn(self._close_callback)
      else
        self:_press_btn(self._no_callback)
      end
    end
  end)
  self:bind_input_and_fun(ActionType.Act.ButtonWest, function()
    if self._force_confirm or not self._no_button.gameObject.activeInHierarchy then
      return
    end
    self._no_button.onClick:Invoke()
  end)
end

function M:_set_countdown(countdown_time)
  self._countdown_time = countdown_time
end

function M:_refresh_countdown_text(remaining_seconds)
  if not self._countdown_text_func then
    return
  end
  local sec = math.max(0, math.ceil(remaining_seconds))
  local ok, txt = pcall(self._countdown_text_func, sec)
  if not ok or txt == nil then
    return
  end
  local node = self._countdown_use_info2 and self._info2_text or self._info_text
  self:_set_text(node, txt, "")
end

function M:_refresh_currency_item()
  local currency_types = self._extra_data.currency_types
  local is_show_currency = currency_types and 0 < #currency_types
  UIUtil.set_active(self._right_layout_trans, is_show_currency)
  if not is_show_currency then
    return
  end
  local cur_currency_num = math.max(#self._currency_items, #currency_types)
  for i = 1, cur_currency_num do
    if currency_types[i] then
      if self._currency_items[i] == nil then
        self._currency_items[i] = self:_create_currency_item()
      end
      self._currency_items[i]:set_coin_id(currency_types[i])
      self._currency_items[i]:set_active(true)
    elseif self._currency_items[i] then
      self._currency_items[i]:set_active(false)
    end
  end
end

function M:_create_currency_item()
  local obj = UIUtil.load_prefab_set_parent(self._obj_coin_item, self._right_layout_trans, coin_item_view_cls)
  local coin_item = self:add_panel(coin_item_view_cls, obj, {auto_update = true, show_detail = true})
  return coin_item
end

return M
