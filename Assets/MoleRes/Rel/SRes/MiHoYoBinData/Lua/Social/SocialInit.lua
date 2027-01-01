social_module = social_module or {}
social_module._cname = "social_module"
lua_module_mgr:require("Social/SocialCommon")
lua_module_mgr:require("Social/SocialUI")
lua_module_mgr:require("Social/SocialNet")
lua_module_mgr:require("Social/SocialData")
lua_module_mgr:require("Social/SocialMain")

function social_module:init()
  social_module:_init_data()
  social_module:register_cmd_handler()
  social_module:add_event()
end

social_module.social_multi_play_visite_interact_type = {
  apply_visit_player_mainland = 0,
  invite = 1,
  through = 2,
  first_query = 3,
  holding_sign_visit = 4,
  apply_enter_owner_scene = 6,
  apply_visit_player_current_scene = 7,
  npc_confirm = 8
}

function social_module:close()
  social_module:un_register_cmd_handler()
  social_module:remove_event()
end

function social_module:clear_on_disconnect()
  self:_clear_transient_data()
end

return social_module or {}
