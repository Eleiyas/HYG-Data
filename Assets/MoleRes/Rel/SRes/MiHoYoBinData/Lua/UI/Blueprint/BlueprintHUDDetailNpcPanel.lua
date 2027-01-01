local M = G.Class("BlueprintHUDDetailNpcPanel", G.UIPanel)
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

function M:refresh_view(blueprint_data, blueprint_cfg, blueprint_level_cfg, item_cfg)
  UIUtil.set_image(self._img_icon, item_cfg.icon, self:get_load_proxy())
  UIUtil.set_text(self._txt_name, item_cfg.name)
  self:_set_npc_icon(blueprint_cfg)
  self._extra_data = {
    blueprint_guid = blueprint_data.BasicData.Guid
  }
  UIUtil.set_active(self._btn_design, self.holder:is_main_page_host())
  if self.holder:get_blueprint_state() == 3 then
    UIUtil.set_active(self._trans_doing, true)
  else
    UIUtil.set_active(self._trans_doing, false)
  end
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_hide_detail, pack(self, M._on_btn_hide_detail_click))
  self:bind_callback(self._btn_design, pack(self, M._on_btn_design_click))
end

function M:_on_btn_hide_detail_click()
  self.holder:set_detail_show(false)
end

function M:_on_btn_design_click()
  UIManagerInstance:open("UI/Blueprint/BlueprintDesignPage", {
    blueprint_guid = self._extra_data and self._extra_data.blueprint_guid
  })
end

function M:_set_npc_icon(bp_cfg)
  local npc_bp_cfg = ExcelDataUtil.get_value(typeof(BNpcBlueprintCfg), bp_cfg.id)
  if is_null(npc_bp_cfg) then
    return
  end
  local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), npc_bp_cfg.blueprintowner)
  if is_null(npc_cfg) then
    return
  end
  UIUtil.set_image(self._img_icon_npc, npc_cfg.iconnamesmall, self:get_load_proxy())
end

return M
