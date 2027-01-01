local cell_state = {normal = 0, last = 1}
local M = G.Class("CommonSearchDropdownCell", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self._text = ""
  self._on_click_callback = nil
end

function M:on_create()
  base.on_create(self)
  if not_null(self._btn_cell) then
    self:bind_callback(self._btn_cell, pack(self, M._on_btn_cell_click))
  end
end

function M:refresh(text, keyword, is_last, on_click)
  self._text = text or ""
  self._on_click_callback = on_click
  UIUtil.set_text(self._txt_cell, self:_highlight_text(self._text, keyword))
  if not_null(self._state_cell) then
    self._state_cell:SetState(is_last and cell_state.last or cell_state.normal)
  end
  self:set_active(string.is_valid(self._text))
end

function M:_highlight_text(text, keyword)
  if not string.is_valid(keyword) then
    return text
  end
  local start_index, end_index = string.find(string.lower(text), string.lower(keyword), 1, true)
  if start_index == nil or end_index == nil then
    return text
  end
  return string.sub(text, 1, start_index - 1) .. "<color=#FFD700>" .. string.sub(text, start_index, end_index) .. "</color>" .. string.sub(text, end_index + 1)
end

function M:_on_btn_cell_click()
  if self._on_click_callback then
    self._on_click_callback(self._text)
  end
end

return M
