local M = G.Class("PublicReactionHintScene", G.UIPanel)
local base = G.UIPanel
local reaction_item_cls_name = "UI/OverheadHint/ReactionHintItem"
local action_ui_max_distance = ExcelDataUtil.get_value(typeof(BPlayerCfg), 152).value

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/OverheadHint/PublicReactionHintScene"
  self.config.type = EUIType.Scene
  self._tbl_cur_show_reaction_hints = {}
  self._tbl_reaction_hint_item_cache = {}
  self._tbl_remove_item = {}
end

function M:on_create()
  base.on_create(self)
end

function M:on_enable()
  base.on_enable(self)
  self._reaction_cfgs = ExcelDataUtil.get_table(typeof(BReactionCfg))
end

function M:update(deltaTime)
  if self._tbl_cur_show_reaction_hints ~= nil then
    for guid, item in pairs(self._tbl_cur_show_reaction_hints) do
      local is_remove = item:update_time(deltaTime)
      if is_remove then
        self:_remove_reaction_hint(guid)
      end
    end
  end
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_level_destroy()
  self:_remove_all_action_item()
end

function M:on_destroy(...)
  self:_remove_all_action_item()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaSetLoadingState, function(is_loading)
    if is_loading then
      self:_remove_all_action_item()
    end
  end)
  self:add_evt_listener(EventID.LuaShowInterviewPanel, pack(self, M._remove_local_target_reaction_hints))
end

function M:_remove_local_target_reaction_hints()
  local datas = CsGameplayUtilitiesReactionUtil.GetAllReactionInfos()
  local player_uid = player_module:get_player_uid()
  local initiator_uids = {}
  if not is_null(datas) then
    for _, data in pairs(datas) do
      if data.TargetUid == player_uid then
        initiator_uids[data.InitiatorUid] = true
      end
    end
  end
  local to_remove = {}
  for guid, cls in pairs(self._tbl_cur_show_reaction_hints) do
    if cls and initiator_uids[cls.uid] then
      table.insert(to_remove, guid)
    end
  end
  for _, guid in ipairs(to_remove) do
    self:_remove_reaction_hint(guid)
  end
end

function M:_on_reaction_data_added(data)
  if is_null(data) then
    return
  end
  self:_ensure_reaction_configs()
  local uid = data.InitiatorUid
  local target_uid = data.TargetUid
  local reaction_cfg = self._reaction_cfgs[data.ActionId]
  if target_uid == player_module:get_player_uid() and goodman_interview_module:is_active() then
    return
  end
  if reaction_cfg ~= nil and (reaction_cfg.isonlytargetvisible > 0 or 0 < target_uid) then
    local player_uid = player_module:get_player_uid()
    local is_self_initiator = uid == player_uid
    local is_self_target = target_uid == player_uid
    if not is_self_initiator and not is_self_target then
      return
    end
  end
  local entity = CsSocialModuleUtil.GetPlayerSyncDataByUid(uid)
  if is_null(entity) then
    Logger.LogWarning("Entity transform is null  uid = " .. tostring(uid))
    return
  end
  local guid = entity.Guid
  if data.ResponderUid ~= 0 then
    local cls = guid ~= nil and self._tbl_cur_show_reaction_hints[guid] or nil
    if cls ~= nil and cls.uid == uid and cls.action_id == data.ActionId then
      cls:hide_item()
      self:_remove_reaction_hint(guid)
    end
    return
  end
  if not EntityUtil.is_valid(guid) then
    return
  end
  local is_player = EntityUtil.is_player(guid)
  if is_player and not EntityUtil.is_authority_ready(guid) then
    return
  end
  local cls
  if self._reaction_cfgs[data.ActionId].participant > 1 then
    cls = self._tbl_cur_show_reaction_hints[entity.Guid]
    if cls == nil then
      cls = self:_get_reaction_hint_item()
      self._tbl_cur_show_reaction_hints[entity.Guid] = cls
      overhead_hint_module:add_overhand_hint_reaction(entity, overhead_hint_module.overhead_hint_order.reaction, cls:get_trans(), action_ui_max_distance, 0)
    end
    cls:add_reaction(data, uid, self._reaction_cfgs[data.ActionId].iconpath, entity.Guid)
  end
end

function M:_on_reaction_data_removed(data)
  if is_null(data) then
    return
  end
  self:_ensure_reaction_configs()
  local uid = data.InitiatorUid
  local entity = CsSocialModuleUtil.GetPlayerSyncDataByUid(uid)
  if is_null(entity) then
    Logger.LogWarning("Entity transform is null  uid = " .. tostring(uid))
    return
  end
  self:_remove_reaction_hint(entity.Guid)
end

function M:_create_hints_from_reaction_datas()
  self:_ensure_reaction_configs()
  local datas = CsGameplayUtilitiesReactionUtil.GetAllReactionInfos()
  if is_null(datas) then
    return
  end
  for _, data in pairs(datas) do
    self:_on_reaction_data_added(data)
  end
end

function M:_ensure_reaction_configs()
  if is_null(self._reaction_cfgs) then
    self._reaction_cfgs = ExcelDataUtil.get_table(typeof(BReactionCfg))
  end
end

function M:_get_reaction_hint_item()
  if #self._tbl_reaction_hint_item_cache <= 0 then
    local obj = UIUtil.load_prefab_set_parent(self._item, self._content)
    local cls = self:add_panel(reaction_item_cls_name, obj.transform)
    UIUtil.set_active(obj, false)
    table.insert(self._tbl_reaction_hint_item_cache, cls)
  end
  local ret_cls = self._tbl_reaction_hint_item_cache[1]
  table.remove(self._tbl_reaction_hint_item_cache, 1)
  return ret_cls
end

function M:_remove_reaction_hint(guid)
  local cls = self._tbl_cur_show_reaction_hints[guid]
  if cls == nil then
    return
  end
  overhead_hint_module:remove_overhand_hint(guid, overhead_hint_module.overhead_hint_order.reaction)
  self._tbl_cur_show_reaction_hints[guid] = nil
  table.insert(self._tbl_reaction_hint_item_cache, cls)
end

function M:_remove_all_action_item()
  for guid, _ in pairs(self._tbl_cur_show_reaction_hints) do
    self:_remove_reaction_hint(guid)
  end
  self._tbl_cur_show_reaction_hints = {}
end

function M:_set_hint_show_state(is_show)
  UIUtil.set_active(self._trans_chat_parent, is_show)
  UIUtil.set_active(self._trans_input_bubble_parent, is_show)
end

function M:is_idle()
  return table.count(self._tbl_cur_show_reaction_hints) <= 0
end

return M
