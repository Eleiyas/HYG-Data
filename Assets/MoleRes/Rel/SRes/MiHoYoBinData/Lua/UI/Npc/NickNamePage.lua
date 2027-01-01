local M = G.Class("NickNamePage", G.UIWindow)
local base = G.UIWindow
local dialog_page_name = "UI/Npc/NpcNickNameConfirmDialog"
local max_name_length = 14

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Npc/NpcNickNamePage"
  self.config.type = EUIType.Page
end

function M:_bind_callbacks()
  self:bind_callback(self._btn_confirm, pack(self, M._confirm_nickname))
  self:bind_callback(self._btn_close, function()
    self:_close_ui(1)
  end)
  if not_null(self._btn_close_popup) then
    self:bind_callback(self._btn_close_popup, function()
      self:_close_ui(1)
    end)
  end
end

function M:bind_input_action()
  base.bind_input_action(self)
  if not_null(self._btn_close_popup) then
    self:bind_input_and_btn(ActionType.Act.Back, self._btn_close_popup)
  end
end

function M:_confirm_nickname()
  if self.pressed_confirm then
    return
  end
  self.pressed_confirm = true
  local extra_data = self:get_extra_data()
  local nickname = self._inputfield.text
  if self:_check_name(nickname) then
    if extra_data.doubleCheckDialog then
      UIManagerInstance:open(dialog_page_name, {
        nickname = nickname,
        confirm_callback = function()
          self:_check_and_cache_name(extra_data, nickname)
        end
      })
    else
      self:_check_and_cache_name(extra_data, nickname)
    end
  else
    self.pressed_confirm = false
  end
end

function M:_check_and_cache_name(extra_data, nickname)
  CsNpcGrowthModuleUtil.CacheCustomNickName(extra_data.configId, extra_data.poolType, nickname)
  if CsAIManagerUtil.AffairSystem then
    CsAIManagerUtil.AffairSystem:CheckNickName(extra_data.configId, function(code)
      if code then
        if code == 0 then
          self:_close_ui(0)
        elseif code == 136 then
          self.pressed_confirm = false
          UIUtil.show_tips_by_text_id("RetNicknameWordIllegal")
        else
          self.pressed_confirm = false
          UIUtil.show_tips_by_text_id("NickName_Check_Failed")
        end
      end
    end)
  else
    self:_close_ui(0)
  end
end

function M:_close_ui(failed)
  self:close_self()
  local extra_data = self:get_extra_data()
  if extra_data.callback then
    extra_data.callback(failed)
  end
end

function M:_check_name(name)
  return UIUtil.check_name_rule(name, max_name_length)
end

function M:on_create()
  base.on_create(self)
  self._inputfield.maxCharacters = max_name_length
  self._pure_digit_listener = UIUtil.bind_pure_digit_limit(self._inputfield)
  self:_bind_callbacks()
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  self._pressed = false
  self._set_name_successful = false
  self.pressed_confirm = false
  UIUtil.set_text_by_id(self._txt_title, "NPC_Favor_PlayerNickname")
  EventCenter.Broadcast(EventID.LuaSetOverheadHintShowState, false)
end

function M:on_disable()
  EventCenter.Broadcast(EventID.LuaSetOverheadHintShowState, true)
  base.on_disable(self)
end

function M:on_destroy()
  UIUtil.unbind_pure_digit_limit(self._inputfield, self._pure_digit_listener)
  self._pure_digit_listener = nil
  base.on_destroy(self)
end

return M
