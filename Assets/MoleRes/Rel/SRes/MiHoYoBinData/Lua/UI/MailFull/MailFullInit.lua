mail_full_module = mail_full_module or {}
mail_full_module._cname = "mail_full_module"
lua_module_mgr:require("UI/MailFull/MailFullData")
lua_module_mgr:require("UI/MailFull/MailFullMain")

function mail_full_module:init()
  mail_full_module:add_event()
end

function mail_full_module:close()
  mail_full_module:remove_event()
  mail_full_module:reset_expire_state()
end

function mail_full_module:clear_on_disconnect()
  mail_full_module:reset_expire_state()
end

return mail_full_module
