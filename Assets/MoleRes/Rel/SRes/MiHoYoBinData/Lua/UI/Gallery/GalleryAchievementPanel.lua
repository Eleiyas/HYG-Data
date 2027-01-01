local M = G.Class("GalleryAchievementPanel", G.UIWindow)
local base = G.UIWindow
local gallery_util = require("UI/Gallery/GalleryUtil")
local gallery_achievement_edit_panel_class = "UI/Gallery/GalleryAchievementEditPanel"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Gallery/GalleryAchievementPanel"
  self.config.type = EUIType.Dialog
end

function M:on_create()
  base.on_create(self)
  self._badge_small_panels = {}
  self._badge_slot_panels = {}
  self:bind_callbacks()
end

function M:on_enable()
  base.on_enable(self)
  local player_name = player_module:get_player_data().playerServerData.NameID
  UIUtil.set_text(self._txt_player_name, player_name)
  UIUtil.set_text(self._txt_find_num, CsGalleryModuleUtil.GetTotalGainNum())
  UIUtil.set_text(self._txt_donate_num, CsGalleryModuleUtil.GetTotalDonationNum())
  local join_time = OpenStateUtil.GetStateOpenTime(OpenStateType.OpenStateMuseum)
  local formatted_join_time = TextMapFormatUtil.FormatDateYMD(TimeUtil.GetUtcDateTimeFromUnixTimeSeconds(join_time):ToLocalTime())
  UIUtil.set_text(self._txt_join_time, formatted_join_time)
  self:_load_museum_achievements()
  self:refresh_badget_panel()
  self:refresh_recent_achievement_panel()
  gallery_util.add_coin_panel(self, self._trans_root_coin)
end

function M:_load_museum_achievements()
  self._museum_achievements = dic_to_table(CsGalleryModuleUtil.MuseumAchievements)
  for k, v in pairs(self._museum_achievements) do
    if not v.IsUnlock then
      self._museum_achievements[k] = nil
    end
  end
end

function M:refresh_badget_panel()
  self._slot_achievement_map = dic_to_table(CsGalleryModuleUtil.AchievementDisplayMap)
  gallery_util.refresh_badget_slot_panels(self, self._badge_slot_panels, self._slot_achievement_map, self._trans_slot_list)
end

function M:refresh_recent_achievement_panel()
  self._recent_achievements_list = {}
  for k, v in pairs(self._museum_achievements) do
    if v.IsUnlock and v.IsFinish then
      table.insert(self._recent_achievements_list, v)
    end
  end
  table.sort(self._recent_achievements_list, function(a, b)
    return a.Timestamp > b.Timestamp
  end)
  local achievement_num = table.count(self._recent_achievements_list)
  if achievement_num == 0 then
    UIUtil.set_active(self._trans_recent_list, false)
    UIUtil.set_active(self._trans_empty_achievement, true)
  else
    UIUtil.set_active(self._trans_recent_list, true)
    UIUtil.set_active(self._trans_empty_achievement, false)
    for i = 1, math.min(achievement_num, gallery_util.max_display_badget_num) do
      local badge_panel
      if self._badge_small_panels[i] then
        badge_panel = self._badge_small_panels[i]
      else
        badge_panel = UIUtil.load_prefab_set_parent(self._trans_badge_small, self._trans_recent_list, "Badge_" .. tostring(i), false)
        badge_panel.transform:SetSiblingIndex(badge_panel.transform.parent.childCount - 2)
        self._badge_small_panels[i] = badge_panel
      end
      local achievement_data = self._recent_achievements_list[i]
      if achievement_data then
        local icon_path = ExcelDataUtil.get_value(typeof(BGalleryAchieveCfg), achievement_data.AchievementId).iconpath
        UIUtil.set_image(badge_panel, icon_path, self:get_load_proxy())
      end
    end
    for i = achievement_num + 1, #self._badge_small_panels do
      UIUtil.destroy_go(self._badge_small_panels[i])
      self._badge_small_panels[i] = nil
    end
    if 5 < achievement_num then
      UIUtil.set_active(self._trans_else_badge, true)
      UIUtil.set_text(self._txt_else_badge_num, tostring(achievement_num - gallery_util.max_display_badget_num))
    else
      UIUtil.set_active(self._trans_else_badge, false)
    end
  end
end

function M:_close_self()
  self:close_self()
end

function M:_open_edit_panel()
  local extra_data = {
    museum_achievements = self._museum_achievements,
    slot_achievement_map = self._slot_achievement_map
  }
  UIManagerInstance:open(gallery_achievement_edit_panel_class, extra_data)
end

function M:bind_callbacks()
  self:bind_callback(self._btn_return, pack(self, M._close_self))
  self:bind_callback(self._btn_edit_panel, pack(self, M._open_edit_panel))
  EventCenter.LuaAddListener(EventID.OnSyncMuseumAchievementDataNotify, pack(self, self._on_sync_museum_achievement_data_notify))
  EventCenter.LuaAddListener(EventID.OnSetDisplayAchievementRsp, pack(self, self._on_set_display_achievement_rsp))
end

function M:_on_sync_museum_achievement_data_notify()
  self:_load_museum_achievements()
  self:refresh_badget_panel()
  self:refresh_recent_achievement_panel()
end

function M:_on_set_display_achievement_rsp()
  self:refresh_badget_panel()
end

return M
