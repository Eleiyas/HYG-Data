local M = G.Class("NetInfoPage", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/NetState/NetInfoDialog"
  self.config.type = EUIType.Tip
end

function M:on_create()
  base.on_create(self)
  self:bind_callback(self._yes_button, pack(self, M._press_yes))
  self:bind_callback(self._no_button, pack(self, M._press_no))
  self:bind_callback(self._close_button, pack(self, M._press_close))
end

function M:_press_yes()
  if not is_null(self._yes_cb) then
    self._yes_cb()
  end
  self:close_self()
end

function M:_press_no()
  if not is_null(self._no_cb) then
    self._no_cb()
  end
  self:close_self()
end

function M:_press_close()
  if not is_null(self._close_cb) then
    self._close_cb()
  end
  self:close_self()
end

function M:on_enable()
  base.on_enable(self)
  self._yes_cb = nil
  self._no_cb = nil
  self._close_cb = nil
  local info_pack = self._extra_data
  if info_pack then
    UIUtil.set_active(self._close_button, info_pack.closeCb ~= nil)
    self:_set_text(self._info_text, self._info_text, info_pack.msg)
    self:_set_text(self._yes_button, self._yes_text, info_pack.yesTxt)
    self:_set_text(self._no_button, self._no_text, info_pack.noTxt)
    self._yes_cb = info_pack.yesCb
    self._no_cb = info_pack.noCb
    self._close_cb = info_pack.closeCb
  else
    UIUtil.set_active(self._info_text, false)
    UIUtil.set_active(self._yes_button, false)
    UIUtil.set_active(self._no_button, false)
    UIUtil.set_active(self._close_button, true)
  end
  LayoutRebuilder.ForceRebuildLayoutImmediate(self._text_rectTran)
  self._scroll_view.verticalNormalizedPosition = 1
end

function M:_set_text(obj, text, txt)
  if is_null(txt) then
    UIUtil.set_active(obj, false)
  else
    UIUtil.set_active(obj, true)
    UIUtil.set_text(text, txt)
  end
end

function M:on_disable()
  base.on_disable(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

return M
