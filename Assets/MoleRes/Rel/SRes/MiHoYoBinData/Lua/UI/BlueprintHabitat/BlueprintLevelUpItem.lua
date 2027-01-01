local M = G.Class("BlueprintLevelUpItem", G.UIPanel)
local base = G.UIPanel

function M:refresh(info)
  UIUtil.set_text(self._txt_info, info or "")
end

return M
