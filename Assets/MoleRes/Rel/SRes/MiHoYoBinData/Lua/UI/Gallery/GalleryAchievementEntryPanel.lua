local M = G.Class("GalleryAchievementEntryPanel", G.UIPanel)
local base = G.UIPanel

function M:on_create()
  base.on_create(self)
  self:bind_callbacks()
end

function M:on_enable()
  base.on_enable(self)
end

function M:bind_callbacks()
end

function M:set_data(achievement_data)
  local cfg = ExcelDataUtil.get_value(typeof(BGalleryAchieveCfg), achievement_data.AchievementId)
  if not cfg then
    Logger.LogError("Failed to get BGalleryAchieveCfg for achievement_id: " .. tostring(achievement_data.AchievementId))
    return
  end
  local is_finish = achievement_data.IsFinish
  UIUtil.set_active(self._trans_unlock, is_finish)
  UIUtil.set_active(self._trans_locked, not is_finish)
  self:set_sequence(nil)
  if is_finish then
    UIUtil.set_image(self._img_badge, cfg.iconpath, self:get_load_proxy())
    UIUtil.set_text(self._txt_title, cfg.name)
    UIUtil.set_text(self._txt_desc, cfg.description)
    local timestamp = TextMapFormatUtil.FormatDateYMD(TimeUtil.GetUtcDateTimeFromUnixTimeSeconds(achievement_data.Timestamp):ToLocalTime())
    UIUtil.set_text(self._txt_time, timestamp)
  else
    UIUtil.set_image(self._img_badge_locked, cfg.unlockiconpath, self:get_load_proxy())
    UIUtil.set_text(self._txt_title_locked, cfg.name)
    local desc = cfg.description
    if cfg.type == 1 then
      local cond_val = CsConditionManagerUtil.GetAchieveConditionValue(achievement_data.Condition) or {}
      desc = string.format("%s (%d/%d)", desc, cond_val.curNum or 0, cond_val.needNum or 0)
    end
    UIUtil.set_text(self._txt_desc_locked, desc)
  end
end

function M:set_sequence(display_index)
  if not is_null(display_index) then
    UIUtil.set_active(self._trans_select, true)
    UIUtil.set_active(self._trans_sequence, true)
    UIUtil.set_text(self._txt_sequence, tostring(display_index))
  else
    UIUtil.set_active(self._trans_sequence, false)
    UIUtil.set_active(self._trans_select, false)
  end
end

function M:get_btn()
  return self._btn
end

return M
