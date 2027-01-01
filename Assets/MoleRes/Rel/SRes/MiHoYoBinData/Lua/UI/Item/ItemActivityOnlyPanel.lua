local M = G.Class("ItemActivityOnlyPanel", G.UIPanel)
local base = G.UIPanel
local ITEM_ACTIVITY_ONLY_TIPS_PANEL_CLS = "UI/Item/ItemActivityOnlyTipsPanel"

function M:init()
  base.init(self)
  self._activity_id = 0
  self._tips_panel = nil
end

function M:on_create()
  base.on_create(self)
  if not_null(self._btn_detail) then
    self:bind_callback(self._btn_detail, pack(self, M._on_btn_detail_click))
  end
  if not_null(self._trans_settingtipsdialog) then
    local tips_panel = self:add_panel(ITEM_ACTIVITY_ONLY_TIPS_PANEL_CLS, self._trans_settingtipsdialog)
    self._tips_panel = tips_panel
    self._tips_panel:set_active(false)
  end
end

function M:on_disable()
  base.on_disable(self)
  self:_close_tips()
end

function M:refresh(activity_id)
  self._activity_id = tonumber(activity_id) or 0
  self:_close_tips()
end

function M:_on_btn_detail_click()
  if self._tips_panel == nil or self._activity_id <= 0 then
    return
  end
  if self._tips_panel.is_active then
    self:_close_tips()
    return
  end
  self._tips_panel:show(self._activity_id)
end

function M:_close_tips()
  if self._tips_panel ~= nil then
    self._tips_panel:set_active(false)
  end
end

return M
