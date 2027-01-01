local M = G.Class("MuseumAnswerOptionItem", G.UIPanel)
local base = G.UIPanel
local STATE_NORMAL = 0
local STATE_CORRECT = 1
local STATE_WRONG = 2

function M:init()
  base.init(self)
  self._option_id = nil
  self._answer_token = 0
end

function M:on_create()
  base.on_create(self)
  self:bind_callback(self._tog_option, pack(self, M._on_tog_option_changed))
end

function M:_on_tog_option_changed(is_on)
  if not_null(self._tog_option) then
    self._tog_option:SetIsOnWithoutNotify(false)
  end
  if not is_on or self._option_id == nil then
    return
  end
  if self._lock_answer ~= nil and not self._lock_answer() then
    return
  end
  self:_send_answer()
end

function M:abort_answer()
  self._answer_token = self._answer_token + 1
end

function M:_set_state(state)
  if not_null(self._state_group_option) then
    self._state_group_option:SetState(state)
  end
end

function M:refresh(item_data)
  self._answer_token = self._answer_token + 1
  self._option_id = item_data.option_id
  self._lock_answer = item_data.lock_answer
  self._unlock_answer = item_data.unlock_answer
  self._on_answered = item_data.on_answered
  UIUtil.set_text(self._txt_content_dynamic, item_data.content or "")
  if not_null(self._tog_option) then
    self._tog_option:SetIsOnWithoutNotify(false)
  end
  self:_set_state(STATE_NORMAL)
end

function M:_send_answer()
  local token = self._answer_token
  local req = CS.Proto.GalleryRiddleAnswerReq()
  req.SelectOptionId = self._option_id
  NetHandlerIns.net_handler:Send(req, function(rsp)
    if token ~= self._answer_token then
      return
    end
    if is_null(rsp) or rsp.Retcode ~= 0 then
      if self._unlock_answer ~= nil then
        self._unlock_answer()
      end
      return
    end
    self:_set_state(rsp.IsCorrect and STATE_CORRECT or STATE_WRONG)
    if self._on_answered ~= nil then
      self._on_answered(rsp.IsCorrect)
    end
  end, typeof(CS.Proto.GalleryRiddleAnswerRsp), false)
end

return M
