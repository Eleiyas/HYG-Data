local M = G.Class("HUDLemiAchieveUI", "UI/HUDInfo/HUDInfoUI/HUDInfoBaseUI")
local base = G.HUDInfoBaseUI
local ShowTime = 2

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/LeMiAchieve/FootprintAchieveTip"
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self:_refresh_view()
  self:start_close_timer(ShowTime)
end

function M:on_disable()
  base.on_disable(self)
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

function M:_refresh_view()
  if not self._extra_data then
    return
  end
  local server_data = le_mi_achievement_module:get_cur_achieve_data_by_id(self._extra_data.id)
  local achieve_cfg = le_mi_achievement_module:get_achieve_cfg_by_id_index(self._extra_data.id, server_data.GroupStepId)
  UIUtil.set_text_by_id(self._txt_title, achieve_cfg.achievetitle)
  local group_cfg = le_mi_achievement_module:get_achieve_group_cfg_by_id(self._extra_data.id)
  UIUtil.set_image(self._img_icon, group_cfg.mainicon, self:get_load_proxy())
end

function M:_on_btn_bg_click()
end

return M
