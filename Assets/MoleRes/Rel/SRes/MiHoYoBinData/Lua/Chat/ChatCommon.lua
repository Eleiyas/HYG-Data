chat_module = chat_module or {}
chat_module.MaxPullChatInfoCount = 125
chat_module.npc_chat_data_max_num = 25
chat_module.npc_chat_send_cd = 5
chat_module.npc_chat_time_out = 50
chat_module.chat_type = {
  input_text = 1,
  emoji_id = 2,
  quick_text_id = 3,
  player_enter_world = 4,
  player_leave_world = 5,
  public_start_input = 6,
  public_end_input = 7,
  npc_text = 8,
  social_gift_sent = 9,
  social_gift_claim = 10
}
chat_module.gift_msg_type = {
  none = 0,
  sent = 1,
  claim = 2,
  refunded = 3,
  returned = 4,
  claimed = 5
}
chat_module.GIFT_MSG_TYPE_TO_CHAT_TYPE = {
  [chat_module.gift_msg_type.sent] = chat_module.chat_type.social_gift_sent,
  [chat_module.gift_msg_type.claim] = chat_module.chat_type.social_gift_claim,
  [chat_module.gift_msg_type.refunded] = chat_module.chat_type.social_gift_sent,
  [chat_module.gift_msg_type.returned] = chat_module.chat_type.social_gift_sent,
  [chat_module.gift_msg_type.claimed] = chat_module.chat_type.social_gift_sent
}
chat_module.SOCIAL_GIFT_STATE = {
  NONE = 0,
  PENDING = 1,
  CLAIMED = 2,
  RETURNED = 3
}
chat_module.SOCIAL_GIFT_REMOVED_REASON = {
  NONE = 0,
  EXPIRED_RETURNED = 1,
  REFUNDED = 2,
  RETURNED = 3
}
chat_module.GIFT_MSG_TYPE_TO_SOCIAL_GIFT_STATE = {
  [chat_module.gift_msg_type.sent] = chat_module.SOCIAL_GIFT_STATE.PENDING,
  [chat_module.gift_msg_type.claim] = chat_module.SOCIAL_GIFT_STATE.CLAIMED,
  [chat_module.gift_msg_type.claimed] = chat_module.SOCIAL_GIFT_STATE.CLAIMED,
  [chat_module.gift_msg_type.refunded] = chat_module.SOCIAL_GIFT_STATE.RETURNED,
  [chat_module.gift_msg_type.returned] = chat_module.SOCIAL_GIFT_STATE.RETURNED
}
chat_module.GIFT_MSG_TYPE_MEANS_CLAIMED = {
  [chat_module.gift_msg_type.claim] = true,
  [chat_module.gift_msg_type.claimed] = true
}
chat_module.GIFT_MSG_TYPE_TO_REMOVED_REASON = {
  [chat_module.gift_msg_type.refunded] = chat_module.SOCIAL_GIFT_REMOVED_REASON.REFUNDED,
  [chat_module.gift_msg_type.returned] = chat_module.SOCIAL_GIFT_REMOVED_REASON.RETURNED
}
chat_module.chat_friend_max_num = 15
chat_module.public_chat_value = 100000000
chat_module.chat_red_max_num = 99
chat_module.chat_data_max_num = 100
chat_module.chat_input_max_chars = 100
chat_module.bubble_translation_limit_ratio = 2
chat_module.history_translation_limit_ratio = 3
chat_module.chat_input_field_panel_cls_name = "UI/Chat/ChatInputFieldPanel"
chat_module.public_chat_draft_text = chat_module.public_chat_draft_text or ""
chat_module.def_chat_txt_show_type = {
  all = 0,
  one = 1,
  multi = 3
}
return chat_module
