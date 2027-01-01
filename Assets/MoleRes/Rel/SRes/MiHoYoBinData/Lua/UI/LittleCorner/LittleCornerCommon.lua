little_corner_module = little_corner_module or {}
little_corner_module.max_photo_in_one_post = 9
little_corner_module.max_photo_in_one_activity_post = 1
little_corner_module.loading_page_close_delay = 2
little_corner_module.thumb_up_reward_slider_cfg = {
  0.1,
  0.5,
  1
}
little_corner_module.special_rank_range = 10
little_corner_module.past_event_item_show_count = 3
little_corner_module.share_clothing_dialog_mode = {view = 1, edit = 2}
little_corner_module.hidden_share_outfits = {
  [60047] = true,
  [60049] = true
}
little_corner_module.max_choose_tag_count = 2
little_corner_module.follow_tab_post_request_count_per_page = 9
little_corner_module.little_corner_category = {
  photo = 0,
  ootd = 1,
  blueprint = 2
}
little_corner_module.post_layout_state = {
  [little_corner_module.little_corner_category.photo] = 0,
  [little_corner_module.little_corner_category.ootd] = 1,
  [little_corner_module.little_corner_category.blueprint] = 2
}
little_corner_module.default_post_layout_state = 0
little_corner_module.post_share_group_visible = {
  [little_corner_module.little_corner_category.ootd] = true,
  [little_corner_module.little_corner_category.blueprint] = true
}
little_corner_module.share_btn_state = {action = 0, enabled = 1}
little_corner_module.btn_transition_state = {normal = 0, disabled = 4}
little_corner_module.tab_type = {
  all = 1,
  following = 2,
  category = 3,
  blueprint = 4
}
little_corner_module.tab_behavior = {
  [little_corner_module.tab_type.all] = {
    is_feed = true,
    category_source = "all",
    can_search = true
  },
  [little_corner_module.tab_type.following] = {
    is_feed = false,
    category_source = nil,
    can_search = false
  },
  [little_corner_module.tab_type.category] = {
    is_feed = true,
    category_source = "config",
    can_search = true
  },
  [little_corner_module.tab_type.blueprint] = {
    is_feed = true,
    category_source = "config",
    can_search = true
  }
}
little_corner_module.festival_tab_behavior = {
  is_feed = true,
  category_source = "tag",
  can_search = false
}
little_corner_module.tab_item_template = {normal = 0, festival = 1}
little_corner_module.default_thumb_select_icon = "UISprite/Load/LittleCorner/Icon_LittleCorner_EventTab_Normal"
little_corner_module.tag_item_template = {normal = 0, icon = 1}
little_corner_module.tag_group_type = {normal = 0, activity = 1}
little_corner_module.post_source = {
  phone_app = 1,
  market_screen = 2,
  market_guide = 3,
  blueprint_detail = 4,
  blueprint_manual = 5
}
little_corner_module.post_extra_segment_key = {blueprint_code = "bp"}
little_corner_module.default_homepage_bg_id = 1
little_corner_module.bg_preview_state = {preset = 0, custom = 1}
little_corner_module.card_item_state = {
  normal = 0,
  applied = 1,
  locked = 2,
  custom = 3,
  custom_locked = 4,
  custom_applied = 5
}
little_corner_module.exam_type = {
  none = 0,
  any_post = 1,
  ootd_post = 2,
  single_post_interact = 3,
  total_active_interact = 4,
  follower_count = 5
}
little_corner_module.is_search_enabled = true
little_corner_module.is_list_lift_anim_enabled = false
little_corner_module.search_filter_mode = {
  none = 0,
  search = 1,
  filter = 2
}
little_corner_module.max_search_history_count = 10
little_corner_module.search_history_separator = "|"
local rp = CS.UnityEngine.Application.platform
local is_pc = rp == CS.UnityEngine.RuntimePlatform.WindowsPlayer or rp == CS.UnityEngine.RuntimePlatform.WindowsEditor
little_corner_module.max_feed_posts = is_pc and 5000 or 2000
little_corner_module.video_play_id = 11031
little_corner_module.debug_mode = false
return little_corner_module
