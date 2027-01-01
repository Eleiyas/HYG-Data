hud_info_module = hud_info_module or {}
hud_info_module._cname = "hud_info_module"
lua_module_mgr:require("UI/HUDInfo/HUDInfoUI")
lua_module_mgr:require("UI/HUDInfo/HUDInfoCommon")

function hud_info_module:init()
  self._area_pause_keys = {}
  self._occupied_area_type = {}
end

function hud_info_module:close()
  self._area_pause_keys = {}
  self._occupied_area_type = {}
end

return hud_info_module
