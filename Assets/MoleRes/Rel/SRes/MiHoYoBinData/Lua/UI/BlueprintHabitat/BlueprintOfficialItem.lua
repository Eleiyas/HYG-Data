local M = G.Class("BlueprintOfficialItem", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self._cfg = nil
  self._btn_item = nil
  self._img_pic = nil
  self._txt_name = nil
  self._obj_none = nil
  self._obj_get = nil
end

function M:on_create()
  base.on_create(self)
  if not_null(self._btn_item) then
    self:bind_callback(self._btn_item, pack(self, M._on_btn_item_click))
  end
end

function M:refresh(cfg)
  self._cfg = cfg
  if cfg == nil then
    new_blueprint_module:set_list_item_empty_state(self._obj_none, self._obj_get)
    return false
  end
  new_blueprint_module:set_list_item_default_state(self._obj_none, self._obj_get)
  UIUtil.set_image(self._img_pic, cfg.tooltableicon, self:get_load_proxy())
  UIUtil.set_text(self._txt_name, cfg.name)
  return self:_refresh_red_point()
end

function M:_refresh_red_point()
  if is_null(self._red_point) then
    return false
  end
  if self._cfg == nil then
    self._red_point:ShowRedPoint(RedPointType.None)
    return false
  end
  local red_state = RedPointType.None
  local is_new_recorded = false
  if not new_blueprint_module:is_blueprint_unlock_recorded(self._cfg.id) then
    red_state = RedPointType.NewRp
    new_blueprint_module:record_blueprint_unlock(self._cfg.id)
    is_new_recorded = true
  end
  self._red_point:ShowRedPoint(red_state)
  return is_new_recorded
end

function M:_on_btn_item_click()
  if self._cfg == nil then
    return
  end
  UIManagerInstance:open("UI/BlueprintHabitat/BlueprintInfoPage", {
    blueprint_id = self._cfg.id
  })
end

return M
