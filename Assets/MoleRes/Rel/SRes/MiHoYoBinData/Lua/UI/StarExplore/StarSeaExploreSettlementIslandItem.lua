local M = G.Class("StarSeaExploreSettlementIslandItem", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
end

function M:on_create()
  base.on_create(self)
  self._item_cls = "UI/StarExplore/MaterialStarExploreSettlementItem"
  self._collect_settle_pool = {
    pool = {},
    active = {}
  }
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.star_explore_settlement_animation_player_not_play_trigger, function(index)
    if index == self._index then
      self._anim_helper:Play("anim_starseaexploresettlementpage_right_harvest")
      star_explore_module:set_cur_play_anim_index(self._index + 1)
    end
  end)
end

function M:on_enable()
  base.on_enable(self)
  self._type = 0
end

function M:on_disable()
  base.on_disable(self)
end

function M:set_data(data, type, index)
  self._index = index
  if type == 0 then
    UIUtil.set_image(self._img_icon, data.icon, self:get_load_proxy())
    UIUtil.set_text(self._txt_num, data.count)
  elseif type == 1 then
    UIUtil.set_text(self._txt_unlock, data.name)
  elseif type == 2 then
    self._is_obtain_state_group:SetState(0 < table.count(data.data) and 1 or 0)
    local npc_cfg = not data.is_player and ExcelDataUtil.get_value(typeof(BNpcCfg), data.collector_id) or nil
    if not_null(npc_cfg) then
      UIUtil.set_image(self._img_npc_head, npc_cfg.iconnamesmall, self:get_load_proxy())
      UIUtil.set_text_by_id(self._txt_title, "StarSettlement_NPC_items", npc_cfg.name)
      self._collector_state_group:SetState(1)
    else
      self._collector_state_group:SetState(0)
      local head_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), player_module:get_player_data().playerServerData.AvatarID)
      if head_cfg then
        UIUtil.set_image(self._img_player_head, head_cfg.respath, self:get_load_proxy())
        UIUtil.set_text_by_id(self._txt_title, "StarSettlement_Player_items")
      end
    end
    galactic_bazaar_module:generate_and_refreshitems(self.holder, self._collect_settle_pool, data.data, self._trans_item, self._trans_content, self._item_cls, function(item, settle_data)
      item:set_data(settle_data, 1)
    end)
  end
end

return M
