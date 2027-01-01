local M = G.Class("BlueprintLevelUpDialog", G.UIWindow)
local base = G.UIWindow
local level_up_item_cls = "UI/BlueprintHabitat/BlueprintLevelUpItem"
local level_up_habitat_item_cls = "UI/BlueprintHabitat/BlueprintLevelUpHabitatItem"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/BlueprintHabitat/BlueprintLevelUpDialog"
  self.config.type = EUIType.Dialog
  self._level = 0
  self._info_items = {}
  self._habitat_items = {}
  self._unlock_habitat_ids = {}
end

function M:on_create()
  base.on_create(self)
  self:_bind_callbacks()
end

function M:on_open()
  base.on_open(self)
  self._level = self._extra_data and self._extra_data.level or 0
  self._unlock_habitat_ids = list_to_table(CsHabitatModuleUtil.TakeArchitectLevelUpUnlockHabitats(self._level))
  self:_refresh()
  self:_refresh_habitat_list()
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:_bind_callbacks()
  self:bind_close_btn(self._btn_close)
end

function M:_refresh()
  if not_null(self._txt_lv) then
    UIUtil.set_text_by_id(self._txt_lv, "Habitat_CurrentLevel", self._level)
  end
  local descriptions = {}
  local cfg = ExcelDataUtil.get_value(typeof(BHabitatLevelCfg), self._level)
  if cfg ~= nil then
    descriptions = lua_str_split(cfg.leveldescribetips or "", ";")
  end
  if #self._unlock_habitat_ids > 0 then
    table.insert(descriptions, UIUtil.get_text_by_id("Habitat_Unlock_tips", #self._unlock_habitat_ids))
  end
  for index = 1, #descriptions do
    local item = self._info_items[index]
    if item == nil then
      local trans = self._list_txt:AddItem(0)
      item = self:add_panel(level_up_item_cls, trans)
      self._info_items[index] = item
    end
    item:set_active(true)
    item:refresh(descriptions[index])
  end
  for index = #descriptions + 1, #self._info_items do
    self._info_items[index]:set_active(false)
  end
end

function M:_refresh_habitat_list()
  local count = #self._unlock_habitat_ids
  self._state_group:SetState(0 < count and 1 or 0)
  for index = 1, count do
    local item = self._habitat_items[index]
    if item == nil then
      local trans = self._list_habitat:AddItem(0)
      item = self:add_panel(level_up_habitat_item_cls, trans)
      self._habitat_items[index] = item
    end
    item:set_active(true)
    item:refresh(self._unlock_habitat_ids[index])
  end
  for index = count + 1, #self._habitat_items do
    self._habitat_items[index]:set_active(false)
  end
end

return M
