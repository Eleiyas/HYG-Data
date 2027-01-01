local M = G.Class("StarMapDetailFavoriteDialog", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/CompanionStar/StarBayDetailFavoriteDialog"
  self.config.type = EUIType.Dialog
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self._detail_items = {}
end

function M:on_enable()
  base.on_enable(self)
  local extra_data = self:get_extra_data()
  self._npc_id = extra_data.npc_id
  self._fav_lv = extra_data.fav_lv
  self._all_favor_cfgs = npc_favour_module:get_npc_all_favor_reward_des(self._npc_id)
  self:refresh_detail()
  self._scroll_rect = UIUtil.find_scroll_rect(self.trans)
  self._locating = self._scroll_rect ~= nil
  self._locate_stable_count = 0
  self._locate_frame_count = 0
  self._locate_last_norm = nil
  if self._locating then
    local group = self:_get_scroll_canvas_group()
    if group then
      group.alpha = 0
      group.blocksRaycasts = false
    end
  end
end

function M:on_disable()
  base.on_disable(self)
  self._locating = false
  local group = self:_get_scroll_canvas_group()
  if group then
    group.alpha = 1
    group.blocksRaycasts = true
  end
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:update(delta_time)
  base.update(self, delta_time)
  if self._locating then
    self:_locate_current_fav_level()
  end
end

function M:refresh_view(data)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_mask, pack(self, self.close_self))
  self:bind_callback(self._btn_close, pack(self, self.close_self))
end

function M:refresh_detail()
  if npc_favour_module._last_level == nil then
    npc_favour_module:init_npc_all_start_favour_data()
  end
  local need_anim = false
  if self._fav_lv > npc_favour_module._last_level[self._npc_id] then
    npc_favour_module._last_level[self._npc_id] = self._fav_lv
    need_anim = true
  end
  local total_count = #self._all_favor_cfgs
  for lv, cfgs in ipairs(self._all_favor_cfgs) do
    if self._detail_items[lv] == nil then
      self._detail_items[lv] = self:create_detail_items(cfgs)
    end
    local status = 0
    if lv <= self._fav_lv then
      status = 1
    elseif lv == self._fav_lv + 1 then
      status = 2
    end
    self._detail_items[lv]:refresh_detail(cfgs, status)
    if need_anim then
      if lv == self._fav_lv then
        self._detail_items[lv]._anim_level_up:SetTrigger("complete")
      elseif lv == self._fav_lv + 1 then
        self._detail_items[lv]._anim_level_up:SetTrigger("next")
      end
    end
  end
  local npc_cfg = npc_module:get_npc_cfg(self._npc_id)
  npc_module:set_npc_icon_by_path(self._img_avator, npc_cfg.iconnamesmall, self:get_load_proxy())
end

function M:create_detail_items(cfgs)
  local go = UIUtil.load_prefab_set_parent(self._trans_item, self._trans_item_parent)
  local item = self:add_panel("UI/CompanionStarDetail/Overview/StarMapDetailItem", go, {cfgs = cfgs})
  return item
end

function M:_get_scroll_canvas_group()
  if self._scroll_canvas_group == nil then
    self._scroll_canvas_group = UIUtil.find_canvas_group(self._trans_content, nil)
  end
  return self._scroll_canvas_group
end

local LOCATE_STABLE_FRAMES = 3
local LOCATE_MAX_FRAMES = 30

function M:_locate_current_fav_level()
  self._locate_frame_count = self._locate_frame_count + 1
  local content_height = self._trans_content.rect.height
  local viewport_height = self._trans_viewport.rect.height
  local offset = 0
  for lv, item in ipairs(self._detail_items) do
    if lv < self._fav_lv then
      offset = offset + item.rect_trans.rect.height + self._layout_content.spacing
    end
  end
  local target_norm
  if offset >= content_height - viewport_height then
    target_norm = 0
  else
    target_norm = 1 - offset / (content_height - viewport_height)
  end
  self._scroll_rect.velocity = Vector2.zero
  self._scroll_rect.verticalNormalizedPosition = target_norm
  local cur_norm = self._scroll_rect.verticalNormalizedPosition
  local norm_stable = self._locate_last_norm ~= nil and math.abs(cur_norm - self._locate_last_norm) < 0.001
  self._locate_last_norm = cur_norm
  self._locate_stable_count = norm_stable and self._locate_stable_count + 1 or 0
  if self._locate_stable_count >= LOCATE_STABLE_FRAMES or self._locate_frame_count >= LOCATE_MAX_FRAMES then
    self._locating = false
    local group = self:_get_scroll_canvas_group()
    if group then
      group.alpha = 1
      group.blocksRaycasts = true
    end
  end
end

return M
