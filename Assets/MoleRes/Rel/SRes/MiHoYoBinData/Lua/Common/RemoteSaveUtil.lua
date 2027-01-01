local RemoteSaveUtil = {}

function RemoteSaveUtil.is_ready()
  return CsRemoteSaveDataUtil.IsReady
end

function RemoteSaveUtil.get(id, default_value)
  return CsRemoteSaveDataUtil.GetValue(id, default_value or 0)
end

function RemoteSaveUtil.set(id, value)
  CsRemoteSaveDataUtil.SetValue(id, value)
end

function RemoteSaveUtil.get_npc(npc_id, id, default_value)
  return CsRemoteSaveDataUtil.GetNpcValue(npc_id, id, default_value or 0)
end

function RemoteSaveUtil.set_npc(npc_id, id, value)
  CsRemoteSaveDataUtil.SetNpcValue(npc_id, id, value)
end

function RemoteSaveUtil.get_bool(id)
  return CsRemoteSaveDataUtil.GetValue(id, 0) ~= 0
end

function RemoteSaveUtil.set_bool(id, on)
  CsRemoteSaveDataUtil.SetValue(id, on and 1 or 0)
end

function RemoteSaveUtil.get_npc_bool(npc_id, id)
  return CsRemoteSaveDataUtil.GetNpcValue(npc_id, id, 0) ~= 0
end

function RemoteSaveUtil.set_npc_bool(npc_id, id, on)
  CsRemoteSaveDataUtil.SetNpcValue(npc_id, id, on and 1 or 0)
end

return RemoteSaveUtil
