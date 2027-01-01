luca_edit_module = luca_edit_module or {}
luca_edit_module._cname = "luca_edit_module"
lua_module_mgr:require("UI/PlanetTreeLucaEdit/Module/LucaEditCommon")
lua_module_mgr:require("UI/PlanetTreeLucaEdit/Module/LucaEditCfg")
lua_module_mgr:require("UI/PlanetTreeLucaEdit/Module/LucaEditData")
lua_module_mgr:require("UI/PlanetTreeLucaEdit/Module/LucaEditMain")

function luca_edit_module:init()
  luca_edit_module:clear_edit_session()
  luca_edit_module:clear_submit_tips()
end

function luca_edit_module:close()
end

function luca_edit_module:clear_on_disconnect()
  luca_edit_module:clear_edit_session()
  luca_edit_module:clear_submit_tips()
end

return luca_edit_module
