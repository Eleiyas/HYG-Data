local M = G.Class("AccompanyingBtnTips", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Accompanying/AccompanyingBtnTips"
  self._foot_step_title = ""
end

function M:on_create()
  base.on_create(self)
  if not_null(self._btn_open_detail) then
    self:bind_callback(self._btn_open_detail, pack(self, M._on_btn_open_detail_click))
  end
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.on_foot_step_change_notify_companion, pack(self, self._on_foot_step_change_notify_companion))
end

function M:_on_foot_step_change_notify_companion()
  self:_refresh_foot_step()
end

function M:_refresh_foot_step()
  local is_open = accompanying_module:get_is_foot_step_opened()
  local total_foot_step = accompanying_module:get_total_foot_step()
  UIUtil.set_active(self._txt_statenum, not is_open or 0 < total_foot_step)
  if not is_open then
    UIUtil.set_text_by_id(self._txt_statenum, "FRIEND_COMPANION_UNLOCK_TIPS")
  elseif 0 < total_foot_step then
    UIUtil.set_text(self._txt_statenum, self._foot_step_title .. tostring(total_foot_step))
  end
end

function M:refresh_view()
  if not_null(self._text_state) then
    local role = CsGameplayUtilitiesReactionUtil.GetMutualBenefitRole()
    UIUtil.set_active(self._img_icon_leader, role ~= 0 and role == 1)
    UIUtil.set_active(self._img_icon_follow, role ~= 0 and role ~= 1)
    if role == 0 then
      UIUtil.set_text(self._text_state, "")
      return
    end
    if role == 1 then
      UIUtil.set_text_by_id(self._text_state, "FRIEND_COMPANION_STATUS_LEADING")
    else
      UIUtil.set_text_by_id(self._text_state, "FRIEND_COMPANION_STATUS_FOLLOWING")
    end
  end
  self._foot_step_title = UIUtil.get_text_by_id("FRIEND_COMPANION_FOOTPRINT_COUNT")
  self:_refresh_foot_step()
end

function M:_on_btn_open_detail_click()
  accompanying_module:open_dialog()
end

return M
