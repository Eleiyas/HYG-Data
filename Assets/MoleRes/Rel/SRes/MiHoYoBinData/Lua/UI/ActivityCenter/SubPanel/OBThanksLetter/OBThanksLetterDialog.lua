local M = G.Class("OBThanksLetterDialog", G.UIWindow)
local base = G.UIWindow
local OPEN_ANIM_NAME = "anim_activity_thanksletterdialog_open"
local letter_phase = {
  envelope_entering = 1,
  envelope_waiting = 2,
  opening = 3,
  letter = 4
}
local letter_state = {first_open = 0, reread = 1}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/MainActivity_y1/OBThanksLetter/OBThanksLetterDialog"
  self.config.type = EUIType.Dialog
  self._activity_id = 0
  self._is_reread = false
  self._preview = nil
  self._phase = letter_phase.envelope_entering
  self._reward_items = {}
end

function M:on_create()
  base.on_create(self)
  self:bind_callback(self._btn_open, pack(self, M._on_btn_open_click))
  self:bind_callback(self._btn_bg, pack(self, M._on_btn_bg_click))
  self:bind_callback(self._btn_confirm, pack(self, M._on_btn_confirm_click))
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.Back, M._on_back)
end

function M:on_enable()
  base.on_enable(self)
  local extra_data = self:get_extra_data() or {}
  self._activity_id = extra_data.activity_id or 0
  self._is_reread = extra_data.is_reread == true
  self._preview = extra_data.preview
  self._phase = letter_phase.envelope_entering
  self._state_group:SetState(self._is_reread and letter_state.reread or letter_state.first_open)
  UIUtil.set_active(self._btn_open, not self._is_reread)
  self:_refresh_letter_text()
  self:_refresh_rewards()
end

function M:play_enter_anim()
  if self._is_reread then
    self:_open_envelope()
    self:enter_anim_call_back()
    return
  end
  base.play_enter_anim(self)
end

function M:enter_anim_call_back()
  base.enter_anim_call_back(self)
  if self._phase == letter_phase.envelope_entering then
    self._phase = letter_phase.envelope_waiting
  end
end

function M:_refresh_letter_text()
  local mail_cfg_id = self._preview and self._preview.mail_cfg_id
  if mail_cfg_id == nil then
    local data = activity_center_module:get_mail_reward_data(self._activity_id)
    mail_cfg_id = data and data.MailCfgId
  end
  if mail_cfg_id ~= nil then
    local text_data = mails_module:normalize_mail_text_data({}, mail_cfg_id)
    if text_data.title ~= nil then
      UIUtil.set_text(self._txt_title, text_data.title)
    end
    if text_data.content ~= nil then
      UIUtil.set_text(self._txt_desc, mails_module:format_mail_content(text_data))
    end
  end
  self._scroll_view.verticalNormalizedPosition = 1
end

function M:_refresh_rewards()
  for i = #self._reward_items, 1, -1 do
    self:remove_panel(self._reward_items[i])
    self._reward_items[i] = nil
  end
  local reward_list = self._preview and self._preview.rewards or activity_center_module:get_mail_reward_list(self._activity_id) or {}
  if #reward_list > activity_center_module.ob_thanks_letter_reward_slot_count then
    Logger.LogWarning(string.format("[OBThanksLetterDialog] reward count %d exceeds %d slots, activity_id = %s", #reward_list, activity_center_module.ob_thanks_letter_reward_slot_count, tostring(self._activity_id)))
  end
  self._layout_items:ReLoad(function(trans, index)
    local entry = reward_list[index + 1]
    if entry == nil then
      UIUtil.set_active(trans, false)
      return
    end
    local item = self:add_panel(item_module.item_v2_panel_cls_name, trans)
    item:set_item_data(entry.item_id, entry.count)
    item:bind_item_info_btn(entry.item_id, nil, true)
    table.insert(self._reward_items, item)
  end)
end

function M:_open_envelope()
  self._phase = letter_phase.opening
  self:play_anim(OPEN_ANIM_NAME, function()
    self._phase = letter_phase.letter
  end)
end

function M:_can_close()
  if self._preview ~= nil then
    return true
  end
  if self._is_reread then
    return self._phase == letter_phase.letter
  end
  local data = activity_center_module:get_mail_reward_data(self._activity_id)
  return data == nil or data.IsTaken
end

function M:_on_back(action)
  action:handle()
  if self:_can_close() then
    self:close_self()
  end
end

function M:_on_btn_open_click()
  if self._phase ~= letter_phase.envelope_waiting then
    return
  end
  UIUtil.set_active(self._btn_open, false)
  self:_open_envelope()
end

function M:_on_btn_bg_click()
  if self:_can_close() then
    self:close_self()
  end
end

function M:_on_btn_confirm_click()
  if self:_can_close() then
    self:close_self()
    return
  end
  if self._phase ~= letter_phase.letter then
    return
  end
  local data = activity_center_module:get_mail_reward_data(self._activity_id)
  if data == nil or not data.CanClaim then
    return
  end
  local activity_id = self._activity_id
  self:close_self()
  data:RequestTakeReward(function()
    M._show_claimed_rewards(activity_id)
  end)
end

function M._show_claimed_rewards(activity_id)
  local data = activity_center_module:get_mail_reward_data(activity_id)
  if data == nil or not data.IsTaken then
    return
  end
  local items = {}
  for index = 0, data.LastClaimRewardCount - 1 do
    items[#items + 1] = {
      id = data:GetLastClaimRewardItemId(index),
      num = data:GetLastClaimRewardItemCount(index)
    }
  end
  data:ClearLastClaimRewards()
  if 0 < #items then
    common_ui_module:show_reward_dialog(nil, nil, items)
  end
end

return M
