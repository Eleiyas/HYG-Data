local M = G.Class("HabitatSubPanel", G.UIPanel)
local base = G.UIPanel
local habitat_item_cls = "UI/BlueprintHabitat/Habitat/HabitatItem"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/BlueprintHabitat/habitatSubPanel"
  self._habitat_items = {}
  self._habitat_id_list = {}
  self._habitat_total = nil
  self._is_list_rebuilding = false
  self._session_new_ids = {}
end

function M:on_create()
  base.on_create(self)
  self._on_item_change_cb = pack(self, M._on_item_change)
end

function M:on_open()
  base.on_open(self)
end

function M:on_enable()
  base.on_enable(self)
  self:_refresh_habitat_list(nil)
end

function M:on_disable()
  base.on_disable(self)
  table.clear(self._session_new_ids)
end

function M:on_close()
  base.on_close(self)
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnHabitatDataChanged, function()
    if not self.is_active then
      return
    end
    self:_refresh_habitat_list(self._habitat_total)
  end)
end

function M:_refresh_habitat_list(current_total)
  if is_null(self._grid_scroller) then
    return
  end
  self._habitat_id_list = list_to_table(CsHabitatModuleUtil.GetAllDiscoveredHabitatId()) or {}
  self._is_list_rebuilding = true
  self._habitat_total = blueprint_habitat_module:reload_list_with_empty_fill(self._grid_scroller, self._on_item_change_cb, #self._habitat_id_list, current_total)
  self._is_list_rebuilding = false
  self:_refresh_page_habitat_red_point()
end

function M:_on_item_change(trans, index)
  local instance_id = trans:GetInstanceID()
  local cls = self._habitat_items[instance_id]
  if cls == nil then
    cls = self:add_panel(habitat_item_cls, trans)
    self._habitat_items[instance_id] = cls
    self:bind_callback(cls:get_btn(), function()
      local habitat_id = cls:get_habitat_id()
      if habitat_id ~= nil and habitat_id ~= 0 then
        self:_on_habitat_click(habitat_id)
      end
    end)
  end
  local is_new_recorded = cls:refresh(self._habitat_id_list[index + 1], self._session_new_ids)
  if is_new_recorded and not self._is_list_rebuilding then
    self:_refresh_page_habitat_red_point()
  end
end

function M:_refresh_page_habitat_red_point()
  if self.holder and self.holder._refresh_habitat_red_point then
    self.holder:_refresh_habitat_red_point()
  end
end

function M:_on_habitat_click(habitat_id)
  blueprint_habitat_module:open_habitat_info_page(habitat_id, true)
  self.holder:close_self()
end

function M:has_session_new_habitat()
  return next(self._session_new_ids) ~= nil
end

return M
