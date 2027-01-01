local default_dropdown_cls = "UI/CommonUI/SearchFilter/CommonSearchDropdownPanel"
local dropdown_type = {history = 1, suggestion = 2}
local input_state = {has_text = 0, empty = 1}

local function normalize_text(text)
  if text == nil then
    return ""
  end
  text = tostring(text)
  return string.trim and string.trim(text) or text
end

local function get_pointer_down_position()
  if Input.GetMouseButtonDown(0) then
    return Vector2(Input.mousePosition.x, Input.mousePosition.y)
  end
  if 0 < Input.touchCount then
    local touch = Input.GetTouch(0)
    if touch.phase == TouchPhase.Began then
      return Vector2(touch.position.x, touch.position.y)
    end
  end
  return nil
end

local function is_pointer_pressed()
  return Input.GetMouseButton(0) or 0 < Input.touchCount
end

local function is_screen_point_in_target(screen_point, target)
  if is_null(target) then
    return false
  end
  local target_trans = target.transform or target
  if is_null(target_trans) or is_null(target_trans.gameObject) or not target_trans.gameObject.activeInHierarchy then
    return false
  end
  local rect_trans = target_trans:GetComponent(typeof(RectTransform))
  if is_null(rect_trans) then
    return false
  end
  local camera = UIManagerInstance and UIManagerInstance.ui_camera or nil
  local canvas = rect_trans:GetComponentInParent(typeof(Canvas))
  if not_null(canvas) and not_null(canvas.worldCamera) then
    camera = canvas.worldCamera
  end
  return RectTransformUtility.RectangleContainsScreenPoint(rect_trans, screen_point, camera)
end

local M = G.Class("CommonSearchGroupPanel", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self._is_open = false
  self._on_search_callback = nil
  self._on_clear_callback = nil
  self._on_open_callback = nil
  self._on_close_callback = nil
  self._input_submit_listener = nil
  self._input_select_listener = nil
  self._input_deselect_listener = nil
  self._extra_hold_focus_transforms = {}
  self._is_close_on_outside_click = true
  self._is_pending_outside_click = false
  self._is_input_focused = false
  self._is_searched = false
  self._dropdowns = {
    [dropdown_type.history] = {panel_cls = default_dropdown_cls},
    [dropdown_type.suggestion] = {panel_cls = default_dropdown_cls}
  }
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self:_set_search_field_open(false)
end

function M:update(delta_time)
  base.update(self, delta_time)
  self:_update_outside_click()
end

function M:handle_input_action(action)
  if not self._is_open then
    base.handle_input_action(self, action)
    return
  end
  if action == nil or action.handled then
    return
  end
  action.handled = true
  if action.type == ActionType.Act.Back then
    self:close()
  end
end

function M:on_destroy()
  if not_null(self._input_search) then
    if self._input_submit_listener ~= nil then
      self._input_search.onSubmit:RemoveListener(self._input_submit_listener)
      self._input_submit_listener = nil
    end
    if self._input_select_listener ~= nil then
      self._input_search.onSelect:RemoveListener(self._input_select_listener)
      self._input_select_listener = nil
    end
    if self._input_deselect_listener ~= nil then
      self._input_search.onDeselect:RemoveListener(self._input_deselect_listener)
      self._input_deselect_listener = nil
    end
  end
  base.on_destroy(self)
end

function M:set_callbacks(on_search, on_clear, on_open, on_close)
  self._on_search_callback = on_search
  self._on_clear_callback = on_clear
  self._on_open_callback = on_open
  self._on_close_callback = on_close
end

function M:open()
  if self._is_open then
    self:_focus_input()
    return
  end
  self._is_searched = false
  self:_set_search_field_open(true)
  self:set_keyword("")
  self:_focus_input()
  if self._on_open_callback then
    self._on_open_callback()
  end
end

function M:close()
  if not self._is_open then
    return
  end
  self._is_searched = false
  self:_set_search_field_open(false)
  self:set_keyword("")
  if self._on_close_callback then
    self._on_close_callback()
  end
end

function M:is_open()
  return self._is_open == true
end

function M:get_keyword()
  if is_null(self._input_search) then
    return ""
  end
  return normalize_text(self._input_search.text)
end

function M:set_keyword(keyword)
  keyword = keyword or ""
  if not_null(self._input_search) then
    if self._input_search.SetTextWithoutNotify then
      self._input_search:SetTextWithoutNotify(keyword)
      if self._input_search.UpdateTipState then
        self._input_search:UpdateTipState()
      end
    else
      self._input_search.text = keyword
    end
  end
  self:_refresh_input_state()
end

function M:show_with_keyword(keyword)
  self._is_searched = true
  self:_set_search_field_open(true)
  self:set_keyword(keyword)
end

function M:set_history_source(provider, on_select, panel_cls)
  self:_set_dropdown_source(dropdown_type.history, provider, on_select, panel_cls)
end

function M:set_suggestion_source(provider, on_select, panel_cls)
  self:_set_dropdown_source(dropdown_type.suggestion, provider, on_select, panel_cls)
end

function M:set_close_on_outside_click(is_enabled)
  self._is_close_on_outside_click = is_enabled ~= false
end

function M:add_hold_focus_transform(target)
  if is_null(target) then
    return
  end
  table.insert(self._extra_hold_focus_transforms, target)
end

function M:_add_ui_listener()
  if not_null(self._btn_open_search) then
    self:bind_callback(self._btn_open_search, pack(self, M.open))
  end
  if not_null(self._btn_close) then
    self:bind_callback(self._btn_close, pack(self, M.close))
  end
  if not_null(self._btn_clear) then
    self:bind_callback(self._btn_clear, pack(self, M._on_btn_clear_click))
  end
  if not_null(self._btn_search) then
    self:bind_callback(self._btn_search, pack(self, M._on_btn_search_click))
  end
  if not_null(self._input_search) then
    self:bind_value_change_action(self._input_search, pack(self, M._refresh_input_state))
    self._input_submit_listener = pack(self, M._on_btn_search_click)
    self._input_search.onSubmit:AddListener(self._input_submit_listener)
    self._input_select_listener = pack(self, M._on_input_select)
    self._input_search.onSelect:AddListener(self._input_select_listener)
    self._input_deselect_listener = pack(self, M._on_input_deselect)
    self._input_search.onDeselect:AddListener(self._input_deselect_listener)
  end
end

function M:_on_input_select()
  if not self._is_open then
    return
  end
  self._is_input_focused = true
  self:_refresh_dropdown_visible()
end

function M:_on_input_deselect()
  if not self._is_open then
    return
  end
  self:_set_input_selected_visual(true)
  if not self._is_searched then
    return
  end
  local screen_point = get_pointer_down_position()
  if screen_point ~= nil and self:_is_point_in_dropdown(screen_point) then
    return
  end
  self._is_input_focused = false
  self:_refresh_dropdown_visible()
end

function M:_update_outside_click()
  if not self._is_open or not self._is_close_on_outside_click then
    self._is_pending_outside_click = false
    return
  end
  if self._is_searched then
    local screen_point = get_pointer_down_position()
    if screen_point ~= nil and not is_screen_point_in_target(screen_point, self._trans_search_field) and not self:_is_point_in_dropdown(screen_point) then
      self._is_input_focused = false
      self:_refresh_dropdown_visible()
    end
    self._is_pending_outside_click = false
    return
  end
  if self._is_pending_outside_click then
    if is_pointer_pressed() then
      return
    end
    self._is_pending_outside_click = false
    self:close()
    return
  end
  local screen_point = get_pointer_down_position()
  if screen_point == nil or self:_is_point_in_hold_focus_area(screen_point) then
    return
  end
  self._is_pending_outside_click = true
end

function M:_is_point_in_dropdown(screen_point)
  return is_screen_point_in_target(screen_point, self._trans_history) or is_screen_point_in_target(screen_point, self._trans_suggested)
end

function M:_is_point_in_hold_focus_area(screen_point)
  if is_screen_point_in_target(screen_point, self._trans_search_field) or is_screen_point_in_target(screen_point, self._trans_history) or is_screen_point_in_target(screen_point, self._trans_suggested) then
    return true
  end
  for _, target in ipairs(self._extra_hold_focus_transforms) do
    if is_screen_point_in_target(screen_point, target) then
      return true
    end
  end
  return false
end

function M:_set_input_selected_visual(is_selected)
  if is_null(self._input_search) or self._input_search.SetSelect == nil then
    return
  end
  self._input_search:SetSelect(is_selected == true)
end

function M:_set_search_field_open(is_open)
  self._is_open = is_open == true
  if not_null(self._btn_open_search) then
    UIUtil.set_active(self._btn_open_search, not self._is_open)
  end
  if not_null(self._trans_search_field) then
    UIUtil.set_active(self._trans_search_field, self._is_open)
  end
  if not self._is_open then
    self:_unfocus_input()
  end
  self:_refresh_dropdown_visible()
end

function M:_set_dropdown_source(type, provider, on_select, panel_cls)
  local dropdown = self._dropdowns[type]
  dropdown.provider = provider
  dropdown.on_select = on_select
  dropdown.panel_cls = panel_cls or dropdown.panel_cls
  self:_refresh_dropdown_visible()
end

function M:_get_dropdown_root(type)
  if type == dropdown_type.history then
    return self._trans_history
  end
  return self._trans_suggested
end

function M:_refresh_dropdown_visible()
  local keyword = self:get_keyword()
  local active_type
  if self._is_open and self._is_input_focused then
    active_type = string.is_valid(keyword) and dropdown_type.suggestion or dropdown_type.history
  end
  for type, dropdown in pairs(self._dropdowns) do
    if type == active_type then
      self:_refresh_dropdown(type, dropdown, keyword)
    else
      UIUtil.set_active(self:_get_dropdown_root(type), false)
    end
  end
end

function M:_refresh_dropdown(type, dropdown, keyword)
  local root = self:_get_dropdown_root(type)
  if is_null(root) then
    return
  end
  local text_list = dropdown.provider ~= nil and dropdown.provider(keyword) or nil
  local has_record = text_list ~= nil and 0 < #text_list
  UIUtil.set_active(root, has_record)
  if not has_record then
    return
  end
  if dropdown.panel == nil then
    dropdown.panel = self:add_panel(dropdown.panel_cls, root)
    dropdown.panel:set_on_select(function(text)
      self:_on_dropdown_select(dropdown, text)
    end)
  end
  dropdown.panel:refresh(text_list, keyword)
end

function M:_on_dropdown_select(dropdown, text)
  if dropdown.on_select ~= nil then
    dropdown.on_select(text)
    return
  end
  self:set_keyword(text)
  self:_on_btn_search_click()
end

function M:_focus_input()
  if is_null(self._input_search) then
    return
  end
  self._is_input_focused = true
  if self._input_search.ActivateInputField then
    self._input_search:ActivateInputField()
  elseif self._input_search.Select then
    self._input_search:Select()
  end
  self:_refresh_input_state()
  CsCoroutineManagerUtil.InvokeNextFrame(function()
    if self._is_open then
      self:_refresh_input_state()
    end
  end)
end

function M:_unfocus_input()
  self._is_input_focused = false
  self:_set_input_selected_visual(false)
  if not_null(self._input_search) and self._input_search.DeactivateInputField then
    self._input_search:DeactivateInputField()
  end
  self:_refresh_dropdown_visible()
end

function M:_refresh_input_state()
  local has_text = string.is_valid(self:get_keyword())
  if not_null(self._state_group_input) then
    self._state_group_input:SetState(has_text and input_state.has_text or input_state.empty)
  end
  if not_null(self._btn_clear) then
    UIUtil.set_active(self._btn_clear, has_text)
  end
  self:_refresh_dropdown_visible()
end

function M:_on_btn_clear_click()
  self._is_searched = false
  self:set_keyword("")
  self:_focus_input()
  if self._on_clear_callback then
    self._on_clear_callback()
  end
end

function M:_on_btn_search_click()
  local keyword = self:get_keyword()
  if not string.is_valid(keyword) then
    return
  end
  if self._on_search_callback and self._on_search_callback(keyword) == false then
    self._is_searched = false
    self:_focus_input()
    return
  end
  self._is_searched = true
  self._is_input_focused = false
  if not_null(self._input_search) and self._input_search.DeactivateInputField then
    self._input_search:DeactivateInputField()
  end
  self:_set_input_selected_visual(true)
  self:_refresh_dropdown_visible()
end

return M
