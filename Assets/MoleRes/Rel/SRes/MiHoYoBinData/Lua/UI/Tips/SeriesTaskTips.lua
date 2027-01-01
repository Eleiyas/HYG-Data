local M = G.Class("SeriesTaskTips", "UI/HUDInfo/HUDInfoUI/HUDInfoBaseUI")
local base = G.HUDInfoBaseUI

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Tips/SeriesTaskTips"
  self._show_time = 0
end

function M:on_create()
  base.on_create(self)
end

function M:on_enable()
  base.on_enable(self)
  self:refresh()
end

function M:on_disable()
  base.on_disable(self)
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self._show_time > 0 then
    self._show_time = self._show_time - deltaTime
    if self._show_time <= 0 then
      self.binder:PlayExitAnim(pack(self, M.close_self))
    end
  end
end

function M:refresh()
  if self._show_time > 0 then
    return
  end
  local data = self:get_extra_data()
  local task_id = data.task_id
  local step_cfg = task_module:get_task_step_cfg_by_id(task_id)
  if is_null(step_cfg) then
    self._show_time = 0.1
    return
  end
  self._show_time = 3
  local str = ""
  if data.is_start then
    str = UIUtil.get_text_by_id("Memo_TaskBegin")
    self._ui_change_group:SetState(0)
  else
    str = UIUtil.get_text_by_id("Memo_TaskOver")
    self._ui_change_group:SetState(1)
  end
  if not is_null(step_cfg.MemoGrouping) and not is_null(step_cfg.MemoGrouping.groupTitle) then
    UIUtil.set_text(self._txt_des, string.format(str, step_cfg.MemoGrouping.groupTitle:ToStringExplicit()))
  end
  return
end

return M
