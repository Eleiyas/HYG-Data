local M = G.Class("MiTaiResultPreviewDialog", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/MiTaiScore/MiTaiResultPage"
  self.config.type = EUIType.Dialog
  self._is_close = false
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  self:_refresh()
  CsHYGGlobalPostProcessManagerUtil.EnableBlur(0, 0.4)
end

function M:on_disable()
  base.on_disable(self)
  if self._close_callback then
    self._close_callback()
    self._close_callback = nil
  end
  CsHYGGlobalPostProcessManagerUtil.DisableBlur()
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_close, function()
    self:_on_btn_close_click()
  end)
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  UIManagerInstance:close(self.guid)
end

function M:_refresh()
  local extra_data = self:get_extra_data()
  if extra_data then
    self._close_callback = extra_data.back
    local cache_data = extra_data.cache_data
    local timestamp = CsMiTaiModuleUtil.GetScoreLevelUnlockedTime(cache_data.level)
    if timestamp and 0 < timestamp then
      local dateString = TextMapFormatUtil.FormatDateYMD(TimeUtil.GetUtcDateTimeFromUnixTimeSeconds(timestamp):ToLocalTime())
      UIUtil.set_text(self._txt_date, dateString)
    else
      UIUtil.set_text(self._txt_date, "")
    end
    UIUtil.set_active(self._pass_obj, true)
    UIUtil.set_active(self._new_record_obj, false)
    local level_cfg = mi_tai_score_module:get_score_level_cfg(cache_data.score)
    if level_cfg then
      UIUtil.set_text(self._txt_title, level_cfg.des)
    else
      UIUtil.set_text(self._txt_title, "")
    end
    UIUtil.set_text(self._txt_score, tostring(cache_data.score))
    UIUtil.set_active(self._img, false)
    CsUIUtil.LoadDiskSprite(cache_data.imgPath, function(sprite)
      if sprite then
        UIUtil.set_active(self._img, true)
        UIUtil.set_image(self._img, sprite, self:get_load_proxy())
      else
      end
    end)
  end
end

return M
