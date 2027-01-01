magic_chat_module = magic_chat_module or {}
magic_chat_module._cname = "magic_chat_module"
lua_module_mgr:require("UI/MagicChatTable/MagicChatMain")
lua_module_mgr:require("UI/MagicChatTable/MagicChatData")
magic_chat_module.ATL_STATE = {
  SIT = 1,
  WRITE = 2,
  CANCEL_WRITE = 3,
  READ = 4,
  CHANGE_READ = 5,
  SEND_MESSAGE = 6,
  CANCEL = 7
}
magic_chat_module.UI_STATE = {
  MAIN_PAGE = {
    HOME = 0,
    WRITE_CHECK_REPLY = 1,
    SELF_STAR_MSG = 2,
    PUBLISH_CONFIRM = 3
  },
  WRITE_CHECK_REPLY = {
    VIEW_OTHER_STAR_MSG = 0,
    WRITE_SELF_STAR_MSG = 1,
    REPLY_OTHER_STAR_MSG = 2,
    VIEW_SELF_STAR_MSG_REPLIES = 3,
    OTHER_REPLY_LIMIT_REACHED = 4,
    SELF_PUBLISH_LIMIT_REACHED = 5,
    VIEW_FAVORITE_REPLY = 6,
    VIEW_UNREPLIED_SELF_STAR_MSG = 7
  },
  WRITE_CHECK_REPLY_FLOW = {REFRESH_OTHER_STAR_MSG_WITHOUT_ENTER_ANIM = 10},
  ARROW = {VISIBLE = 0, HIDDEN = 1},
  GIFT = {CAN_GIVE = 0, GIVEN = 1},
  COMMON_MENU_POSITION = {
    ABOVE_LEFT = 0,
    ABOVE_CENTER = 1,
    ABOVE_RIGHT = 2,
    BELOW_LEFT = 3,
    BELOW_CENTER = 4,
    BELOW_RIGHT = 5
  },
  SELF_STAR_MSG_TAB = {PUBLISHED = 0, FAVORITES = 1},
  PUBLISH_AVAILABILITY = {EMPTY = 0, HAS_PUBLISHED = 1},
  SELF_STAR_MSG_ITEM = {NORMAL = 0, FAVORITE = 1},
  REPUTATION = {
    EXCELLENT = 0,
    OUTSTANDING = 1,
    SUPREME = 2
  },
  ACTIVITY = {IN_ACTIVITY = 0, NO_ACTIVITY = 1},
  TIME = {
    NO_TIME = 0,
    NOT_PUBLISHED = 1,
    PUBLISHED = 2
  },
  ACTIVITY_TAB = {
    NO_ACTIVITY = 0,
    TO_SELF_NOT_JOINED = 1,
    TO_SELF_JOINED = 2,
    TO_OTHERS = 3,
    TO_OTHERS_LIMIT_REACHED = 4
  }
}
magic_chat_module.UI_STATE.REPUTATION_BY_LEVEL = {
  [1] = magic_chat_module.UI_STATE.REPUTATION.EXCELLENT,
  [2] = magic_chat_module.UI_STATE.REPUTATION.OUTSTANDING,
  [3] = magic_chat_module.UI_STATE.REPUTATION.SUPREME
}
magic_chat_module.UI_ANIM_INPUT_LOCK_TIMEOUT = {REPLY = 3, PUBLISH = 5}

function magic_chat_module:lock_input_for_ui_anim(timeout)
  InputManagerIns:lock_input_while(timeout)
end

function magic_chat_module:unlock_input_for_ui_anim()
  InputManagerIns:unlock_input(input_lock_from.DelayLock)
end

function magic_chat_module:init()
  self._events = nil
  magic_chat_module:add_event()
  self._cur_star_msg_guid = -1
  self._cur_star_msg_reply_id = -1
  self._all_other_people_star_msg_datas = {}
  self._show_other_people_star_msg_datas = {}
  self._all_self_star_msg_datas = {}
  self._all_self_star_msg_reply_favour_datas = {}
end

function magic_chat_module:close()
  magic_chat_module:remove_event()
end

function magic_chat_module:clear_on_disconnect()
end

return magic_chat_module
