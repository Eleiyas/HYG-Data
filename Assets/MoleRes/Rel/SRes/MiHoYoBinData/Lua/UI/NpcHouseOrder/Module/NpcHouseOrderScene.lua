npc_house_order_module = npc_house_order_module or {}

function npc_house_order_module:start_order_camera()
  CsGameplayUtilitiesCameraUtil.PushStateAndSetTargetByTransform("NpcHouseOrderCamera", self.camera_target, self.camera_look)
  EventCenter.Broadcast(EventID.LuaSetOverheadHintShowState, false)
end

function npc_house_order_module:exit_order_camera()
  CsGameplayUtilitiesCameraUtil.PopState("NpcHouseOrderCamera")
  EventCenter.Broadcast(EventID.LuaSetOverheadHintShowState, true)
end

return npc_house_order_module
