social_module = social_module or {}
social_module.friend_data_type = {
  none = 0,
  friend = 1,
  passerby_friend = 2
}
social_module.open_view_type = {
  none = 0,
  passerby = 1,
  friend = 2
}
social_module.open_sub_view_type = {
  none = 0,
  friend_request = 1,
  chat = 2,
  bestie_space = 3
}
social_module.DEFAULT_AVATAR_IMAGE = "UISprite/Load/Social/Img_Common_Avatar00"
social_module.STARRING_FRIEND_ACTIVITY_ID = 80037
social_module.STARRING_TIPS_PREFAB = "UI/StarringActivity/Prefab/StarringActivityMaxTips"

function social_module:is_starring_friend_activity_running()
  return activity_center_module:get_activity_time_phase(social_module.STARRING_FRIEND_ACTIVITY_ID) == activity_center_module.activity_time_phase.running
end

social_module.social_transport_action = {
  none = 0,
  apply_visit_player_mainland = 1,
  apply_visit_player_current_scene = 2,
  invite_visit_player_current_scene = 3,
  apply_enter_owner_scene = 4,
  holding_sign_visit = 5
}
social_module.social_transport_target_kind = {
  none = 0,
  player_mainland = 1,
  player_current_scene = 2,
  owner_scene = 3,
  signboard_scene = 4
}
social_module.social_transport_redirect_reason = {none = 0, target_in_other_player_world = 1}
social_module.social_transport_report_uid_kind = {request_uid = 1, target_uid = 2}
social_module.social_transport_entry_source = {
  social_friend_list = "social_friend_list",
  star_friend_operate_panel = "star_friend_operate_panel",
  passerby_friend_panel = "passerby_friend_panel",
  passerby_friend_yoo_hoo = "passerby_friend_yoo_hoo",
  player_visit_record = "player_visit_record",
  star_friend_info_page = "star_friend_info_page",
  gelian_food_market_message = "gelian_food_market_message",
  star_express = "star_express",
  sell_signboard = "sell_signboard",
  secret_santa = "secret_santa",
  online_qr_code_dialog = "online_qr_code_dialog"
}
local action = social_module.social_transport_action
local uid_kind = social_module.social_transport_report_uid_kind
social_module.social_transport_report_config = {
  [social_module.social_transport_entry_source.social_friend_list] = {
    [action.apply_visit_player_mainland] = {
      method = "BaseFriendItem_2"
    },
    [action.apply_visit_player_current_scene] = {
      method = "BaseFriendItem",
      redirect_method = "BaseFriendItem_1",
      redirect_uid_kind = uid_kind.target_uid
    }
  },
  [social_module.social_transport_entry_source.star_friend_operate_panel] = {
    [action.apply_visit_player_mainland] = {
      method = "StarFriendOpePanel_1"
    },
    [action.apply_visit_player_current_scene] = {
      method = "StarFriendOpePanel",
      redirect_method = "StarFriendOpePanel_2",
      redirect_uid_kind = uid_kind.target_uid
    }
  },
  [social_module.social_transport_entry_source.passerby_friend_panel] = {
    [action.apply_visit_player_mainland] = {
      method = "StarFriendOpePanel_1"
    },
    [action.apply_visit_player_current_scene] = {
      method = "PasserByFriendInteract",
      redirect_method = "PasserByFriendInteract"
    }
  },
  [social_module.social_transport_entry_source.passerby_friend_yoo_hoo] = {
    [action.apply_visit_player_current_scene] = {
      method = "PasserByFriendGiveFlower",
      redirect_method = "PasserByFriendGiveFlower"
    }
  },
  [social_module.social_transport_entry_source.player_visit_record] = {
    [action.apply_visit_player_mainland] = {
      method = "PlayerVisitRecordItem"
    }
  },
  [social_module.social_transport_entry_source.star_friend_info_page] = {
    [action.apply_visit_player_mainland] = {
      method = "StarFriendInfoPage"
    }
  },
  [social_module.social_transport_entry_source.gelian_food_market_message] = {
    [action.apply_visit_player_mainland] = {
      method = "GeLianFoodMarketMessageItem"
    }
  },
  [social_module.social_transport_entry_source.star_express] = {
    [action.apply_visit_player_mainland] = {
      method = "StarExpress"
    }
  },
  [social_module.social_transport_entry_source.sell_signboard] = {
    [action.holding_sign_visit] = {
      method = "SellSignBoard"
    }
  },
  [social_module.social_transport_entry_source.online_qr_code_dialog] = {
    [action.apply_visit_player_mainland] = {
      method = "OnlineQRCodeDialog"
    }
  }
}
return social_module
