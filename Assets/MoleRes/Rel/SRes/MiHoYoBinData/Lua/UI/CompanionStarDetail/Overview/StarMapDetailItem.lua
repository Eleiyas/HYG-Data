local M = G.Class("StarMapDetailItem", G.UIBase)
local base = G.UIBase

function M:on_create()
  base.on_create(self)
  local extra_data = self:get_extra_data()
  self._curr_lv_cfgs = extra_data and extra_data.cfgs or {}
  self._detial_item = {}
end

function M:on_enable()
  base.on_enable(self)
end

function M:set_data()
end

function M:refresh_detail(cfgs, status)
  self._curr_lv_cfgs = cfgs
  UIUtil.set_text(self._txt_like_level, self._curr_lv_cfgs[1].favorlevel)
  self._ui_state_group:SetState(status)
  local cur_favor_level_cfg = npc_favour_module:get_npc_favour_level_cfg(self._curr_lv_cfgs[1].favorlevel, self._curr_lv_cfgs[1].npcid)
  UIUtil.set_text(self._txt_unlock_content, cur_favor_level_cfg.favortitle)
  UIUtil.set_text_by_id(self._txt_unlock_title, "Companion_Star_Favor_Dialog_Lv", self._curr_lv_cfgs[1].favorlevel)
  for i = 1, #self._curr_lv_cfgs do
    if self._detial_item[i] == nil then
      self._detial_item[i] = self:create_detail_item()
    end
    if i ~= #self._curr_lv_cfgs then
      self._detial_item[i]:refresh_detail(self._curr_lv_cfgs[i], 1)
    else
      self._detial_item[i]:refresh_detail(self._curr_lv_cfgs[i], 0)
    end
  end
  for i = 1, #self._detial_item do
    if i <= #self._curr_lv_cfgs then
      UIUtil.set_active(self._detial_item[i].rect_trans, true)
    else
      UIUtil.set_active(self._detial_item[i].rect_trans, false)
    end
  end
end

function M:_add_btn_listener()
end

function M:create_detail_item()
  local go = UIUtil.load_prefab_set_parent(self._trans_item, self._trans_item_parent)
  local item = self.holder:add_panel("UI/CompanionStarDetail/Overview/StarMapRewardItem", go, {})
  return item
end

return M
