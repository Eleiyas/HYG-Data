local M = G.Class("MiTaiScoreLevelItem", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self.is_unlock = false
end

function M:on_create()
  base.on_create(self)
end

function M:on_enable()
  base.on_enable(self)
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

function M:refresh_data(cfg, max_score, previous_unlock)
  if not cfg then
    self:set_active(false)
    return
  end
  self.cfg = cfg
  local has_reward = false
  local level = tostring(self.cfg.level)
  UIUtil.set_text(self._txt_levelnum1, level)
  UIUtil.set_text(self._txt_levelnum2, level)
  self.is_unlock = max_score >= self.cfg.score
  local score = tostring(self.cfg.score)
  UIUtil.set_text(self._txt_score1, score)
  UIUtil.set_text(self._txt_score2, score)
  local timestamp = CsMiTaiModuleUtil.GetScoreLevelUnlockedTime(cfg.level)
  if timestamp and 0 < timestamp then
    local dateString = TextMapFormatUtil.FormatDateYMD(TimeUtil.GetUtcDateTimeFromUnixTimeSeconds(timestamp):ToLocalTime())
    UIUtil.set_text(self._txt_date, dateString)
  else
    UIUtil.set_text(self._txt_date, "")
  end
  if max_score >= self.cfg.score and mi_tai_score_module:check_score_level_unlock_status(self.cfg.level) then
    UIUtil.set_active(self._unlock_obj, false)
    UIUtil.set_active(self._locked_obj, true)
    self.binder:PlayAnimation("MitaiScoreLevelUnlock")
    mi_tai_score_module:record_score_level_unlock_status(self.cfg.level)
  else
    UIUtil.set_active(self._unlock_obj, max_score >= self.cfg.score)
    UIUtil.set_active(self._locked_obj, max_score < self.cfg.score)
  end
  local garland_id = self.cfg.garland_id
  local order_id = self.cfg.houseserverid
  local mail_id = self.cfg.letter
  if garland_id and garland_id ~= 0 then
    local item_cfg = ExcelDataUtil.get_value(typeof(BItemCfg), garland_id)
    if item_cfg then
      local des = UIUtil.get_text_by_id("MiTai_Score_Level_Reward_Type1")
      UIUtil.set_text(self._reward_txt1, des)
      UIUtil.set_text(self._reward_txt2, des)
      UIUtil.set_active(self._reward_txt1, true)
      UIUtil.set_active(self._reward_txt2, true)
      UIUtil.set_image(self._icon_reward1, item_cfg.icon, self:get_load_proxy())
      UIUtil.set_image(self._icon_reward2, item_cfg.icon, self:get_load_proxy())
      has_reward = true
    end
  else
    UIUtil.set_active(self._reward_txt1, false)
    UIUtil.set_active(self._reward_txt2, false)
  end
  UIUtil.set_active(self._icon_reward1, has_reward)
  UIUtil.set_active(self._icon_reward2, has_reward)
end

function M:text_to_star(text)
  local length = string.len(text)
  return string.rep("*", length)
end

function M:_press_pass_btn()
  if self.cfg then
    local cache_data = CsMiTaiModuleUtil.GetEvaluateResult(self.cfg.level)
    if cache_data then
      local extra_data = {
        cache_data = cache_data,
        back = function()
          self.holder:show_score_list()
        end
      }
      self.holder:hide_all()
      UIManagerInstance:open("UI/MiTaiScore/MiTaiResultPreviewDialog", extra_data)
    end
  end
end

return M
