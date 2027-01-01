local M = G.Class("StarNpcInfoTagPanel", G.UIPanel)
local base = G.UIPanel
local tag_item_cls = "UI/CompanionStarDetail/Info/StarNpcInfoTagItem"
local favor_item_cls = "UI/CompanionStarDetail/Info/StarNpcInfoFavorItem"
local tag_type = {
  favor = 1,
  hate = 2,
  ability = 3
}

function M:init()
  base.init(self)
  self.tag_items = {}
end

function M:on_create()
  base.on_create(self)
end

function M:on_enable()
  base.on_enable(self)
end

function M:show()
  base.show(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
end

function M:unregister_events()
  base.unregister_events(self)
end

function M:refresh(npc_id, label_cfg)
  self:_refresh_tag_info(label_cfg)
  self:_refresh_view_state(label_cfg)
  self:_refresh_tag_items(npc_id, label_cfg)
end

function M:_refresh_tag_info(label_cfg)
  if is_null(label_cfg) then
    return
  end
  UIUtil.set_text(self._txt_title, label_cfg.labelname)
  UIUtil.set_image(self._img_dot, label_cfg.labelicon, self:get_load_proxy())
end

function M:_refresh_view_state(label_cfg)
end

function M:_refresh_tag_items(npc_id, label_cfg)
  local tag_cfg_list = companion_star_module:get_tag_list_by_label(npc_id, label_cfg.labelemotion)
  if tag_cfg_list == nil or #tag_cfg_list == 0 then
    self:set_active(false)
    return
  end
  local count = 0
  local tag_t = self:_get_tag_type_by_label(label_cfg.labelemotion)
  local tag_obj, tag_parent = self:_get_tag_obj_and_parent_by_tag_type(tag_t)
  if tag_cfg_list then
    for i, cfg in ipairs(tag_cfg_list) do
      if cfg then
        count = count + 1
        if count > #self.tag_items then
          local obj = UIUtil.load_prefab_set_parent(tag_obj, tag_parent)
          local item = self:add_panel(tag_item_cls, obj)
          item:set_type(tag_t)
          table.insert(self.tag_items, item)
        end
        local item = self.tag_items[count]
        if item then
          item:set_active(true)
          item:refresh(cfg)
        end
      end
    end
  end
  if count < #self.tag_items then
    for i = count + 1, #self.tag_items do
      self.tag_items[i]:set_active(false)
    end
  end
  if not_null(self._obj_like_nothing) then
    UIUtil.set_active(self._obj_like_nothing, count == 0)
  end
  LayoutRebuilder.ForceRebuildLayoutImmediate(tag_parent.transform)
  LayoutRebuilder.ForceRebuildLayoutImmediate(self.trans)
end

function M:_get_tag_type_by_label(cfg_label)
  if cfg_label == 1 or cfg_label == 2 then
    return tag_type.favor
  elseif cfg_label == 4 then
    return tag_type.hate
  else
    return tag_type.ability
  end
end

function M:_get_tag_obj_and_parent_by_tag_type(tag_t)
  if tag_t == tag_type.ability then
    UIUtil.set_active(self._trans_ability_tag_group, true)
    UIUtil.set_active(self._trans_ability_tag, false)
    UIUtil.set_active(self._trans_tag_group, false)
    return self._trans_ability_tag, self._trans_ability_tag_group
  else
    UIUtil.set_active(self._trans_ability_tag_group, false)
    UIUtil.set_active(self._trans_tag_group, true)
    UIUtil.set_active(self._trans_tag, false)
    return self._trans_tag, self._trans_tag_group
  end
end

return M
