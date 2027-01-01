local M = G.Class("OnlineQRCodeBgItem", G.UIBase)
local base = G.UIBase

function M:init()
  base.init(self)
  self._caret_visible = false
end

function M:refresh(char, show_caret)
  UIUtil.set_text(self._txt_code, char or "")
  show_caret = show_caret == true
  if self._caret_visible == show_caret then
    return
  end
  self._caret_visible = show_caret
  self:_stop_caret_blink()
  UIUtil.set_active(self._img_caret, show_caret)
  if show_caret then
    self._img_caret:SetColorA(1)
    self._caret_tween = DOTween.Sequence()
    self._caret_tween:AppendInterval(0.7)
    self._caret_tween:AppendCallback(function()
      self._img_caret:SetColorA(0)
    end)
    self._caret_tween:AppendInterval(0.5)
    self._caret_tween:AppendCallback(function()
      self._img_caret:SetColorA(1)
    end)
    self._caret_tween:SetLoops(-1, LoopType.Restart)
  end
end

function M:on_disable()
  self:_stop_caret_blink()
  self._caret_visible = false
  base.on_disable(self)
end

function M:_stop_caret_blink()
  if self._caret_tween then
    self._caret_tween:Kill(false)
    self._caret_tween = nil
  end
end

return M
