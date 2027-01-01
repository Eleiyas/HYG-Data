local cell_cls = "UI/CommonUI/SearchFilter/CommonSearchDropdownCell"
local M = G.Class("CommonSearchDropdownPanel", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self._cells = {}
  self._on_select_callback = nil
  self._list_root = nil
  self._item_template = nil
end

function M:on_create()
  base.on_create(self)
  self._list_root = not_null(self._trans_history_list) and self._trans_history_list or self._trans_list
  self._item_template = not_null(self._trans_history_item) and self._trans_history_item or self._trans_item
  UIUtil.set_active(self._item_template, false)
end

function M:set_on_select(callback)
  self._on_select_callback = callback
end

function M:refresh(text_list, keyword)
  text_list = text_list or {}
  local count = #text_list
  for i = 1, count do
    local cell = self:_get_or_create_cell(i)
    if cell ~= nil then
      cell:refresh(text_list[i], keyword, i == count, pack(self, M._on_cell_click))
    end
  end
  for i = count + 1, #self._cells do
    self._cells[i]:set_active(false)
  end
end

function M:_get_or_create_cell(index)
  if self._cells[index] ~= nil then
    return self._cells[index]
  end
  if is_null(self._item_template) or is_null(self._list_root) then
    return nil
  end
  local go = UIUtil.load_prefab_set_parent(self._item_template.gameObject, self._list_root)
  local cell = self:add_panel(cell_cls, go)
  self._cells[index] = cell
  return cell
end

function M:_on_cell_click(text)
  if self._on_select_callback then
    self._on_select_callback(text)
  end
end

return M
