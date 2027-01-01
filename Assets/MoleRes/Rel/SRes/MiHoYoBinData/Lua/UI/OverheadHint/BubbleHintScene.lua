local M = G.Class("BubbleHintScene", G.UIPanel)
local base = G.UIPanel
local bubble_item_cls_name = "UI/OverheadHint/BubbleItem"
local bubble_tip_data = require("UI/NpcBubble/NpcBubbleScrollListTipData")
local ui_offset_y = 20
local ui_offset_x = 0
local ui_max_distance = 8
local MAX_BUBBLE_CACHE = 20

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/OverheadHint/BubbleHintScene"
  self.config.type = EUIType.Scene
  self._hint_order = overhead_hint_module.overhead_hint_order.bubble
  self._ui_max_distance = ui_max_distance
  self._tbl_bubble_hint_cache = {}
  self._tbl_cur_show_bubble_hint_item = {}
  self._tbl_pending_remove = {}
end

function M:on_create()
  base.on_create(self)
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
end

function M:update(deltaTime)
  if self._tbl_cur_show_bubble_hint_item == nil then
    return
  end
  for k in pairs(self._tbl_pending_remove) do
    self._tbl_pending_remove[k] = nil
  end
  for guid, item in pairs(self._tbl_cur_show_bubble_hint_item) do
    if item:update_time(deltaTime) then
      table.insert(self._tbl_pending_remove, guid)
    end
  end
  for _, guid in ipairs(self._tbl_pending_remove) do
    self:_remove_bubble_hint_item(guid)
    self._tbl_cur_show_bubble_hint_item[guid] = nil
  end
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnCutscenePlaying, function(is_play_cutscene)
    self:_set_hint_show_state(not is_play_cutscene)
  end)
  self:add_evt_listener(EventID.NPCNumChange, function(entity_data)
    if not is_null(entity_data) and not entity_data.isAdd then
      self:_remove_bubble_hint_item(entity_data.entity.guid)
      self._tbl_cur_show_bubble_hint_item[entity_data.entity.guid] = nil
    end
  end)
  self:add_evt_listener(EventID.LuaSetLoadingState, function(is_loading)
    if is_loading then
      self:_remove_all_bubble_item()
    end
  end)
  self:add_evt_listener(EventID.LuaSetOverheadHintShowState, function(is_show)
    self:_set_hint_show_state(is_show)
  end)
  self:add_evt_listener(EventID.LuaNpcBubbleVisibilityChanged, function(data)
    bubble_tip_data:set_world_visible(data.value1, data.value2 == true)
  end)
end

function M:_add_bubble_hint_item(bubble_data)
  local cls
  local guid = bubble_data.guid
  if not EntityUtil.is_valid(guid) then
    if bubble_data.onFinish then
      bubble_data.onFinish()
    end
    return
  end
  if not self:_is_entity_ready_for_bubble(guid) then
    if bubble_data.onFinish then
      bubble_data.onFinish()
    end
    return
  end
  local max_distance = self._ui_max_distance
  if not is_null(bubble_data.distance) and bubble_data.distance ~= 0 then
    max_distance = bubble_data.distance
  end
  cls = self._tbl_cur_show_bubble_hint_item[guid]
  local is_new_item = cls == nil
  if is_new_item then
    cls = self:_get_bubble_hint_item()
    self._tbl_cur_show_bubble_hint_item[guid] = cls
  end
  local is_important = bubble_data.isImportant == 1
  if is_important then
    local npc_cfg = npc_module:get_npc_cfg(EntityUtil.get_entity_cfg_id(guid))
    bubble_tip_data:register_bubble(guid, npc_cfg and npc_cfg.iconnamesmall or nil, function()
      self:_finish_bubble_hint_item(guid)
    end)
    cls:set_text_changed_callback(function(text)
      bubble_tip_data:update_text(guid, text)
    end)
  else
    bubble_tip_data:remove_bubble(guid)
    cls:set_text_changed_callback(nil)
  end
  cls:refresh_data(bubble_data)
  if is_new_item then
    overhead_hint_module:add_overhand_hint_by_guid(guid, self._hint_order, cls:get_trans(), max_distance)
  end
  local tracking_type = TargetTrackingType.TargetFollowing
  if is_important then
    tracking_type = TargetTrackingType.OffScreenTracking
  end
  CsOverheadHintManagerUtil.SetHintTrackingType(guid, self._hint_order, tracking_type)
end

function M:_is_entity_ready_for_bubble(guid)
  return not EntityUtil.is_player(guid) or EntityUtil.is_authority_ready(guid)
end

function M:_remove_bubble_hint_item(guid)
  local cls = self._tbl_cur_show_bubble_hint_item[guid]
  bubble_tip_data:remove_bubble(guid)
  if cls == nil then
    return
  end
  local on_finish = cls:take_finish_callback()
  cls:set_text_changed_callback(nil)
  cls.is_active = false
  overhead_hint_module:remove_overhand_hint(guid, self._hint_order)
  if on_finish then
    on_finish()
  end
  if #self._tbl_bubble_hint_cache < MAX_BUBBLE_CACHE then
    table.insert(self._tbl_bubble_hint_cache, cls)
  else
    local old_item = table.remove(self._tbl_bubble_hint_cache, 1)
    if old_item then
      UIUtil.destroy_go(old_item:get_trans().gameObject)
    end
    table.insert(self._tbl_bubble_hint_cache, cls)
  end
end

function M:_finish_bubble_hint_item(guid)
  local cls = self._tbl_cur_show_bubble_hint_item[guid]
  if cls == nil then
    bubble_tip_data:remove_bubble(guid)
    return
  end
  self:_remove_bubble_hint_item(guid)
  self._tbl_cur_show_bubble_hint_item[guid] = nil
end

function M:_get_bubble_hint_item()
  if #self._tbl_bubble_hint_cache <= 0 then
    local obj = UIUtil.load_prefab_set_parent(self._item_bubble_item, self._trans_bubble_parent, nil, true)
    local cls = self:add_panel(bubble_item_cls_name, obj.transform)
    cls:set_active(false)
    return cls
  end
  local cls = self._tbl_bubble_hint_cache[1]
  table.remove(self._tbl_bubble_hint_cache, 1)
  cls:set_active(false)
  return cls
end

function M:_remove_all_bubble_item()
  for guid, _ in pairs(self._tbl_cur_show_bubble_hint_item) do
    self:_remove_bubble_hint_item(guid)
  end
  self._tbl_cur_show_bubble_hint_item = {}
  bubble_tip_data:clear()
end

function M:_set_hint_show_state(is_show)
end

function M:on_destroy(...)
  self:_remove_all_bubble_item()
  base.on_destroy(self)
end

function M:is_idle()
  return table.count(self._tbl_cur_show_bubble_hint_item) <= 0
end

return M
