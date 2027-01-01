local M = G.Class("BlueprintHUDDetailPanel", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
end

function M:set_active(is_active)
  base.set_active(self, is_active)
end

function M:refresh_view(blueprint_data, blueprint_cfg, blueprint_level_cfg, item_cfg)
  UIUtil.set_image(self._img_icon, blueprint_level_cfg.showitemicon, self:get_load_proxy())
  UIUtil.set_text(self._txt_name, item_cfg.name)
  self._extra_data = {
    blueprint_guid = blueprint_data.BasicData.Guid
  }
  UIUtil.set_active(self._btn_design, self.holder:is_main_page_host())
end

function M:_add_ui_listener()
  if self._btn_hide_detail then
    self:bind_callback(self._btn_hide_detail, pack(self, M._on_btn_hide_detail_click))
  end
  self:bind_callback(self._btn_design, pack(self, M._on_btn_design_click))
end

function M:_show_reward()
  local blueprint_guid = self._extra_data and self._extra_data.blueprint_guid
  if not blueprint_guid then
    return
  end
  UIManagerInstance:open("UI/Blueprint/BlueprintEvaluationRewardPage", {blueprint_guid = blueprint_guid})
end

function M:_on_btn_hide_detail_click()
  self.holder:set_detail_show(false)
end

function M:_on_btn_design_click()
  UIManagerInstance:open("UI/Blueprint/BlueprintDesignPage", {
    blueprint_guid = self._extra_data and self._extra_data.blueprint_guid
  })
end

return M
