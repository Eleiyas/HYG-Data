local M = G.Class("SortPanel", G.UIPanel)
local base = G.UIPanel
local FocusMachine = require("UI/UINavigation/FocusMachine")

function M:on_create()
  base.on_create(self)
  self._is_close = false
  self._all_sort_type_cls = nil
  self._on_sort_btn_call_back = nil
  self._all_sort_data = nil
  self._cur_index = 0
  self:_add_btn_listener()
  self:_init_focus_machine()
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_sort_type, function()
    self:_on_btn_sort_type_click()
  end)
  self:bind_callback(self._btn_close_sort_type, function()
    self:on_btn_close_sort_type_click()
  end)
  self:bind_callback(self._toggle_sequence_type, function(is_on)
    self:_on_sort_type_item_click(self._cur_index, true)
  end)
end

function M:_on_btn_sort_type_click()
  self._is_close = false
  self._rect_arrow:SetLocalScale(1, 1, 1)
  UIUtil.set_active(self._btn_close_sort_type, true)
  local sort_data = self._all_sort_data[self._cur_index]
  local cls = self._all_sort_type_cls[sort_data.sort_type]
  if cls and cls.toggle then
    self._tog_callback_from_code = true
    cls.toggle.isOn = true
    self._tog_callback_from_code = false
  end
  if self._focus_sm then
    self._focus_sm:fire("toggle_btn_sort_type")
  end
end

function M:on_btn_close_sort_type_click()
  if self._is_close then
    return
  end
  self._is_close = true
  self._rect_arrow:SetLocalScale(1, -1, 1)
  UIUtil.set_active(self._btn_close_sort_type, false)
  if self._focus_sm then
    self._focus_sm:fire("back")
  end
end

function M:_on_sort_type_item_click(index, is_update)
  if self._cur_index == index and not is_update then
    return
  end
  self._cur_index = index
  local sort_data = self._all_sort_data[self._cur_index]
  local cls = self._all_sort_type_cls[sort_data.sort_type]
  if cls == nil then
    return
  end
  self._trans_sort_type_select:SetParentAndReset(cls.trans_select_bg)
  self:_set_cur_sort_type_txt()
  local sequence_tog_is_on = false
  if not is_null(self._toggle_sequence_type) then
    sequence_tog_is_on = self._toggle_sequence_type.isOn
  end
  if self._on_sort_btn_call_back then
    self._on_sort_btn_call_back(sort_data.sort_type, sequence_tog_is_on)
  end
  self:on_btn_close_sort_type_click()
end

function M:refresh(sort_data, callback)
  self._is_close = false
  self._all_sort_data = sort_data
  self._on_sort_btn_call_back = callback
  self:_refresh_sort_type_ui()
  if self._focus_sm then
    self._focus_sm:refresh()
  end
end

function M:_refresh_sort_type_ui()
  if self._all_sort_data == nil or #self._all_sort_data <= 0 then
    return
  end
  if self._all_sort_type_cls == nil then
    self._all_sort_type_cls = {}
  end
  local trans
  self._cur_index = 1
  for i, v in ipairs(self._all_sort_data) do
    local cls = self._all_sort_type_cls[v.sort_type]
    if cls == nil then
      if i == 1 then
        trans = self._obj_sort_type_item.transform
      else
        trans = self._trans_sort_type_bg:AddChildFromPrefab(self._obj_sort_type_item.transform)
      end
      cls = item_module:init_sort_item(trans)
      if cls.btn then
        self:bind_callback(cls.btn, function()
          self:_on_sort_type_item_click(i, true)
          self:on_btn_close_sort_type_click()
        end)
      elseif cls.toggle then
        self:bind_callback(cls.toggle, function(is_on)
          if is_on and not self._tog_callback_from_code then
            self:_on_sort_type_item_click(i, true)
            self:on_btn_close_sort_type_click()
          end
        end)
      end
      self._all_sort_type_cls[v.sort_type] = cls
    end
    item_module:set_sort_item(cls, UIUtil.get_text_by_id(v.name))
  end
end

function M:_set_cur_sort_type_txt()
  local sort_data = self._all_sort_data[self._cur_index]
  if sort_data == nil then
    return
  end
  local txt_id = sort_data.name
  if self._txt_cur_sort_type ~= nil then
    UIUtil.set_text_by_id(self._txt_cur_sort_type, txt_id)
  end
end

function M:run_sort_click()
  self:_on_sort_type_item_click(self._cur_index, true)
end

function M:reset()
  self._cur_index = 1
end

function M:get_open_state()
  if self._is_close then
    return false
  end
  return not_null(self._btn_close_sort_type) and self._btn_close_sort_type.gameObject.activeInHierarchy
end

local NAVI_BUTTON = 0
local NAVI_LIST = 1
local CFG = {
  initial = "button",
  states = {
    button = {
      parents = {},
      locate = NAVI_BUTTON
    },
    list = {
      parents = {"button"},
      can_hold = function(S)
        return S.list_expanded
      end,
      locate = NAVI_LIST
    }
  },
  edges = {
    {
      action = "toggle_btn_sort_type",
      from = "button",
      to = "list",
      history = "descend"
    },
    {
      action = "toggle_btn_sort_type",
      from = "list",
      to = "button",
      history = "lateral"
    }
  }
}

function M:_collect_ui_group_state()
  return {
    list_expanded = self:get_open_state()
  }
end

function M:_init_focus_machine()
  if self._navi_router == nil then
    return
  end
  self._focus_sm = G.New(FocusMachine)
  self._focus_sm:init(CFG, self, M._collect_ui_group_state, self._navi_router)
end

return M
