local M = G.Class("MailFullPage", G.UIWindow)
local base = G.UIWindow
local mail_item_cls_name = "UI/MailFull/MailFullItem"
local mail_reward_cls_name = "UI/MailFull/MailFullReward"
local MAIL_INTRODUCTION_CONTENT_ID = 51
local MAIL_STATE_HAS_MAIL = 0
local MAIL_STATE_EMPTY = 1
local PAGE_BG_STATE_NO_ENVELOPE = 0
local PAGE_BG_STATE_HAS_ENVELOPE = 1
local EMERGENCY_SWITCH_ID_CLOSE_MAIL = 33
local WEB_LINK_PATTERN = "<a[%s ]+href=([^>%s]+)>(.-)</a>"
local PENDING_CLAIM_TIMEOUT_SECONDS = 10
local REWARD_DISPLAY_STACK_MAX = 99

local function group_rewards_for_display(rewards, count_key)
  local order = {}
  local totals = {}
  for _, reward in ipairs(rewards) do
    local id = reward.id
    if totals[id] == nil then
      totals[id] = 0
      table.insert(order, id)
    end
    totals[id] = totals[id] + (reward[count_key] or 0)
  end
  local result = {}
  for _, id in ipairs(order) do
    local total = totals[id]
    if item_module:is_currency(id) or total <= REWARD_DISPLAY_STACK_MAX then
      table.insert(result, {
        id = id,
        [count_key] = total
      })
    else
      while 0 < total do
        local num = math.min(total, REWARD_DISPLAY_STACK_MAX)
        table.insert(result, {
          id = id,
          [count_key] = num
        })
        total = total - num
      end
    end
  end
  return result
end

local function _vm_less(a, b)
  if a.is_read ~= b.is_read then
    return not a.is_read
  end
  if a.recv_time == b.recv_time then
    return a.key > b.key
  end
  return a.recv_time > b.recv_time
end

local function _insert_by_order(show_vms, vm)
  for index, other in ipairs(show_vms) do
    if _vm_less(vm, other) then
      table.insert(show_vms, index, vm)
      return
    end
  end
  table.insert(show_vms, vm)
end

local function _resolve_select_key(prev_key, old_keys, vm_map)
  if vm_map[prev_key] ~= nil or old_keys == nil then
    return prev_key
  end
  local pos
  for index, key in ipairs(old_keys) do
    if key == prev_key then
      pos = index
      break
    end
  end
  if pos == nil then
    return nil
  end
  for index = pos + 1, #old_keys do
    if vm_map[old_keys[index]] ~= nil then
      return old_keys[index]
    end
  end
  for index = pos - 1, 1, -1 do
    if vm_map[old_keys[index]] ~= nil then
      return old_keys[index]
    end
  end
  return nil
end

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Mail/UI_Mail_MailPage"
  self.config.type = EUIType.Page
  self.config.input_lock_type = input_lock_type.lock_all
  self._tab = nil
  self._show_vms = {}
  self._select_vm_index = nil
  self._mail_items = {}
  self._reward_items = {}
  self._show_rewards = {}
  self._show_rewards_is_taken = false
  self._current_web_link_url = nil
  self._is_url_input_locked = false
  self._letter_bg_path = nil
  self._is_applying_tab_programmatically = false
  self._pending_claims = nil
  self._pending_claim_index = nil
  self._pending_claim_timer = nil
  self._pending_claim_seq = 0
  self._claim_select_snapshot = nil
  self._reselect_first_unread = false
  self._scroll_to_select = false
  self._order_keys = nil
  self._order_key_set = nil
  self._rebuild_order = false
  self._entry_source = nil
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaExitPage, pack(self, M._close_ui))
  self:add_lua_listener(lua_event_module.event_type.on_mails_update, pack(self, M._on_mail_data_update))
  self:add_lua_listener(lua_event_module.event_type.letter_update, pack(self, M._on_letter_data_update))
  self:add_evt_listener(EventID.OnWebViewPageClose, pack(self, M._on_web_view_page_close))
  self:add_evt_listener(EventID.OnApplicationFocus, pack(self, M._on_application_focus))
  self:add_evt_listener(EventID.onAfterLanguageChange, pack(self, M._refresh_current_tab))
  self:add_evt_listener(EventID.OnEmergencySwitchStateChanged, pack(self, M._on_emergency_switch_changed))
end

function M:on_create()
  base.on_create(self)
  self:set_ui_culling(self.rect_trans, 2)
  self:_add_btn_listener()
  self._on_item_select_cb = pack(self, M._on_mail_item_select)
end

function M:_add_btn_listener()
  self:bind_close_btn(self._btn_close)
  self:bind_callback(self._tog_mail_entry, function(is_on)
    if is_on then
      self:_on_tab_toggle_changed(mail_full_module.Source.Mail)
    end
  end)
  self:bind_callback(self._tog_letter_entry, function(is_on)
    if is_on then
      self:_on_tab_toggle_changed(mail_full_module.Source.Letter)
    end
  end)
  self:bind_callback(self._btn_help, pack(self, M._on_btn_help))
  self:bind_callback(self._btn_claim, pack(self, M._on_btn_claim))
  self:bind_callback(self._btn_delete, pack(self, M._on_btn_delete))
  self:bind_callback(self._btn_claim_all, pack(self, M._on_btn_claim_all))
  self:bind_callback(self._btn_delete_read, pack(self, M._on_btn_delete_read))
  self:bind_callback(self._btn_web_link, pack(self, M._on_click_web_link))
  self:bind_callback(self._btn_photo, pack(self, M._on_click_photo))
end

function M:_on_btn_help()
  UIManagerInstance:open("UI/CommonUI/IntroductionDialog", MAIL_INTRODUCTION_CONTENT_ID)
end

function M:on_disable()
  base.on_disable(self)
  self:_clear_pending_claims()
  self:_clear_letter_photo()
  self:_unlock_url_input()
  self._scroll_mail:ClearBeforeDispose()
  self._scroll_reward:ClearBeforeDispose()
end

function M:on_enable()
  base.on_enable(self)
  self._select_vm_index = nil
  self:_clear_pending_claims()
  self._letter_bg_path = nil
  self._entry_source = self._extra_data and self._extra_data.entry_source or mail_full_module.Source.Mail
  self:_refresh_mail_tab_visible()
  self:_apply_tab(self:_pick_tab())
  mails_module:fetch_all_mails_req()
end

function M:exit_anim_call_back()
  base.exit_anim_call_back(self)
  if self._extra_data and self._extra_data.entry_source == mail_full_module.Source.Mail then
    UINavigatorIns.visible_phone_page(true)
  end
end

function M:_close_ui(guid)
  if self.guid == guid then
    return
  end
  self:close_self()
end

function M:_on_mail_data_update()
  local need_refresh = self:_check_pending_claims()
  if self._tab == mail_full_module.Source.Mail or need_refresh then
    self:_refresh_current_tab()
  end
  self:_refresh_tab_red_points()
end

function M:_on_letter_data_update()
  local need_refresh = self:_check_pending_claims()
  if self._tab == mail_full_module.Source.Letter or need_refresh then
    self:_refresh_current_tab()
  end
  self:_refresh_tab_red_points()
end

function M:_pick_tab()
  if mails_module:is_mail_blocked() then
    return mail_full_module.Source.Letter
  end
  local mail_type, mail_latest = mail_full_module:get_new_mail_summary(mail_full_module.Source.Mail)
  local letter_type, letter_latest = mail_full_module:get_new_mail_summary(mail_full_module.Source.Letter)
  local mail_has_new = mail_type ~= RedPointType.None
  local letter_has_new = letter_type ~= RedPointType.None
  if mail_has_new and letter_has_new then
    return mail_latest < letter_latest and mail_full_module.Source.Letter or mail_full_module.Source.Mail
  end
  if mail_has_new then
    return mail_full_module.Source.Mail
  end
  if letter_has_new then
    return mail_full_module.Source.Letter
  end
  return self._entry_source == mail_full_module.Source.Letter and mail_full_module.Source.Letter or mail_full_module.Source.Mail
end

function M:_apply_tab(tab)
  self._is_applying_tab_programmatically = true
  if tab == mail_full_module.Source.Letter then
    self._tog_letter_entry.isOn = true
  else
    self._tog_mail_entry.isOn = true
  end
  self._is_applying_tab_programmatically = false
  self._tab = tab
  self._select_vm_index = nil
  self._rebuild_order = true
  self._reselect_first_unread = false
  self._scroll_to_select = true
  self:_refresh_current_tab()
  self:_refresh_tab_red_points()
end

function M:_on_tab_toggle_changed(tab)
  if self._is_applying_tab_programmatically then
    return
  end
  if tab == mail_full_module.Source.Mail and mails_module:try_block_mail_with_tip() then
    self:_apply_tab(mail_full_module.Source.Letter)
    return
  end
  self:_apply_tab(tab)
end

function M:_refresh_mail_tab_visible()
  UIUtil.set_active(self._tog_mail_entry, not mails_module:is_mail_entry_hidden())
end

function M:_refresh_tab_red_points()
  local mail_red_point_type = mail_full_module:get_new_mail_summary(mail_full_module.Source.Mail)
  local letter_red_point_type = mail_full_module:get_new_mail_summary(mail_full_module.Source.Letter)
  self._red_point_mail:ShowRedPoint(mail_red_point_type)
  self._red_point_letter:ShowRedPoint(letter_red_point_type)
end

function M:_get_vms_for_current_tab()
  if self._tab == mail_full_module.Source.Letter then
    return mail_full_module:get_letter_vms()
  end
  return mail_full_module:get_mail_vms()
end

function M:get_selected_vm()
  local index = self._select_vm_index
  return index ~= nil and self._show_vms[index] or nil
end

function M:_rebuild_show_vms()
  local prev_select = self:get_selected_vm()
  local old_keys = self._order_keys
  local vms = self:_get_vms_for_current_tab()
  local vm_map = {}
  for _, vm in ipairs(vms) do
    vm_map[vm.key] = vm
  end
  local show_vms
  if self._rebuild_order or old_keys == nil then
    self._rebuild_order = false
    table.sort(vms, _vm_less)
    show_vms = vms
  else
    show_vms = {}
    for _, key in ipairs(old_keys) do
      local vm = vm_map[key]
      if vm ~= nil then
        table.insert(show_vms, vm)
      end
    end
    local new_vms = {}
    for _, vm in ipairs(vms) do
      if not self._order_key_set[vm.key] then
        table.insert(new_vms, vm)
      end
    end
    table.sort(new_vms, _vm_less)
    for _, vm in ipairs(new_vms) do
      _insert_by_order(show_vms, vm)
    end
  end
  local order_keys, order_key_set = {}, {}
  for index, vm in ipairs(show_vms) do
    order_keys[index] = vm.key
    order_key_set[vm.key] = true
  end
  self._order_keys = order_keys
  self._order_key_set = order_key_set
  self._show_vms = show_vms
  self._select_vm_index = nil
  if prev_select == nil then
    return nil
  end
  local select_key = _resolve_select_key(prev_select.key, old_keys, vm_map)
  return select_key ~= nil and {
    source = prev_select.source,
    key = select_key
  } or nil
end

function M:_locate_select(prev_select)
  if prev_select == nil then
    return
  end
  for index, vm in ipairs(self._show_vms) do
    if vm.source == prev_select.source and vm.key == prev_select.key then
      self._select_vm_index = index
      return
    end
  end
end

function M:_refresh_current_tab()
  local prev_select = self:_rebuild_show_vms()
  if self._reselect_first_unread then
    self._reselect_first_unread = false
    for index, vm in ipairs(self._show_vms) do
      if not vm.is_read then
        self._select_vm_index = index
        self._scroll_to_select = true
        break
      end
    end
  end
  if self._select_vm_index == nil then
    self:_locate_select(prev_select)
  end
  if self._select_vm_index == nil and #self._show_vms > 0 then
    self._select_vm_index = 1
  end
  local has_mail = #self._show_vms > 0
  self._state_group_mail_or_empty:SetState(has_mail and MAIL_STATE_HAS_MAIL or MAIL_STATE_EMPTY)
  self:_refresh_mail_list()
  self:_refresh_mail_num()
  self:_refresh_detail()
end

function M:_refresh_mail_list()
  local scroll_to_select = self._scroll_to_select
  self._scroll_to_select = false
  if is_null(self._scroll_mail) then
    return
  end
  self._scroll_mail:SetFrameLoadingSettings(true, 16)
  if self._is_scroll_loaded ~= true then
    self._scroll_mail:Init(pack(self, M._refresh_mail_item), #self._show_vms)
    self._is_scroll_loaded = true
  else
    self:_clear_mail_toggle_states()
    self._scroll_mail:ReLoad(pack(self, M._refresh_mail_item), #self._show_vms)
  end
  if scroll_to_select then
    self:_scroll_to_select_vm()
  end
end

function M:_scroll_to_select_vm()
  local index = self._select_vm_index
  if index == nil then
    return
  end
  self._scroll_mail:EnsureItemVisible(index - 1)
end

function M:_clear_mail_toggle_states()
  local group
  for _, item in pairs(self._mail_items) do
    local toggle = item._toggle
    if not_null(toggle) then
      if toggle.isActiveAndEnabled then
        group = group or toggle.group
      else
        toggle.isOnValue = false
      end
    end
  end
  if not_null(group) then
    group:SetAllTogglesOff(false)
  end
end

function M:_refresh_mail_item(trans, index)
  local vm = self._show_vms[index + 1]
  if vm == nil then
    UIUtil.set_active(trans, false)
    return
  end
  local instance_id = trans:GetInstanceID()
  local item = self._mail_items[instance_id]
  if item == nil then
    item = self:add_panel(mail_item_cls_name, trans)
    self._mail_items[instance_id] = item
  end
  UIUtil.set_active(trans, true)
  local is_select = self._select_vm_index == index + 1
  item:refresh_item(vm, index + 1, is_select, self._on_item_select_cb)
end

function M:_refresh_mail_num()
  if self._tab == mail_full_module.Source.Letter then
    UIUtil.set_text_by_id(self._txt_mail_num, "InGameLetter_Title2", in_game_letter_module:get_all_letter_count(), in_game_letter_module:get_max_letter_num())
  else
    UIUtil.set_text_by_id(self._txt_mail_num, "InGameLetter_Title18", table.count(mails_module._mail_datas), 1000)
  end
end

function M:_on_mail_item_select(index)
  local vm = self._show_vms[index]
  if vm == nil then
    return
  end
  self._select_vm_index = index
  self:_refresh_detail()
end

function M:_refresh_detail()
  local vm = self:get_selected_vm()
  if vm == nil then
    self:_clear_letter_photo()
    self:_refresh_web_link(nil)
    self:_refresh_operate_buttons(nil)
    self._letter_bg_path = nil
    return
  end
  if not vm.is_read and not mail_full_module:vm_has_reward_not_taken(vm) then
    mail_full_module:mark_read({vm})
  end
  self:_refresh_detail_text(vm)
  self:_refresh_detail_time(vm)
  self:_refresh_rewards(vm)
  self:_refresh_web_link(vm)
  self:_refresh_operate_buttons(vm)
  self:_refresh_bg(vm)
end

function M:_refresh_detail_text(vm)
  if vm.source == mail_full_module.Source.Letter then
    UIUtil.set_text(self._txt_mail_page_title, vm.raw:get_letter_to_str())
    UIUtil.set_text(self._txt_npc_name, mail_full_module:get_letter_npc_name_text(vm))
    self._txt_common.text = vm.raw:get_letter_content()
  else
    UIUtil.set_text(self._txt_mail_page_title, vm.raw.text_data.title)
    UIUtil.set_text(self._txt_npc_name, vm.raw.text_data.sender)
    self._txt_common.text = M._strip_web_link_tag(mails_module:format_mail_content(vm.raw.text_data))
  end
end

function M._strip_web_link_tag(content)
  if not string.is_valid(content) then
    return content
  end
  return (string.gsub(content, WEB_LINK_PATTERN, ""))
end

function M:_refresh_detail_time(vm)
  local dt = TimeUtil.GetUtcDateTimeFromUnixTimeSeconds(vm.recv_time):ToLocalTime()
  UIUtil.set_text(self._txt_date_time, TextMapFormatUtil.FormatDateYMD(dt) .. " " .. string.format("%02d:%02d:%02d", dt.Hour, dt.Minute, dt.Second))
end

function M:_refresh_rewards(vm)
  local rewards = vm.rewards
  self:_refresh_letter_photo(vm)
  local reward_state
  if #rewards == 0 then
    reward_state = 2
  elseif self._letter_photo_key == nil then
    reward_state = 0
  else
    reward_state = self:_count_letter_photo_rewards(vm) > 1 and 3 or 1
  end
  self._state_group_reward:SetState(reward_state)
  self._show_rewards = group_rewards_for_display(rewards, "count")
  self._show_rewards_is_taken = vm.is_taken
  self._scroll_reward:Init(pack(self, M._refresh_reward_item), #self._show_rewards)
end

function M:_refresh_reward_item(trans, index)
  local reward = self._show_rewards[index + 1]
  if reward == nil then
    UIUtil.set_active(trans, false)
    return
  end
  local instance_id = trans:GetInstanceID()
  local item = self._reward_items[instance_id]
  if item == nil then
    item = self:add_panel(mail_reward_cls_name, trans)
    self._reward_items[instance_id] = item
  end
  UIUtil.set_active(trans, true)
  item:refresh_view(reward, self._show_rewards_is_taken)
end

function M:_find_letter_photo_reward(vm)
  if vm == nil or vm.source ~= mail_full_module.Source.Letter then
    return nil, nil, nil
  end
  local rewards = vm.raw and vm.raw.Rewards
  if is_null(rewards) then
    return nil, nil, nil
  end
  for _, reward in ipairs(rewards) do
    local photo_key = reward.PhotoKey
    if photo_key ~= nil and photo_key ~= "" then
      return reward.ItemConfigId, photo_key, reward.BirthdayTime
    end
  end
  return nil, nil, nil
end

function M:_count_letter_photo_rewards(vm)
  if vm == nil or vm.source ~= mail_full_module.Source.Letter then
    return 0
  end
  local rewards = vm.raw and vm.raw.Rewards
  if is_null(rewards) then
    return 0
  end
  local count = 0
  for _, reward in ipairs(rewards) do
    local photo_key = reward.PhotoKey
    if photo_key ~= nil and photo_key ~= "" then
      count = count + 1
    end
  end
  return count
end

function M:_refresh_letter_photo(vm)
  local item_id, photo_key, birthday_time = self:_find_letter_photo_reward(vm)
  if not item_id or not photo_key then
    self:_clear_letter_photo()
    return
  end
  self:_release_letter_photo()
  self._letter_photo_item_id = item_id
  self._letter_photo_key = photo_key
  self._letter_photo_birthday_time = birthday_time
  self:_load_letter_photo_thumb()
end

function M:_load_letter_photo_thumb()
  local photo_key = self._letter_photo_key
  if not string.is_valid(photo_key) or is_null(self._img_photo) then
    return
  end
  CsAlbumManagerUtil.PrepareTemporaryCloudPhotoForPreview(photo_key, function(success, photo_data)
    if not success or is_null(photo_data) or self._letter_photo_key ~= photo_key then
      if not_null(photo_data) then
        CsAlbumManagerUtil.ReleaseTemporaryCloudPhotoForPreview(photo_data)
      end
      return
    end
    self:_release_letter_photo()
    self._letter_photo_data = photo_data
    if not_null(photo_data.photoThumbnailSprite) then
      UIUtil.set_image(self._img_photo, photo_data.photoThumbnailSprite, self:get_load_proxy())
      return
    end
    photo_data:LoadPhotoThumbnailTextureAsync(function(has_thumb)
      if self._letter_photo_key ~= photo_key or self._letter_photo_data ~= photo_data then
        return
      end
      if has_thumb and not_null(photo_data.photoThumbnailSprite) then
        UIUtil.set_image(self._img_photo, photo_data.photoThumbnailSprite, self:get_load_proxy())
      end
    end)
  end)
end

function M:_release_letter_photo()
  if not_null(self._letter_photo_data) then
    CsAlbumManagerUtil.ReleaseTemporaryCloudPhotoForPreview(self._letter_photo_data)
  end
  self._letter_photo_data = nil
end

function M:_clear_letter_photo()
  self:_release_letter_photo()
  self._letter_photo_key = nil
  self._letter_photo_item_id = nil
  self._letter_photo_birthday_time = nil
end

function M:_on_click_photo()
  if not self._letter_photo_item_id or not self._letter_photo_key then
    return
  end
  UIManagerInstance:open("UI/InGameLetter/PhotoFramePage", {
    item_id = self._letter_photo_item_id,
    photo_key = self._letter_photo_key,
    birthday_time = self._letter_photo_birthday_time
  })
end

function M:_refresh_bg(vm)
  self._state_group_page_bg:SetState(self._tab == mail_full_module.Source.Letter and PAGE_BG_STATE_HAS_ENVELOPE or PAGE_BG_STATE_NO_ENVELOPE)
  local bg_path = mail_full_module:get_letter_paper_bg(vm)
  if string.is_valid(bg_path) and bg_path ~= self._letter_bg_path then
    self._letter_bg_path = bg_path
    UIUtil.set_image(self._img_letter_bg, bg_path, self:get_load_proxy())
  end
end

function M:_refresh_web_link(vm)
  if vm == nil or vm.source ~= mail_full_module.Source.Mail then
    self._current_web_link_url = nil
    UIUtil.set_active(self._btn_web_link, false)
    return
  end
  local content = mails_module:format_mail_content(vm.raw.text_data)
  local url, link_text = string.match(content, WEB_LINK_PATTERN)
  if not string.is_valid(url) then
    self._current_web_link_url = nil
    UIUtil.set_active(self._btn_web_link, false)
    return
  end
  self._current_web_link_url = url
  UIUtil.set_active(self._btn_web_link, true)
  UIUtil.set_text(self._txt_web_link, link_text)
end

function M:_on_click_web_link()
  local url = self._current_web_link_url
  if not string.is_valid(url) then
    return
  end
  if mails_module:try_block_mail_with_tip() then
    return
  end
  if string.find(url, "^external:") then
    local real_url = string.sub(url, #"external:" + 1)
    CsOpenURLUtil.OpenUrlExternal(real_url)
  else
    self:_lock_url_input()
    CsOpenURLUtil.OpenUrl(url)
  end
end

function M:_on_web_view_page_close()
  self:_unlock_url_input()
end

function M:_on_application_focus(has_focus)
  if not has_focus then
    return
  end
  self:_unlock_url_input()
end

function M:_lock_url_input()
  self._is_url_input_locked = true
  InputManagerIns:lock_input(input_lock_from.Common)
end

function M:_unlock_url_input()
  if not self._is_url_input_locked then
    return
  end
  self._is_url_input_locked = false
  InputManagerIns:unlock_input(input_lock_from.Common)
end

function M:_refresh_operate_buttons(vm)
  local has_reward_not_taken = vm ~= nil and mail_full_module:vm_has_reward_not_taken(vm)
  UIUtil.set_active(self._btn_claim, has_reward_not_taken)
  UIUtil.set_active(self._btn_delete, vm ~= nil and not has_reward_not_taken)
end

function M:_on_btn_claim()
  local vm = self:get_selected_vm()
  if vm == nil or not mail_full_module:vm_has_reward_not_taken(vm) then
    return
  end
  if vm.source == mail_full_module.Source.Mail and mails_module:try_block_mail_with_tip() then
    return
  end
  self:_enqueue_pending_claims({vm})
  mail_full_module:mark_read({vm})
  mail_full_module:take_reward({vm})
end

function M:_on_btn_delete()
  local vm = self:get_selected_vm()
  if vm == nil then
    return
  end
  if mail_full_module:vm_has_reward_not_taken(vm) then
    return
  end
  if vm.source == mail_full_module.Source.Mail and mails_module:try_block_mail_with_tip() then
    return
  end
  local confirm_text_id = vm.source == mail_full_module.Source.Letter and "CONFIRM_DELETE_LETTER" or "CONFIRM_DELETE_MAIL"
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id(confirm_text_id), UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"), nil)
  popup:set_callbacks(function()
    mail_full_module:delete({vm})
    AudioManagerIns:play_sfx(WType.event.Play_ui_fb_mail_deleteMail)
  end)
  popup:show()
end

function M:_on_btn_claim_all()
  if self._tab == mail_full_module.Source.Mail and mails_module:try_block_mail_with_tip() then
    return
  end
  local reward_vms = mail_full_module:batch_claim_reward(self._tab)
  if #reward_vms == 0 then
    UIUtil.show_tips_by_text_id("Mail_Taken_Reward_No_Reward")
    return
  end
  self:_enqueue_pending_claims(reward_vms)
end

function M:_on_btn_delete_read()
  if self._tab == mail_full_module.Source.Mail and mails_module:try_block_mail_with_tip() then
    return
  end
  local deletable_vms = mail_full_module:get_deletable_read_vms(self._tab)
  if #deletable_vms == 0 then
    UIUtil.show_tips_by_text_id("NoMailCanDelete")
    return
  end
  local confirm_text_id = self._tab == mail_full_module.Source.Letter and "InGameLetter_Title17" or "CONFIRM_DELETE_READ_MAIL"
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id(confirm_text_id), UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"))
  local delete_source = self._tab
  popup:set_callbacks(function()
    if delete_source == mail_full_module.Source.Mail and mails_module:try_block_mail_with_tip() then
      return
    end
    mail_full_module:batch_delete_read(delete_source)
    AudioManagerIns:play_sfx(WType.event.Play_ui_fb_mail_deleteMail)
  end)
  popup:show()
end

function M:_on_emergency_switch_changed(evt)
  if evt == nil or evt.SwitchId ~= EMERGENCY_SWITCH_ID_CLOSE_MAIL then
    return
  end
  if evt.IsOn and self._tab == mail_full_module.Source.Mail then
    self:_apply_tab(mail_full_module.Source.Letter)
    return
  end
  self:_refresh_tab_red_points()
end

function M:_find_pending_claim(source, key)
  local index = self._pending_claim_index
  local source_index = index ~= nil and index[source] or nil
  return source_index ~= nil and source_index[key] or nil
end

function M:_enqueue_pending_claims(vms)
  self._pending_claims = self._pending_claims or {}
  self._pending_claim_index = self._pending_claim_index or {}
  for _, vm in ipairs(vms) do
    if vm ~= nil and self:_find_pending_claim(vm.source, vm.key) == nil then
      local items = {}
      for _, reward in ipairs(vm.rewards) do
        table.insert(items, {
          id = reward.id,
          num = reward.count
        })
      end
      local entry = {
        source = vm.source,
        key = vm.key,
        items = items,
        confirmed = false
      }
      table.insert(self._pending_claims, entry)
      local source_index = self._pending_claim_index[vm.source]
      if source_index == nil then
        source_index = {}
        self._pending_claim_index[vm.source] = source_index
      end
      source_index[vm.key] = entry
    end
  end
  local sel = self:get_selected_vm()
  self._claim_select_snapshot = sel ~= nil and {
    source = sel.source,
    key = sel.key
  } or nil
  self:_restart_pending_claim_timer()
end

function M:_build_pending_lookup_maps()
  local need_mail, need_letter = false, false
  for _, entry in ipairs(self._pending_claims) do
    if not entry.confirmed then
      if entry.source == mail_full_module.Source.Letter then
        need_letter = true
      else
        need_mail = true
      end
    end
  end
  
  local function to_map(vms)
    local map = {}
    for _, vm in ipairs(vms) do
      map[vm.key] = vm
    end
    return map
  end
  
  return need_mail and to_map(mail_full_module:get_mail_vms()) or nil, need_letter and to_map(mail_full_module:get_letter_vms()) or nil
end

function M:_check_pending_claims()
  if self._pending_claims == nil then
    return false
  end
  local mail_map, letter_map = self:_build_pending_lookup_maps()
  local has_unconfirmed = false
  for _, entry in ipairs(self._pending_claims) do
    if not entry.confirmed then
      local map = entry.source == mail_full_module.Source.Letter and letter_map or mail_map
      local vm = map ~= nil and map[entry.key] or nil
      if vm == nil then
        Logger.LogWarning("[MailFullPage] pending claim vanished, source:" .. tostring(entry.source) .. " key:" .. tostring(entry.key))
        entry.confirmed = true
      elseif vm.is_taken then
        entry.confirmed = true
      else
        has_unconfirmed = true
      end
    end
  end
  if has_unconfirmed then
    return false
  end
  return self:_flush_pending_claims()
end

function M:_flush_pending_claims()
  local pending = self._pending_claims
  if pending == nil then
    return false
  end
  local items = {}
  local has_confirmed_in_tab = false
  for _, entry in ipairs(pending) do
    if entry.confirmed then
      if entry.source == self._tab then
        has_confirmed_in_tab = true
      end
      for _, item in ipairs(entry.items) do
        table.insert(items, item)
      end
    end
  end
  local need_reselect = has_confirmed_in_tab and self:_is_select_unchanged_since_claim()
  self:_clear_pending_claims()
  if need_reselect then
    self._reselect_first_unread = true
  end
  if 0 < #items then
    self._rebuild_order = true
    common_ui_module:show_reward_dialog(nil, nil, group_rewards_for_display(items, "num"))
  end
  return need_reselect or 0 < #items
end

function M:_is_select_unchanged_since_claim()
  local snapshot = self._claim_select_snapshot
  local sel = self:get_selected_vm()
  if snapshot == nil or sel == nil or snapshot.source ~= self._tab then
    return false
  end
  return sel.source == snapshot.source and sel.key == snapshot.key
end

function M:_clear_pending_claims()
  if self._pending_claim_timer ~= nil then
    CsTimerManagerUtil.StopTimer(self._pending_claim_timer)
    self._pending_claim_timer = nil
  end
  self._pending_claims = nil
  self._pending_claim_index = nil
  self._claim_select_snapshot = nil
  self._reselect_first_unread = false
end

function M:_restart_pending_claim_timer()
  if self._pending_claim_timer ~= nil then
    CsTimerManagerUtil.StopTimer(self._pending_claim_timer)
  end
  self._pending_claim_seq = self._pending_claim_seq + 1
  local seq = self._pending_claim_seq
  self._pending_claim_timer = CsTimerManagerUtil.StartTimer(PENDING_CLAIM_TIMEOUT_SECONDS, function()
    self:_on_pending_claim_timeout(seq)
  end)
end

function M:_on_pending_claim_timeout(seq)
  if seq ~= self._pending_claim_seq or self._pending_claims == nil then
    return
  end
  self._pending_claim_timer = nil
  Logger.LogWarning("[MailFullPage] pending claim timeout, flush confirmed only.")
  if self:_flush_pending_claims() then
    self:_refresh_current_tab()
  end
end

return M
