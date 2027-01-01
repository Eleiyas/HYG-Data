local M = G.Class("GMBtnPage", G.UIWindow)
local base = G.UIWindow
local InterActType = {Down = 1, Up = 2}

function M:init()
  base.init(self)
  self.config.prefab_path = "Launch/UI/GM/GMBtnPage"
  self.config.type = EUIType.Top
  self.config.input_penetrate = false
  self.config.destroy_when_clear_ui = false
  self.config.is_always_cache = true
  self._ui_drag = nil
  self._cb_press = nil
  self._cb_inter = nil
end

function M:on_create()
  base.on_create(self)
  self._ui_drag = UIUtil.find_cmpt(self._gmbtn, nil, typeof(GMBtnDrag))
  self._cb_press = pack(self, M._on_press_gm)
  self._cb_inter = pack(self, M._on_interaction)
end

function M:_on_interaction(type)
  if type then
    if type == InterActType.Down then
      InputManagerIns:lock_input(input_lock_from.Common)
    elseif type == InterActType.Up then
      InputManagerIns:unlock_input(input_lock_from.Common)
    end
  end
end

function M:_on_press_gm()
  if ApplicationUtil.IsEnableGM() then
    AudioManagerIns:play_btn_sfx()
    if not UIManagerInstance:is_active("UI/GMPage/GMPro/GMProPage") then
      UIManagerInstance:open("UI/GMPage/GMPro/GMProPage")
    end
    self:close_self()
  end
end

function M:on_enable()
  base.on_enable(self)
  if not_null(self._ui_drag) then
    self._ui_drag:AddClickListener(self._cb_press, self._cb_inter)
    self._ui_drag.ignoreDrag = CsLocalSaveDataUtil.GetBool(LocalSaveID.LuaDragGMBtn) == false
  end
end

function M:on_disable()
  if not_null(self._ui_drag) then
    self._ui_drag:RemoveClickListener()
  end
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
end

function M:unregister_events()
  base.unregister_events(self)
end

function M:refresh_drag_switch()
  if not_null(self._ui_drag) and GMPro and not GMPro.is_active then
    self._ui_drag.ignoreDrag = CsLocalSaveDataUtil.GetBool(LocalSaveID.LuaDragGMBtn) == false
  end
end

function M:on_destroy()
  if not_null(self._ui_drag) then
    self._ui_drag:RemoveClickListener()
  end
  self._ui_drag = nil
  self._cb_press = nil
  self._cb_inter = nil
  base.on_destroy(self)
end

return M
