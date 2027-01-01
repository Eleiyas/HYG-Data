local M = G.Class("HUDCodexAchieveTip", "UI/HUDInfo/HUDInfoUI/HUDInfoBaseUI")
local base = G.HUDInfoBaseUI
local ProgressTweenTime = 0.5
local HudSubType = {
  unlock = 1,
  package_complete = 2,
  topic_done = 3,
  star_upgrade = 4,
  max_size = 5,
  color_variant = 6
}
local UpdateTipTitle = {
  [HudSubType.unlock] = "Codex_HUD_ItemUnlock",
  [HudSubType.package_complete] = "Codex_HUD_PackageComplete",
  [HudSubType.topic_done] = "Codex_HUD_TopicDone",
  [HudSubType.star_upgrade] = "Codex_HUD_StarUpgrade",
  [HudSubType.max_size] = "Codex_HUD_MaxSize",
  [HudSubType.color_variant] = "Codex_HUD_ColorVariant"
}
local CondState = {
  unlock = 0,
  star_upgrade = 1,
  max_size = 2,
  no_group = 3,
  unlock_max_size_with_group = 4,
  unlock_max_size_no_group = 5,
  fruit_king_color_variant_unlock = 6,
  color_variant_max_size = 7
}
local ColorState = {normal = 0, color_variant = 1}

local function is_fruit_king_color_variant_unlock(data, sub_type)
  return sub_type == HudSubType.unlock and data.Type == CodexDataType.Plant and data.IsFruitKingColorVariant == true
end

local function is_fruit_king_color_variant_collection(data, sub_type)
  if not is_fruit_king_color_variant_unlock(data, sub_type) then
    return false
  end
  local base_item_id = data.FruitKingBaseCodexItemId or 0
  if base_item_id <= 0 then
    return false
  end
  local base_data = codex_module:get_data_by_id(base_item_id)
  return not_null(base_data) and base_data.IsUnlocked == true
end

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Codex/CodexAchieveTip"
  self._progress_tween = nil
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self:_refresh_view()
  local CODEX_HUD_TIP_DURATION_ID = 182
  local _show_time_cfg = ExcelDataUtil.get_value(typeof(BPlayerCfg), CODEX_HUD_TIP_DURATION_ID)
  local ShowTime = not_null(_show_time_cfg) and _show_time_cfg.value > 0 and _show_time_cfg.value or 3000
  self:start_close_timer(ShowTime / 1000)
end

function M:on_disable()
  base.on_disable(self)
  self:_kill_tween()
end

function M:on_level_prepare()
  self:resume_close_timer()
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaOpenLoadingScene, function()
    self:pause_close_timer()
  end)
  self:add_lua_listener(lua_event_module.event_type.on_level_prepare, pack(self, M.on_level_prepare))
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_bg, pack(self, M._on_btn_bg_click))
end

function M:_on_btn_bg_click()
end

function M:_refresh_view()
  if not self._extra_data then
    return
  end
  local id = self._extra_data.id
  local data = self._extra_data.data
  local sub_type = self._extra_data.hud_sub_type or HudSubType.unlock
  item_module:set_item_icon(self._img_icon, id, nil, nil, self:get_load_proxy())
  if is_null(data) then
    return
  end
  self:_kill_tween()
  local is_fruit_king_variant_unlock = is_fruit_king_color_variant_unlock(data, sub_type)
  local is_fruit_king_variant_collection = is_fruit_king_color_variant_collection(data, sub_type)
  local text_id = is_fruit_king_variant_collection and UpdateTipTitle[HudSubType.color_variant] or UpdateTipTitle[sub_type]
  UIUtil.set_text_by_id(self._txt_title, text_id)
  UIUtil.set_text(self._txt_name, data.IdCfg.name)
  if not_null(data.ItemCfg) then
    self._state_group_quality:SetState(data.ItemCfg.rank)
  end
  if not_null(self._state_group_color) then
    local is_color_variant = self._extra_data.is_color_variant and not is_fruit_king_variant_unlock or is_fruit_king_variant_collection
    local color_state = is_color_variant and ColorState.color_variant or ColorState.normal
    self._state_group_color:SetState(color_state)
  end
  if sub_type == HudSubType.unlock then
    self:_refresh_unlock(data, is_fruit_king_variant_unlock)
  elseif sub_type == HudSubType.package_complete or sub_type == HudSubType.topic_done then
    self._state_group_cond:SetState(CondState.unlock)
  elseif sub_type == HudSubType.star_upgrade then
    self:_refresh_star_upgrade(data)
  elseif sub_type == HudSubType.max_size then
    self._state_group_cond:SetState(CondState.max_size)
    self:_refresh_max_size(data)
  elseif sub_type == HudSubType.color_variant then
    self:_refresh_color_variant(data)
  end
  if data.Type ~= CodexDataType.Creature and not_null(self._trans_star_list) then
    UIUtil.set_active(self._trans_star_list, false)
  end
end

function M:_refresh_unlock(data, is_fruit_king_variant_unlock)
  local extra = self._extra_data
  local has_set = extra.set_name or extra.set_progress
  if is_fruit_king_variant_unlock then
    self._state_group_cond:SetState(CondState.fruit_king_color_variant_unlock)
  elseif extra.is_first_max_size then
    local state = has_set and CondState.unlock_max_size_with_group or CondState.unlock_max_size_no_group
    self._state_group_cond:SetState(state)
    self:_refresh_max_size(data)
  else
    self._state_group_cond:SetState(has_set and CondState.unlock or CondState.no_group)
  end
  if data.Type == CodexDataType.Creature then
    local creature = data.ServerData and data.ServerData.Creature
    local max_stars = not_null(creature) and creature.MaxStars or 0
    self:_refresh_star_list(max_stars)
  end
  self:_set_group_progress(extra)
end

function M:_refresh_color_variant(data)
  if self._extra_data.is_first_max_size then
    self._state_group_cond:SetState(CondState.color_variant_max_size)
    self:_refresh_max_size(data)
  else
    self._state_group_cond:SetState(CondState.no_group)
  end
  local creature = data.ServerData and data.ServerData.Creature
  local max_stars = not_null(creature) and creature.MaxStars or 0
  self:_refresh_star_list(max_stars)
end

function M:_refresh_star_upgrade(data)
  self._state_group_cond:SetState(CondState.star_upgrade)
  local new_stars = self._extra_data.new_max_stars or 0
  self:_refresh_star_list(new_stars)
end

function M:_refresh_star_list(count)
  if is_null(self._trans_star_list) or is_null(self._trans_item_star) then
    return
  end
  UIUtil.set_active(self._trans_item_star, false)
  if self._star_objs == nil then
    self._star_objs = {}
  end
  for i = 1, count do
    if i > #self._star_objs then
      local go = UIUtil.load_prefab_set_parent(self._trans_item_star, self._trans_star_list)
      table.insert(self._star_objs, go)
    end
    UIUtil.set_active(self._star_objs[i], true)
  end
  for i = count + 1, #self._star_objs do
    UIUtil.set_active(self._star_objs[i], false)
  end
end

function M:_refresh_max_size(data)
  if not_null(self._txt_max) and not_null(data) then
    local unit_text = UIUtil.get_text_by_id("Codex_SizeCM")
    UIUtil.set_text_by_id(self._txt_max, "Codex_Creature_Size_CM", TextMapFormatUtil.FormatDecimal(data.Size, 2))
  end
end

function M:_set_group_progress(extra)
  local has_set = extra.set_name or extra.set_progress
  if not has_set then
    if not_null(self._slider_group_progress) then
      UIUtil.set_active(self._slider_group_progress, false)
    end
    return
  end
  if extra.set_name and not_null(self._txt_group_name) then
    UIUtil.set_text(self._txt_group_name, extra.set_name)
  end
  if extra.set_progress and not_null(self._slider_group_progress) then
    UIUtil.set_active(self._slider_group_progress, true)
    local cur = extra.set_progress.cur or 0
    local max = extra.set_progress.max or 1
    local prev = math.max(0, cur - 1)
    local from_val = 0 < max and prev / max or 0
    local to_val = 0 < max and cur / max or 0
    self._slider_group_progress.value = from_val
    self._progress_tween = UIUtil.dt_to_anim(from_val, to_val, ProgressTweenTime, function(v)
      if not_null(self._slider_group_progress) then
        self._slider_group_progress.value = v
      end
    end)
    UIUtil.set_text(self._txt_progress, cur .. "/" .. max)
  end
end

function M:_kill_tween()
  if self._progress_tween then
    self._progress_tween:Kill(false)
    self._progress_tween = nil
  end
end

return M
