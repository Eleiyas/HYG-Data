local M = G.Class("GetItemCommonDialog", G.UIWindow)
local base = G.UIWindow
local item_v2_cls = item_module.item_v2_panel_cls_name
local default_title_text_id = "TVShopping_btn_15"
local default_tip_text_id = "DonateResultPage_Txt_Click_5"
local line_state = {
  one = 0,
  two = 1,
  multi = 2
}

local function resolve_entry(entry)
  if entry == nil then
    return nil, nil, nil
  end
  if entry.ConFigID ~= nil then
    return entry.ConFigID, entry.Count, entry
  end
  return entry.id, entry.num, entry.server_data
end

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Item/GetItemCommonDialog"
  self.config.type = EUIType.Dialog
  self._is_init = true
  self._tbl_items = nil
  self._lst_items = nil
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_open()
  base.on_open(self)
end

function M:on_enable()
  base.on_enable(self)
  local data = self:get_extra_data() or {}
  self:_refresh_data(data)
  self:_refresh_title(data)
  self:_refresh_icon(data)
  self:_refresh_tip(data)
  self:_refresh_ui()
end

function M:on_disable()
  base.on_disable(self)
  lua_event_module:send_event(lua_event_module.event_type.close_get_item_common_dialog)
end

function M:on_before_close()
  base.on_before_close(self)
  if self._callback then
    local callback = self._callback
    self._callback = nil
    callback()
  end
end

function M:on_close()
  base.on_close(self)
  if self._after_close_callback then
    local callback = self._after_close_callback
    self._after_close_callback = nil
    callback()
  end
end

function M:on_destroy()
  base.on_destroy(self)
  if self._tbl_items then
    for _, cls in pairs(self._tbl_items) do
      if not_null(cls) and not_null(cls.game_obj) then
        self:remove_panel(cls)
      end
    end
  end
  self._tbl_items = nil
  self._lst_items = nil
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_ui_listener()
  self:bind_close_btn(self._btn_close)
end

function M:_refresh_data(data)
  self._lst_items = data and data.items or {}
  self._callback = data and data.callback
  self._after_close_callback = data and data.after_close_callback
end

function M:_refresh_title(data)
  if is_null(self._txt_title) then
    return
  end
  if string.is_valid(data.title_text_id) then
    UIUtil.set_text_by_id(self._txt_title, data.title_text_id)
  elseif string.is_valid(data.title) then
    UIUtil.set_text(self._txt_title, data.title)
  else
    UIUtil.set_text_by_id(self._txt_title, default_title_text_id)
  end
end

function M:_refresh_icon(data)
  local has_icon = string.is_valid(data.icon)
  if not is_null(self._img_icon_default) then
    UIUtil.set_active(self._img_icon_default, not has_icon)
  end
  if is_null(self._img_icon_dynamic) then
    return
  end
  UIUtil.set_active(self._img_icon_dynamic, has_icon)
  if has_icon then
    UIUtil.set_image(self._img_icon_dynamic, data.icon, self:get_load_proxy())
  end
end

function M:_refresh_tip(data)
  if is_null(self._txt_continue) then
    return
  end
  if string.is_valid(data.tip_text_id) then
    UIUtil.set_text_by_id(self._txt_continue, data.tip_text_id)
  elseif string.is_valid(data.tip) then
    UIUtil.set_text(self._txt_continue, data.tip)
  else
    UIUtil.set_text_by_id(self._txt_continue, default_tip_text_id)
  end
end

function M:_refresh_ui()
  local count = #self._lst_items
  if self._is_init then
    self._tbl_items = {}
    self._grid_scroller:Init(pack(self, M._refresh_item), count)
    self._is_init = false
  else
    self._grid_scroller:MoveTo(0)
    self._grid_scroller:ReLoad(pack(self, M._refresh_item), count)
  end
  self:_refresh_line_state(count)
end

function M:_refresh_line_state(count)
  if is_null(self._state_group_line) then
    return
  end
  local col = math.max(1, self._grid_scroller.Col)
  local rows = math.ceil(count / col)
  local state = line_state.multi
  if rows <= 1 then
    state = line_state.one
  elseif rows == 2 then
    state = line_state.two
  end
  if not is_null(self._scroll_grid) then
    LayoutRebuilder.ForceRebuildLayoutImmediate(self._scroll_grid.transform)
    self._scroll_grid:UpdateVerticalScroll()
  end
  self._state_group_line:SetState(state)
  if not is_null(self._scroll_grid) and not is_null(self._scroll_grid.verticalScrollbar) then
    self._scroll_grid.verticalScrollbar:SetValueWithoutNotify(self._scroll_grid.verticalNormalizedPosition)
  end
end

function M:_refresh_item(trans, index)
  index = index + 1
  local instance_id = trans:GetInstanceID()
  local cls = self._tbl_items[instance_id]
  if cls == nil then
    cls = self:add_panel(item_v2_cls, trans)
    self._tbl_items[instance_id] = cls
    self:bind_callback(cls:get_btn(), function()
      local cfg_id, _, server_data = resolve_entry(cls._bound_item_data)
      if cfg_id == nil then
        return
      end
      item_module:open_item_info_dialog(cfg_id, back_bag_module:get_item_num(cfg_id), server_data)
    end)
  end
  local item_data = self._lst_items[index]
  cls._bound_item_data = item_data
  local cfg_id, num, server_data = resolve_entry(item_data)
  if cfg_id then
    cls:set_active(true)
    cls:set_item_data(cfg_id, num, server_data)
    cls:set_addition(item_data.show_addition == true)
  else
    cls:set_active(false)
  end
end

return M
