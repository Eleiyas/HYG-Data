local M = G.Class("GalacticBazaarDailyMissionTip", "UI/HUDInfo/HUDInfoUI/HUDInfoBaseUI")
local base = G.HUDInfoBaseUI

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/GalacticBazaar/GalacticBazaarDailyMissionTip"
  if tips_info_data == nil then
    require("UI/TipsInfo/TipsInfoData")
    tips_info_data:init()
  end
  self._show_time = 0
  self._showing = true
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  if not self._extra_data then
    return
  end
  self._showing = true
  self:_show_tips(self._extra_data)
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if not self._showing then
    return
  end
  if self._show_time and self._show_time > 0 then
    self._show_time = self._show_time - deltaTime
  else
    self._showing = false
    self:close_self()
  end
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_bg, pack(self, M._on_btn_bg_click))
end

function M:_on_btn_bg_click()
end

function M:_show_tips(txt)
  local duration = tips_info_data:get_delay_time()
  local task_name = txt[0]
  local task_type = txt[1]
  if task_type == "Startup" then
    UIUtil.set_text_by_id(self._txt_title, "Bizarre_StartUp_CompleteShow")
    UIUtil.set_image(self._img_icon, "UISprite/Load/GalacticBazaar/commonicon_100.png", self:get_load_proxy())
  end
  UIUtil.set_text(self._txt_name, task_name)
  self._task_type = task_type
  self._show_time = duration
end

return M
