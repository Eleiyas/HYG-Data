local M = G.Class("BlueprintLevelUpHabitatItem", G.UIPanel)
local base = G.UIPanel

function M:refresh(habitat_id)
  local ui_cfg = blueprint_habitat_module:get_habitat_ui_cfg(habitat_id)
  if ui_cfg ~= nil and string.is_valid(ui_cfg.tooltableicon) then
    UIUtil.set_image(self._img_habitat_icon, ui_cfg.tooltableicon, self:get_load_proxy())
  end
end

return M
