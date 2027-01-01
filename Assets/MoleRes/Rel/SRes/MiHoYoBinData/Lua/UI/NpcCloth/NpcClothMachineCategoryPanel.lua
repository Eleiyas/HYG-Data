local M = G.Class("NpcClothMachineCategoryPanel", G.UIPanel)
local base = G.UIPanel
local CATEGORY_ITEM_CLS = "UI/NpcCloth/NpcClothMachineCategoryItem"

function M:init()
  base.init(self)
  self._categories = {}
  self._context = {}
  self._category_items = {}
end

function M:refresh(categories, context, reset_position, force_reinit)
  self._categories = categories or {}
  self._context = context or self._context or {}
  self:_refresh_category_items()
end

function M:set_current_category(category_id, focus_item)
  self._context = self._context or {}
  if self._context.current_category_id == category_id then
    return
  end
  self._context.current_category_id = category_id
  self:_refresh_category_items()
end

function M:_get_template_and_parent()
  local template = self._trans_tab_item_template
  local parent = self._trans_tab_content
  if is_null(template) or is_null(parent) then
    return nil, nil
  end
  return template, parent
end

function M:_clear_cloned_items(template, parent)
  local to_destroy = {}
  for i = 0, parent.childCount - 1 do
    local child = parent:GetChild(i)
    if child ~= template then
      to_destroy[#to_destroy + 1] = child.gameObject
    end
  end
  for _, go in ipairs(to_destroy) do
    GameObject.Destroy(go)
  end
  self._category_items = {}
end

function M:_refresh_category_items()
  local template, parent = self:_get_template_and_parent()
  if is_null(template) or is_null(parent) then
    return
  end
  UIUtil.set_active(template, false)
  self:_clear_cloned_items(template, parent)
  local count = #self._categories
  for index = 1, count do
    local category = self._categories[index]
    local item = self._category_items[index]
    if is_null(item) then
      local go = UIUtil.load_prefab_set_parent(template, parent)
      item = self:add_panel(CATEGORY_ITEM_CLS, go.transform)
      self._category_items[index] = item
    end
    item:refresh(category, {
      current_category_id = self._context.current_category_id,
      on_click_category = pack(self, M._on_click_category)
    })
  end
end

function M:_on_click_category(category_id, category)
  if category and category.interactable == false then
    self:_refresh_category_items()
    return
  end
  self:set_current_category(category_id, false)
  if self._context and self._context.on_click_category then
    self._context.on_click_category(category_id, category)
  end
end

return M
