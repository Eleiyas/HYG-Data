local M = G.Class("CommonFilterGroup", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self._items = {}
end

function M:refresh(args)
  local group_data = args.data
  self._key = group_data.key
  self._is_multi = args.is_multi == true
  if string.is_valid(group_data.title_text_id) then
    UIUtil.set_text_by_id(self._txt_title_root, group_data.title_text_id)
  else
    UIUtil.set_text(self._txt_title_root, group_data.title or "")
  end
  local selected = args.selected or {}
  for _, item_data in ipairs(group_data.items or {}) do
    local go = GameObject.Instantiate(args.template, self._trans_root)
    UIUtil.set_active(go, true)
    local item = self:add_panel(args.item_cls, go.transform)
    item:refresh(item_data, selected[item_data.key] == true, pack(self, M._on_item_change))
    table.insert(self._items, item)
  end
end

function M:_on_item_change(changed_item, is_on)
  if not is_on or self._is_multi then
    return
  end
  for _, item in ipairs(self._items) do
    if item ~= changed_item then
      item:set_on(false)
    end
  end
end

function M:get_key()
  return self._key
end

function M:get_selected()
  local selected = {}
  for _, item in ipairs(self._items) do
    if item:is_on() then
      selected[item:get_key()] = true
    end
  end
  return selected
end

function M:reset()
  for _, item in ipairs(self._items) do
    item:set_on(false)
  end
end

return M
