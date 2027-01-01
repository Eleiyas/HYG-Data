local M = G.Class("PhotographyExpressionPanel", G.UIPanel)
local base = G.UIPanel
local PhotographyMode = {
  ThirdPerson = 1,
  FirstPerson = 2,
  SelfPortrait = 3
}
local item_cls = "UI/Photography/PhotographyExpressionItem"

function M:init()
  base.init(self)
  self.config.input_penetrate = false
  self._unlock_cfgs = {}
  self._cur_select = 0
  self._items = {}
  self._ui_state_entered = false
  self._ui_state_tag = nil
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self._reaction_cfgs = ExcelDataUtil.get_table(typeof(BReactionCfg))
end

function M:on_enable()
  base.on_enable(self)
  self:_enter_ui_state()
  self:refresh()
end

function M:on_disable()
  base.on_disable(self)
  self:_exit_ui_state()
end

function M:on_release()
  if self._ui_state_entered then
    Logger.LogWarning(string.format("[UIState] %s 释放时仍持有 UI 状态(未经过 on_disable), 在 on_release 兜底 exit", self.__cname))
    self:_exit_ui_state()
  end
  base.on_release(self)
end

function M:_enter_ui_state()
  if self._ui_state_entered then
    return
  end
  local entrance_tag = Lua3CUtil.get_ui_state_tag_by_entrance(FunctionEntranceType.ChatAction)
  local used_tag = Lua3CUtil.enter_ui_state(self.__cname, entrance_tag)
  if used_tag ~= nil then
    self._ui_state_entered = true
    self._ui_state_tag = used_tag
  end
end

function M:_exit_ui_state()
  if not self._ui_state_entered then
    return
  end
  local used_tag = self._ui_state_tag
  self._ui_state_entered = false
  self._ui_state_tag = nil
  Lua3CUtil.exit_ui_state(self.__cname, used_tag)
end

function M:register_events()
  base.register_events(self)
end

function M:unregister_events()
  base.unregister_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
  self:bind_input_and_btn(ActionType.Act.OpenChatAction, self._btn_close)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  self:bind_callback(self._btn_click_mask, pack(self, M._on_btn_close_click))
end

function M:_on_btn_close_click()
  self:set_active(false)
end

function M:refresh()
  if not CsGameplayUtilitiesReactionUtil.CanGetReactionInfoFromActorAGuid(player_module:get_player_guid()) then
    self._cur_select = 0
  end
  self:_refresh_unlock_data()
  self._grid_scroller:Init(pack(self, M.refresh_item), #self._unlock_cfgs)
end

function M:clear_select()
  self._cur_select = 0
end

function M:_refresh_unlock_data()
  table.clear(self._unlock_cfgs)
  for _, cfg in pairs(self._reaction_cfgs) do
    if self:_cfg_filter(cfg) then
      table.insert(self._unlock_cfgs, cfg)
    end
  end
end

function M:_cfg_filter(cfg)
  if cfg == nil then
    return false
  end
  local cur_mode = self.holder._photography_mode
  if cur_mode == PhotographyMode.ThirdPerson then
    return CsGameplayUtilitiesReactionUtil.CheckReactionUnlock(cfg.id)
  end
  if cur_mode == PhotographyMode.SelfPortrait then
    return cfg.dontshow == 2
  end
  return false
end

function M:refresh_item(trans, index)
  index = index + 1
  local item_id = trans:GetInstanceID()
  local cls = self._items[item_id]
  if cls == nil then
    cls = self:add_panel(item_cls, trans)
    self._items[item_id] = cls
  end
  local cfg = self._unlock_cfgs[index]
  cls:set_active(true)
  cls:refresh(cfg, self._cur_select)
  CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self._trans_content)
end

function M:on_expression_change(id)
  self._cur_select = id
  self:set_active(false)
  self.holder:expression_selected(id)
  local cur_mode = self.holder._photography_mode
  if cur_mode == PhotographyMode.ThirdPerson then
    CsGameplayUtilitiesReactionUtil.EnterReactionState(player_module:get_player_guid(), id)
  end
  if cur_mode == PhotographyMode.SelfPortrait then
    self.holder:change_self_portrait_pos(id)
  end
end

return M
