local M = G.Class("ActivityExternalLinkPanel", "UI/ActivityCenter/SubPanel/ActivityBasePanel")
local base = G.ActivityBasePanel
local ITEM_CLS = "UI/ActivityCenter/SubPanel/ExternalLink/ActivityExternalLinkItem"

local function get_pool_first_reward(pool_id)
  if pool_id == nil or pool_id <= 0 then
    return 0, 0
  end
  local rows = ExcelDataUtil.get_value(typeof(BRandomPoolCfg), pool_id)
  if is_null(rows) then
    return 0, 0
  end
  local pool_rows = list_to_table(rows)
  local first = pool_rows ~= nil and pool_rows[1] or nil
  if first == nil then
    return 0, 0
  end
  return first.configid, first.num
end

local function get_slot_state(slot)
  if slot == nil then
    return activity_center_module.external_link_slot_state.Locked
  end
  return slot.State
end

local function get_slot_reward(cfg, slot)
  local previews = slot ~= nil and slot.PreviewRewards or nil
  if previews ~= nil and previews.Count > 0 then
    local first = previews[0]
    return first.ConfigId, first.Count
  end
  return get_pool_first_reward(cfg.rewardpoolid)
end

function M:init()
  base.init(self)
  self._items = {}
  self._link_cfgs = {}
  self._scroller_inited = false
  
  function self._on_item_clicked_func(link_id)
    self:_on_item_clicked(link_id)
  end
end

function M:_collect_link_cfgs()
  local data = self:get_activity_data()
  if data == nil then
    return {}
  end
  local cfgs = {}
  for i = 0, data.VisibleLinkCount - 1 do
    local cfg = ExcelDataUtil.get_value(typeof(BActivityExternalLinkCfg), data:GetVisibleLinkId(i))
    if not is_null(cfg) then
      table.insert(cfgs, cfg)
    end
  end
  table.sort(cfgs, function(a, b)
    local order_a = a.displayorder or 0
    local order_b = b.displayorder or 0
    if order_a ~= order_b then
      return order_a > order_b
    end
    return a.id > b.id
  end)
  return cfgs
end

function M:refresh()
  base.refresh(self)
  self._link_cfgs = self:_collect_link_cfgs()
  local count = #self._link_cfgs
  if self._scroller_inited then
    self._grid_scroller:ReLoad(pack(self, M._refresh_item), count)
  else
    self._scroller_inited = true
    self._grid_scroller:Init(pack(self, M._refresh_item), count)
  end
end

function M:_refresh_item(trans, index)
  local cfg = self._link_cfgs[index + 1]
  if cfg == nil then
    return
  end
  local instance_id = trans:GetInstanceID()
  local item = self._items[instance_id]
  if item == nil then
    item = self:add_panel(ITEM_CLS, trans)
    self._items[instance_id] = item
  end
  item:set_click_callback(self._on_item_clicked_func)
  local slot = self:_get_slot(cfg.id)
  local reward_item_id, reward_count = get_slot_reward(cfg, slot)
  item:refresh(cfg, get_slot_state(slot), reward_item_id, reward_count)
end

function M:_get_slot(link_id)
  local data = self:get_activity_data()
  if data == nil then
    return nil
  end
  return data:GetSlotData(link_id)
end

function M:_on_item_clicked(link_id)
  local data = self:get_activity_data()
  if data == nil then
    return
  end
  data:RequestVisitAndClaim(link_id, pack(self, M._on_claim_finished))
end

function M:_on_claim_finished()
  local data = self:get_activity_data()
  if data == nil or is_null(self.game_obj) then
    return
  end
  local items = {}
  for i = 0, data.LastRewardCount - 1 do
    table.insert(items, {
      id = data:GetLastRewardItemId(i),
      num = data:GetLastRewardItemCount(i)
    })
  end
  data:ClearLastRewards()
  if 0 < #items then
    common_ui_module:show_reward_dialog(nil, nil, items)
  end
end

return M
