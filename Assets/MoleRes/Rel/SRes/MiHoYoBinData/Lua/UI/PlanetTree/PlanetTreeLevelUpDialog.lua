local M = G.Class("PlanetTreeLevelUpDialog", G.UIWindow)
local base = G.UIWindow
local CampsiteTaskId = 5003

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/PlanetTree/PlanetTreeLevelUpPopDialog"
  self.config.type = EUIType.Page
end

function M:on_create()
  base.on_create(self)
  self:bind_callbacks()
end

function M:on_enable()
  base.on_enable(self)
  self._level = self._extra_data ~= nil and self._extra_data.complete_level or CsPlanetTreeModuleUtil.GetPlanetTreeLevel()
  UIUtil.set_text(self._txt_level, tostring(self._level))
  if self._level == planet_tree_module:get_max_level() then
    self._state_group:SetState(1)
  else
    self._state_group:SetState(0)
  end
  local target_entity = CsPlanetTreeUtil.GetCurPlanetTreeEntity()
  if task_module:task_is_finish(CampsiteTaskId) then
    CsGameplayUtilitiesCameraUtil.PushStateAndSetTargetByEntity("UIPlanetTreeLevelUpLeft", target_entity, target_entity)
  else
    CsGameplayUtilitiesCameraUtil.PushStateAndSetTargetByEntity("UIPlanetTreeLevelUp", target_entity, target_entity)
  end
end

function M:on_disable()
  base.on_disable(self)
  CsTutorialManagerUtil.TriggerTutorialTrackingPoint(TutorialTrackingPoint.PlanetTree_TreeUpDialogOff)
  if task_module:task_is_finish(CampsiteTaskId) then
    CsGameplayUtilitiesCameraUtil.PopState("UIPlanetTreeLevelUpLeft")
  else
    CsGameplayUtilitiesCameraUtil.PopState("UIPlanetTreeLevelUp")
  end
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_on_btn_return_click()
  local extra_data = self._extra_data
  self:close_self()
  planet_tree_module:return_from_level_up_dialog(extra_data)
end

function M:bind_callbacks()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_return_click))
end

return M
