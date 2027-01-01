local search_field_cls = "UI/CompanionStarDetail/ExchangeDiary/StarbaySearchFieldPanel"
local diary_util = require("UI/CompanionStarDetail/ExchangeDiary/StarBayDiaryUtil")
local normalize_text = diary_util.normalize_text
return function(M)
  function M:attach_shell_controls(args)
    if args == nil then
      return
    end
    self._search_field_root = args.search_field_root or self._search_field_root
    self._filter_toggle = args.filter_toggle or self._filter_toggle
    self._filter_result_group = args.filter_result_group or self._filter_result_group
    if args.is_shell_host_active ~= nil then
      self._is_shell_host_active = args.is_shell_host_active == true
    end
    self:_ensure_search_panel()
    self:_refresh_shell_state()
  end
  
  function M:set_shell_host_active(is_active)
    self._is_shell_host_active = is_active == true
    if not self._is_shell_host_active then
      self:_set_search_shell_expanded(false)
    end
    self:_refresh_shell_state()
  end
  
  function M:refresh_shell_state(is_shell_host_active)
    if is_shell_host_active ~= nil then
      self._is_shell_host_active = is_shell_host_active == true
    end
    self:_refresh_shell_state()
  end
  
  function M:open_search_shell_from_shell()
    self:_set_search_shell_expanded(true)
    self:_refresh_shell_state()
    self:_ensure_search_panel(function(search_panel)
      search_panel:open()
    end)
  end
  
  function M:submit_search_from_shell()
    if not self._is_search_shell_expanded then
      self:open_search_shell_from_shell()
      return
    end
    self:_ensure_search_panel(function(search_panel)
      search_panel:request_submit("button", nil, true)
    end)
  end
  
  function M:reset_search_shell_on_tab_exit()
    self:_set_search_shell_expanded(false)
    self:_refresh_shell_state()
  end
  
  function M:clear_search_from_shell()
    if self._search_panel and not is_null(self._search_panel.game_obj) then
      self._search_panel:sync_reset()
    end
    self._view_model:clear_search_text()
    self:_refresh_shell_state()
    self:_refresh_query_result("default_last")
    if self._is_search_shell_expanded and self._search_panel and not is_null(self._search_panel.game_obj) then
      self._search_panel:open()
    end
  end
  
  function M:close_search_shell_from_shell()
    self:_set_search_shell_expanded(false)
    self:_refresh_shell_state()
  end
  
  function M:request_close_search_shell_from_shell()
    self:_ensure_search_panel(function(search_panel)
      search_panel:request_blank_close("button")
    end)
  end
  
  function M:_ensure_search_panel(on_ready)
    if is_null(self._search_field_root) then
      return
    end
    if self._search_panel ~= nil then
      if on_ready ~= nil then
        if not is_null(self._search_panel.game_obj) then
          on_ready(self._search_panel)
        else
          self:_push_search_panel_ready_callback(on_ready)
        end
      end
      return
    end
    local search_history_limit = diary_util.get_search_history_limit()
    local search_history_list = diary_util.load_search_history(search_history_limit)
    self:_push_search_panel_ready_callback(on_ready)
    self._search_panel = self:add_panel_async(search_field_cls, {
      history_list = search_history_list,
      history_limit = search_history_limit,
      normalizer = normalize_text,
      on_record_history = function(search_text)
        return diary_util.record_search_history(search_text, search_history_list, search_history_limit)
      end
    }, self._search_field_root, pack(self, M._on_search_panel_loaded))
  end
  
  function M:_on_search_panel_loaded(search_panel)
    if self._is_destroyed or self._search_panel ~= nil and search_panel ~= self._search_panel then
      self._search_panel_ready_callbacks = nil
      return
    end
    self._search_panel = search_panel
    search_panel:set_callbacks({
      on_submit = function(search_text)
        self:_apply_search_text(search_text)
      end,
      on_candidate_refresh = function()
      end,
      on_clear = function()
        self:clear_search_from_shell()
      end,
      on_request_close = function()
        self:close_search_shell_from_shell()
      end
    })
    self:_refresh_shell_state()
    if self.is_active and self._is_shell_host_active and self._is_search_shell_expanded then
      self:_flush_search_panel_ready_callbacks(search_panel)
    else
      self._search_panel_ready_callbacks = nil
    end
  end
  
  function M:_push_search_panel_ready_callback(callback)
    if callback == nil then
      return
    end
    self._search_panel_ready_callbacks = self._search_panel_ready_callbacks or {}
    table.insert(self._search_panel_ready_callbacks, callback)
  end
  
  function M:_flush_search_panel_ready_callbacks(search_panel)
    local callbacks = self._search_panel_ready_callbacks
    self._search_panel_ready_callbacks = nil
    for _, callback in ipairs(callbacks or {}) do
      callback(search_panel)
    end
  end
  
  function M:_apply_search_text(search_text)
    local normalized = normalize_text(search_text)
    if self._search_panel and not is_null(self._search_panel.game_obj) then
      self._search_panel:sync_applied_text(normalized)
    end
    if string.is_valid(normalized) then
      self:_set_search_shell_expanded(true)
    end
    local changed = self._view_model:apply_search_text(normalized)
    self:_refresh_shell_state()
    if changed then
      self:_refresh_query_result("first")
    end
  end
  
  function M:_set_search_shell_expanded(is_expanded)
    self._is_search_shell_expanded = is_expanded == true
    if self.holder and self.holder.set_topbar_search_expanded then
      self.holder:set_topbar_search_expanded(self._is_search_shell_expanded)
    end
  end
  
  function M:_refresh_shell_state()
    local is_search_visible = self._is_shell_host_active and self._is_search_shell_expanded
    if self._search_panel and not is_null(self._search_panel.game_obj) then
      if is_search_visible then
        self._search_panel:change_state(EUIState.Show)
      elseif self._search_panel.is_active then
        self._search_panel:change_state(EUIState.Hide)
      end
      self._search_panel:sync_visibility(is_search_visible)
    end
    local has_filter = self._view_model:has_applied_filter()
    if not is_null(self._filter_toggle) then
      if self._filter_toggle.SetIsOnWithoutNotify ~= nil then
        self._filter_toggle:SetIsOnWithoutNotify(has_filter)
      elseif self._filter_toggle.isOnValue ~= nil then
        self._filter_toggle.isOnValue = has_filter
      end
    end
    if not is_null(self._filter_result_group) then
      UIUtil.set_active(self._filter_result_group, self._is_shell_host_active and has_filter)
    end
    if self.holder and self.holder.refresh_topbar_state then
      self.holder:refresh_topbar_state()
    end
  end
end
