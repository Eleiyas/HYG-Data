local M = G.Class("NpcMoveHousePage", G.UIWindow)
local base = G.UIWindow
local npc_move_house_edit_panel_class_name = "UI/NpcHouseMove/NpcMoveHouseEditPage"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/NpcHouseMove/NpcMoveHousePage"
  self.config.type = EUIType.Page
end

function M:on_create()
  base.on_create(self)
  UIUtil.set_active(self._trans_npcmovehouselistpanel, false)
  self._npc_move_house_edit_panel = self:add_panel(npc_move_house_edit_panel_class_name, self._trans_npcmovehouseeditpanel)
end

function M:on_enable()
  base.on_enable(self)
  self:set_edit_panel_active(0, true)
end

function M:set_edit_panel_active(npc_id, is_move_in)
  self._npc_move_house_edit_panel:set_active(true)
  self._npc_move_house_edit_panel:refresh_panel(self, npc_id, is_move_in)
end

function M:on_edit_panel_return(move_out_npc_id, move_in_npc_id, performance_callback_code)
  self:_close(move_out_npc_id, move_in_npc_id, performance_callback_code)
end

function M:_close(move_out_npc_id, move_in_npc_id, performance_callback_code)
  CsNpcInvitationModuleUtil.SelectedMoveInNpcId = move_in_npc_id
  CsNpcInvitationModuleUtil.SelectedMoveOutNpcId = move_out_npc_id
  EventCenter.Broadcast(EventID.Performance.OnNpcMoveHouseListPageEnd, performance_callback_code)
  self:close_self()
end

return M
