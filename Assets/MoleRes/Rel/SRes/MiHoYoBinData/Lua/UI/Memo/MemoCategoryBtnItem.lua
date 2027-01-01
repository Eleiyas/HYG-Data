local M = G.Class("MemoCategoryBtnItem", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self._tab_type = 0
  self._category_id = 0
  self._brn_callback = nil
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
  self:refresh_tutorial_key(0)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_click, pack(self, M._on_btn_click_click))
end

function M:_on_btn_click_click()
  if self._brn_callback ~= nil then
    self._brn_callback(self._category_id, false)
  end
end

function M:refresh(tab_type, category_id)
  self._tab_type = tab_type
  self._category_id = category_id
  if self._tab_type == memo_module.tab_type.task then
    self._ui_state_group_icon:SetState(self._category_id)
  elseif self._tab_type == memo_module.tab_type.npc then
    local npc_cfg = npc_module:get_npc_cfg(self._category_id)
    if npc_cfg then
      self._ui_state_group_icon:SetState(3)
      npc_module:set_npc_icon_by_id(self._img_icon, self._category_id, self:get_load_proxy())
      npc_module:set_npc_name_by_id(self._txt_category_title, self._category_id)
    else
      self._ui_state_group_icon:SetState(0)
    end
  end
  self:refresh_red()
  UIUtil.set_active(self._img_icon_favour, CsMemoModuleUtil.GetCategoryTagShowState(tab_type, category_id))
end

function M:refresh_select_state()
  local is_select = self._category_id == memo_module:get_tab_select_category_id(self._tab_type)
  self._btn_click:SetSelect(is_select)
  if is_select and CsMemoModuleUtil.IsShowCategoryRedPoint(self._tab_type, self._category_id) then
    CsMemoModuleUtil.ClearCategoryRedPoint(self._tab_type, self._category_id)
    self:refresh_red()
  end
end

function M:refresh_red()
  local red_state = RedPointType.None
  if CsMemoModuleUtil.IsShowCategoryRedPoint(self._tab_type, self._category_id) then
    red_state = RedPointType.StrongRP
  end
  self._redpoint:ShowRedPoint(red_state)
end

function M:add_btn_click_callback(callback)
  self._brn_callback = callback
end

function M:refresh_tutorial_key(index)
  if index == 1 then
    self._tutorial_marker:ActiveDynamicTutorialKey(TutorialUIKey.Task_MemoNPCFirstTab)
  else
    self._tutorial_marker:DeactiveDynamicTutorialKey()
  end
end

return M
