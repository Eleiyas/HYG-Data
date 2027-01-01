local M = G.Class("XmeisheXoidseSingleRewardPanel", G.UIPanel)
local base = G.UIPanel
local EffectPath = "Effects/Other/Eff_Cloth_T00Light"

function M:init()
  base.init(self)
  self._tag_item_list = {}
end

function M:on_create()
  base.on_create(self)
  UIUtil.set_active(self._trans_tag_item, false)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_bg, pack(self, M._on_btn_bg_click))
end

function M:_on_btn_bg_click()
  self.holder:show_next_reward()
end

function M:refresh_view(reward)
  if is_null(reward) or is_null(reward.RewardItemList) then
    return
  end
  local reward_list = list_to_table(reward.RewardItemList)
  if is_null(reward_list) or #reward_list <= 0 then
    return
  end
  local reward_item = reward_list[1]
  local item_id = reward_item.ItemConfigId
  self._cur_item_id = item_id
  if self:_can_show_model(item_id) then
    ModelPreviewManagerIns:show_item_by_id(self._trans_drag_area, item_id, nil, {
      view_name = self.__cname
    })
  else
  end
  UIUtil.set_text(self._txt_name, item_module:get_item_name_by_id(item_id))
  local id_cfg = ExcelDataUtil.get_value(typeof(BIdCfg), item_id)
  local tag_list = lua_str_split(id_cfg.tag_type, ",")
  for index, tag in ipairs(tag_list) do
    local tag_item = self._tag_item_list[index]
    if not tag_item then
      local go = UIUtil.load_prefab_set_parent(self._trans_tag_item, self._trans_tag_parent)
      tag_item = UIUtil.get_mono_binder_field(go.transform)
      tag_item.game_obj = go
      self._tag_item_list[index] = tag_item
    end
    UIUtil.set_active(tag_item.game_obj, true)
    self:_refresh_tag_item(tag_item, tag)
  end
  for i = #tag_list + 1, #self._tag_item_list do
    UIUtil.set_active(self._tag_item_list[i].game_obj, false)
  end
  local config_id = self.holder:get_extra_data().config_id
  local xmeishe_xoidse_period_data = CsXmeisheXoidseModuleUtil.GetPeriodDataByItemCfgId(config_id)
  local xmeishe_xoidse_info_cfg = ExcelDataUtil.get_value(typeof(BXmeisheXoidseInfoCfg), config_id)
  local xmeishe_xoidse_cfg = ExcelDataUtil.get_value(typeof(BXmeisheXoidseCfg), config_id, 2)
  local xmeishe_xoidse_content_cfgs = ExcelDataUtil.get_value(typeof(BXmeisheXoidseContentCfg), config_id)
  if is_null(xmeishe_xoidse_info_cfg) or is_null(xmeishe_xoidse_period_data) or is_null(xmeishe_xoidse_cfg) or is_null(xmeishe_xoidse_content_cfgs) then
    return
  end
  local base_random_pool_id = xmeishe_xoidse_cfg.randompoolid
  local random_pool_cfg_list = dic_to_list_table(ExcelDataUtil.get_value(typeof(BRandomPoolCfg), base_random_pool_id))
  local all_count = random_pool_cfg_list and #random_pool_cfg_list or 0
  local item_config_list = list_to_table(xmeishe_xoidse_period_data.ItemConfigIdList)
  local collect_count = #item_config_list
  for _, content_cfg in pairs(xmeishe_xoidse_content_cfgs) do
    if table.contains(item_config_list, content_cfg.normalcontentid) and table.contains(item_config_list, content_cfg.specialcontentid) then
      collect_count = collect_count - 1
    end
  end
  UIUtil.set_text(self._txt_procress, collect_count)
  UIUtil.set_text(self._txt_total, string.format("/%d", all_count))
  self._slider_progress.value = 0 < all_count and collect_count / all_count or 0
  local cfgs = ExcelDataUtil.get_table(typeof(BThemeSeasonXmeisheXoidseCfg))
  for _, cfgs_by_season in ipairs(cfgs) do
    for _, cfg in ipairs(cfgs_by_season) do
      if cfg.xmeishexoidseid == config_id then
        UIUtil.set_image(self._img_icon, cfg.xmeishexoidseimgpath, self:get_load_proxy())
        break
      end
    end
  end
end

function M:_can_show_model(item_id)
  local model_path = BEntityCfg.GetDisplayAssetPath(item_id)
  if string.is_valid(model_path) then
    return true
  end
  return false
end

function M:_refresh_tag_item(tag_item, tag)
  local tag_name = TagUtil.get_tag_name_in_game_by_string(tag)
  UIUtil.set_text(tag_item._txt_tag, tag_name)
end

return M
