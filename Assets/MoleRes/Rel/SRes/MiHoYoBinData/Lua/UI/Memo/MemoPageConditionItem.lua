local M = G.Class("MemoPageConditionItem", "UI/Memo/MemoConditionItemBase")
local base = G.MemoConditionItemBase

function M:init()
  base.init(self)
end

function M:on_create()
  base.on_create(self)
  if not is_null(self._btn_help_dark) then
    self:bind_callback(self._btn_help_dark, pack(self, M._on_btn_help_dark_click))
  end
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:_on_btn_help_dark_click()
  local node = not is_null(self.condition_info) and self.condition_info.node or nil
  if is_null(node) or not node:HasTutorialHandbook() then
    return
  end
  tutorial_module:open_tutorial_handbook_page_with_tutorial_id(node.tutorialModuleId, node.tutorialGroupId, node.tutorialId)
end

function M:refresh_cfg_ui(node)
  base.refresh_cfg_ui(self, node)
  self:_refresh_help_btn(node)
end

function M:_refresh_help_btn(node)
  if is_null(self._btn_help_dark) then
    return
  end
  local is_show = not is_null(node) and node:HasTutorialHandbook()
  UIUtil.set_active(self._btn_help_dark, is_show)
end

function M:play_finish_anim()
  if is_null(self.condition_info) or is_null(self.condition_info.node) or not self.condition_info.node.isShowPlan then
    return
  end
end

function M:set_txt_panel(plan_str)
  local ui_state = 0
  if self._is_freeze then
    ui_state = 3
  elseif self._is_finish then
    ui_state = 1
    plan_str = ""
  else
    local is_in_self_or_public_world = player_module:is_local_player_scene_owner() or level_module:is_cur_public_scene()
    if self.condition_info:OnlyInSelfWorld() and not is_in_self_or_public_world then
      ui_state = 2
    end
  end
  self._ui_state_group_condition:SetState(ui_state)
  self:set_txt_des(plan_str)
end

return M
