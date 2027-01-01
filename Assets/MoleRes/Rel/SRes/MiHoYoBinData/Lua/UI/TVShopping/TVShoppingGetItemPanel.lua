local M = G.Class("TVShoppingGetItemPanel", G.UIPanel)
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

function M:on_disable()
  base.on_disable(self)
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
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
end

function M:_on_btn_close_click()
  self.holder:on_get_item_panel_close()
end

function M:refresh(item_id)
  self.binder:ClearAllLuaCallBack()
  BGSceneManagerIns:clear_model()
  InputManagerIns:lock_input_while(0.5)
  ModelPreviewManagerIns:show_item_by_id(self._rect_raw, item_id, nil, {
    view_name = self.__cname
  })
  UIUtil.set_text(self._txt_name, item_module:get_item_name_by_id(item_id))
end

return M
