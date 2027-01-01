local M = G.Class("NpcImpressionHallRewardDialog", G.UIWindow)
local base = G.UIWindow
local PREFAB_PATH = "UI/BattlePass/NpcImpressionHallRewardDialog"
local ITEM_CLS = item_module.item_v2_panel_cls_name

function M:init()
  base.init(self)
  self.config.prefab_path = PREFAB_PATH
  self.config.type = EUIType.Dialog
  self._items = {}
  self._item_panels = {}
  self._on_close = nil
  self._bg_btn = nil
  self._obj_item = nil
  self._scroll_rect = nil
  self._trans_content = nil
end

function M:on_create()
  base.on_create(self)
  self:bind_callback(self._bg_btn, pack(self, M.close_self))
  UIUtil.set_active(self._obj_item, false)
end

function M:on_enable()
  base.on_enable(self)
  local data = self:get_extra_data() or {}
  self._items = data.items or {}
  self._on_close = data.on_close
  self:_refresh_items()
  if not_null(self._scroll_rect) then
    self._scroll_rect.horizontalNormalizedPosition = 0
  end
end

function M:on_close()
  base.on_close(self)
  local on_close = self._on_close
  self._on_close = nil
  if on_close then
    on_close()
  end
end

function M:on_destroy()
  self._on_close = nil
  self._item_panels = {}
  self._items = {}
  base.on_destroy(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._bg_btn)
end

function M:_refresh_items()
  if is_null(self._obj_item) or is_null(self._trans_content) then
    return
  end
  for i, item in ipairs(self._items) do
    local panel = self._item_panels[i]
    if panel == nil then
      panel = self:_create_item_panel()
      self._item_panels[i] = panel
    end
    panel:set_active(true)
    panel:set_item_data(item.id, item.num)
    panel:set_addition(item.show_addition == true)
  end
  for i = #self._items + 1, #self._item_panels do
    self._item_panels[i]:set_active(false)
  end
end

function M:_create_item_panel()
  local obj = GameObject.Instantiate(self._obj_item, self._trans_content)
  local panel = self:add_panel(ITEM_CLS, obj.transform)
  self:bind_callback(panel:get_btn(), function()
    local cfg_id = panel:get_cfg_id()
    if cfg_id and 0 < cfg_id then
      item_module:open_item_info_dialog(cfg_id, back_bag_module:get_coin_or_item_num(cfg_id))
    end
  end)
  return panel
end

return M
