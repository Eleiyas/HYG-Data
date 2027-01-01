local M = G.Class("StarNpcOverviewFavorPanel", G.UIPanel)
local base = G.UIPanel
local feat_unlock_item_class = "UI/CompanionStarDetail/Overview/StarNpcOverviewFavorFeatItem"

local function build_refresh_context(npc_id)
  local ctx = {}
  ctx.npc_id = npc_id
  ctx.fav_lv = CsNpcGrowthModuleUtil.GetNpcFavourLv(ctx.npc_id)
  ctx.fav_num = CsNpcGrowthModuleUtil.GetNpcFavour(ctx.npc_id)
  ctx.max_fav_lv = npc_favour_module:get_npc_max_lv(ctx.npc_id)
  return ctx
end

local function build_refresh_context_from_parent(par_ctx)
  local ctx = {}
  ctx.npc_id = par_ctx.npc_id
  ctx.fav_lv = par_ctx.fav_lv or CsNpcGrowthModuleUtil.GetNpcFavourLv(ctx.npc_id)
  ctx.fav_num = par_ctx.fav_num or CsNpcGrowthModuleUtil.GetNpcFavour(ctx.npc_id)
  ctx.max_fav_lv = par_ctx.max_fav_lv or npc_favour_module:get_npc_max_lv(ctx.npc_id)
  return ctx
end

function M:init()
  base.init(self)
  self.npc_id = 0
  self._feat_unlock_items = {}
  self._ctx = nil
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
end

function M:show()
  base.show(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
end

function M:unregister_events()
  base.unregister_events(self)
end

function M:refresh(par_ctx)
  local ctx = self:_build_ctx(par_ctx)
  self._ctx = ctx
  self:_refresh_favor_lv(ctx)
  self:_refresh_favor_num(ctx)
  self:_refresh_favor_title(ctx)
  self:_refresh_favor_progress(ctx)
  self:_refresh_favor_next_lv_unlock(ctx)
  self:_refresh_accompany_val(ctx)
  self:_refresh_mission_desc(ctx)
  self._ctx.task_id = CsNpcGrowthModuleUtil.GetNpcFavourTaskId(self._ctx.npc_id)
  if ctx.fav_lv >= 3 and not CsCompanionStarModuleUtil.IsNpcCheckinOnIsland(ctx.npc_id) then
    UIUtil.set_active(self._trans_btn_goto, false)
  elseif npc_favour_module:get_can_memojump(self._ctx.npc_id, self._ctx.fav_lv) then
    UIUtil.set_active(self._trans_btn_goto, true)
  else
    UIUtil.set_active(self._trans_btn_goto, false)
  end
end

function M:_build_ctx(par_ctx)
  if not_null(par_ctx) then
    return build_refresh_context_from_parent(par_ctx)
  else
    local npc_id = self.holder.npc_id
    return build_refresh_context(npc_id)
  end
end

function M:_refresh_favor_lv(ctx)
  if not ctx.fav_lv then
    return
  end
  UIUtil.set_text(self._txt_favour_level, ctx.fav_lv)
end

function M:_refresh_favor_num(ctx)
  if not ctx.fav_num then
    return
  end
  UIUtil.set_text(self._txt_accompany_num, ctx.fav_num)
end

function M:_refresh_favor_title(ctx)
  local cur_favor_level_cfg = npc_favour_module:get_npc_favour_level_cfg(ctx.fav_lv, ctx.npc_id)
  if is_null(cur_favor_level_cfg) then
    return
  end
  UIUtil.set_text(self._txt_favor_title, cur_favor_level_cfg.favortitle)
end

function M:_refresh_favor_progress(ctx)
  local all_exp = CsNpcGrowthModuleUtil.GetNpcCurMaxLvExp(ctx.npc_id)
  if all_exp ~= 0 then
    UIUtil.set_text(self._txt_progress_num, ctx.fav_num .. "/" .. all_exp)
    local progress = ctx.fav_num / all_exp
    self._slider_progress.value = progress
  else
    UIUtil.set_text(self._txt_progress_num, "0/0")
    self._slider_progress.value = 0
  end
end

function M:_refresh_favor_next_lv_unlock(ctx)
  local feat_unlock_desc_cfgs = npc_favour_module:get_favor_reward_des_cfgs_with_zero(ctx.npc_id, ctx.fav_lv + 1)
  if is_null(feat_unlock_desc_cfgs) or #feat_unlock_desc_cfgs == 0 then
    UIUtil.set_active(self._trans_feat_group, false)
    return
  end
  UIUtil.set_active(self._trans_feat_group, true)
  for i = 1, #feat_unlock_desc_cfgs do
    self:_refresh_feat_unlock_item_at(i, feat_unlock_desc_cfgs[i])
  end
  for i = #feat_unlock_desc_cfgs + 1, #self._feat_unlock_items do
    self._feat_unlock_items[i]:set_active(false)
  end
end

function M:_refresh_feat_unlock_item_at(idx, cfg)
  local item = self:_get_feat_unlock_item_at(idx)
  if is_null(item) then
    return
  end
  item:set_active(true)
  item:refresh(cfg)
end

function M:_get_feat_unlock_item_at(idx)
  local item = self._feat_unlock_items[idx]
  if not item then
    local obj = idx == 1 and self._trans_feat_item.gameObject or UIUtil.load_prefab_set_parent(self._trans_feat_item, self._trans_feat_item_parent)
    item = self:add_panel(feat_unlock_item_class, obj.transform)
    self._feat_unlock_items[idx] = item
  end
  return item
end

function M:_refresh_accompany_val(ctx)
  if not ctx.fav_num then
    return
  end
  UIUtil.set_text(self._txt_accompany_num, ctx.fav_num)
end

function M:_refresh_mission_desc(ctx)
  local des = npc_favour_module:get_favor_head_lock_str(ctx.npc_id, ctx.fav_lv)
  if theme_season_module:is_npc_awaiting_season_rerun(ctx.npc_id) then
    des = UIUtil.get_text_by_id("ThemeSeason_UI_082")
  end
  UIUtil.set_text(self._txt_desc, des)
  UIUtil.set_text_by_id(self._txt_desc_not_check_in, "TalkNpcFavorLockHouse")
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_favour_info, pack(self, M._open_detail_favorite_dialog))
  self:bind_callback(self._btn_goto, pack(self, M._goto_task_page))
end

function M:_open_detail_favorite_dialog()
  UIManagerInstance:open("UI/CompanionStarDetail/Overview/StarMapDetailFavoriteDialog", {
    npc_id = self._ctx.npc_id,
    fav_lv = self._ctx.fav_lv
  })
end

function M:_goto_task_page()
  if self._ctx.task_id ~= 0 then
    if self._ctx.npc_id == 1010 and self._ctx.fav_lv == 2 then
      memo_module:open_memo_page(true, memo_module.tab_type.task, 1, self._ctx.task_id)
    else
      memo_module:open_memo_page(true, memo_module.tab_type.npc, self._ctx.npc_id, self._ctx.task_id)
    end
  end
end

return M
