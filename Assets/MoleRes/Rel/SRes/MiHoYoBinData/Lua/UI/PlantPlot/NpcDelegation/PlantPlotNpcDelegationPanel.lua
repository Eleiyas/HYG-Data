local M = G.Class("PlantPlotNpcDelegationPanel", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
end

function M:on_create()
  base.on_create(self)
  self:bind_callbacks()
end

function M:on_enable()
  base.on_enable(self)
end

function M:refresh(plant_plot_guid)
  self._plant_plot_guid = plant_plot_guid
  self._plant_plot_delegation_data = CsCropStatModuleUtil.TryGetDelegationByCropStatGuid(self._plant_plot_guid)
  self:_refresh_ui()
end

function M:_refresh_ui()
  if self._plant_plot_delegation_data ~= nil then
    self._state_group:SetState(2)
    local npc_cfg = npc_module:get_npc_cfg(self._plant_plot_delegation_data.NpcCfgId)
    if npc_cfg then
      UIUtil.set_text(self._txt_npc_name, npc_cfg.name)
      UIUtil.set_image(self._img_npc_icon, npc_cfg.iconnamesmall, self:get_load_proxy())
    end
    return
  end
  local npc_delegation_data = CsCropStatModuleUtil.TryGetDelegationByNpcId(plant_plot_module.can_delegation_npc_id)
  if npc_delegation_data == nil then
    self._state_group:SetState(0)
    UIUtil.set_text_by_id(self._txt_tip, "CropManagement_NPCHelp_State_Add")
  else
    self._state_group:SetState(1)
    UIUtil.set_text_by_id(self._txt_tip, "CropManagement_NPCHelp_State_Occupied")
  end
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
end

function M:bind_callbacks()
  self:bind_callback(self._btn_select_npc_1, pack(self, M._on_btn_select_npc_click))
  self:bind_callback(self._btn_select_npc_2, pack(self, M._on_btn_select_npc_click))
end

function M:_on_btn_select_npc_click()
  if not player_module:is_local_player_scene_owner() then
    UIUtil.show_tips(UIUtil.get_text_by_id("NoPermission_Guest"))
    return
  end
  self.holder:hide_or_show_plant_plot_page(false)
  plant_plot_module:open_npc_delegation_select_page(self._plant_plot_guid)
end

return M
