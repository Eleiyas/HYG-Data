local M = G.Class("LittleCornerTagChooseGroupItem", G.UIPanel)
local base = G.UIPanel
local tag_item_cls = "UI/LittleCorner/LittleCornerTagChooseGroupTagItem"

function M:init()
  base.init(self)
  self._txt_title = nil
  self._txt_group_title = nil
  self._list_item_binder = nil
  self._tag_item_pools = {}
end

function M:on_create()
  base.on_create(self)
end

function M:on_open()
  base.on_open(self)
  self:_refresh_ui()
end

function M:_refresh_ui()
  local data = self:get_extra_data()
  if not data then
    return
  end
  local group_cfg = data.group_cfg
  local dialog = data.dialog
  UIUtil.set_text(self._txt_group_title, group_cfg.title)
  local tag_ids = data.tag_ids or little_corner_module:get_available_tags_in_group(group_cfg)
  local template = little_corner_module.tag_item_template
  local kind = little_corner_module:is_activity_tag_group(group_cfg) and template.icon or template.normal
  local used_count = {}
  for _, tag_id in ipairs(tag_ids) do
    local pool = self._tag_item_pools[kind]
    if not pool then
      pool = {}
      self._tag_item_pools[kind] = pool
    end
    local idx = (used_count[kind] or 0) + 1
    used_count[kind] = idx
    local item = pool[idx]
    if not item then
      local obj = self._list_item_binder:AddItem(kind)
      if not_null(obj) then
        item = self:add_panel(tag_item_cls, obj, {
          tag_id = tag_id,
          group_cfg = group_cfg,
          dialog = dialog
        })
        pool[idx] = item
        UIUtil.set_active(obj, true)
      end
    else
      item:set_extra_data({
        tag_id = tag_id,
        group_cfg = group_cfg,
        dialog = dialog
      })
      item:force_refresh()
      UIUtil.set_active(item.game_obj, true)
    end
    if item and not_null(item.game_obj) then
      item.game_obj.transform:SetAsLastSibling()
    end
  end
  for kind, pool in pairs(self._tag_item_pools) do
    for i = (used_count[kind] or 0) + 1, #pool do
      if pool[i] then
        UIUtil.set_active(pool[i].game_obj, false)
      end
    end
  end
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_close()
  base.on_close(self)
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
end

return M
