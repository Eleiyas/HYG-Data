activity_center_module = activity_center_module or {}
activity_center_module.activity_type = {
  none = 0,
  jump = 1,
  sign_in = 2,
  task_list = 3,
  bp = 4,
  spring_festival = 5,
  new_year_sprint = 6,
  progress_reward = 7,
  starring = 8,
  secret_santa = 9,
  winter_sign_in = 10,
  external_link = 11,
  mail_reward = 12
}
activity_center_module.activity_panel_registry = {
  [activity_center_module.activity_type.sign_in] = "UI/ActivityCenter/SubPanel/SignIn/ActivitySignInPanel",
  [activity_center_module.activity_type.jump] = "UI/ActivityCenter/SubPanel/Jump/ActivityJumpPanel",
  [activity_center_module.activity_type.task_list] = "UI/ActivityCenter/SubPanel/TaskList/ActivityTaskListPanel",
  [activity_center_module.activity_type.spring_festival] = "UI/ActivityCenter/SubPanel/SpringFestival/ActivitySpringFestivalPanel",
  [activity_center_module.activity_type.progress_reward] = "UI/ActivityCenter/SubPanel/ProgressReward/ActivityProgressRewardPanel",
  [activity_center_module.activity_type.starring] = "UI/ActivityCenter/SubPanel/Starring/StarringActivityPanel",
  [activity_center_module.activity_type.secret_santa] = "UI/ActivityCenter/SubPanel/SecretSanta/ActivitySecretSantaPanel",
  [activity_center_module.activity_type.new_year_sprint] = "UI/ActivityCenter/SubPanel/NewYearSprint/ActivityNewYearSprintPanel",
  [activity_center_module.activity_type.winter_sign_in] = "UI/ActivityCenter/SubPanel/WinterSignIn/WinterSignInPanel",
  [activity_center_module.activity_type.external_link] = "UI/ActivityCenter/SubPanel/ExternalLink/ActivityExternalLinkPanel",
  [activity_center_module.activity_type.mail_reward] = "UI/ActivityCenter/SubPanel/OBThanksLetter/ActivityOBThanksLetterPanel"
}
activity_center_module.default_activity_panel_class = "UI/ActivityCenter/SubPanel/ActivityBasePanel"
activity_center_module.activity_state = {
  None = 0,
  Opened = 1,
  Unlocked = 2,
  Finished = 3
}
activity_center_module.activity_task_state = {
  Locked = 0,
  Ongoing = 1,
  Finished = 2,
  Claimed = 3
}
activity_center_module.signin_slot_state = {
  NotSigned = 0,
  Signed = 1,
  Taken = 2
}
activity_center_module.calendar_signin_slot_state = {
  Locked = 0,
  Missed = 1,
  Signed = 2,
  Taken = 3
}
activity_center_module.calendar_signin_cumulative_state = {
  Locked = 0,
  Unlocked = 1,
  Taken = 2
}
activity_center_module.winter_sign_in_card_state = {
  unclaimed = 0,
  claimable = 1,
  claimed = 2,
  make_up = 3
}
activity_center_module.external_link_slot_state = {
  Locked = 0,
  Unlocked = 1,
  Claimed = 2
}
activity_center_module.external_finish_state = {
  locked = 0,
  unlocked = 1,
  taken = 2,
  expired = 3
}
activity_center_module.external_finish_grant_mode = {
  none = 0,
  mail = 1,
  claim = 2
}
activity_center_module.external_finish_query_status = {
  none = 0,
  not_finished = 1,
  guest = 2,
  platform_not_started = 3,
  platform_ended = 4,
  retrying = 5,
  failed = 6
}
activity_center_module.external_finish_text_id = {
  locked = "Activity_ExtFinish_Locked",
  unlocked_mail = "Activity_ExtFinish_UnlockedMail",
  unlocked_claim = "Common_State_ReadyToClaim",
  taken_claimed = "Common_State_Claimed",
  taken_mail = "Activity_ExtFinish_TakenMail",
  expired = "Activity_ExtFinish_Expired"
}
activity_center_module.external_finish_query_tips_id = {
  [activity_center_module.external_finish_query_status.not_finished] = "Activity_ExtFinish_Query_NotFinished",
  [activity_center_module.external_finish_query_status.guest] = "Activity_ExtFinish_Query_Guest",
  [activity_center_module.external_finish_query_status.platform_not_started] = "Activity_ExtFinish_Query_PlatformNotStarted",
  [activity_center_module.external_finish_query_status.platform_ended] = "Activity_ExtFinish_Query_PlatformEnded",
  [activity_center_module.external_finish_query_status.retrying] = "Activity_ExtFinish_Query_Retrying",
  [activity_center_module.external_finish_query_status.failed] = "Activity_ExtFinish_Query_Failed"
}
activity_center_module.ob_thanks_letter_dialog_class_path = "UI/ActivityCenter/SubPanel/OBThanksLetter/OBThanksLetterDialog"
activity_center_module.ob_thanks_letter_reward_slot_count = 7
activity_center_module.top_tab_category = {recommend = 1, discover = 2}
activity_center_module.top_tab_icon = {
  [activity_center_module.top_tab_category.recommend] = "UISprite/Load/Common/Icon_Common_Countdown",
  [activity_center_module.top_tab_category.discover] = "UISprite/Load/Common/Icon_Common_StarLife"
}
activity_center_module.default_category = activity_center_module.top_tab_category.recommend
activity_center_module.main_page_class_path = "UI/ActivityCenter/ActivityCenterMainPage"
activity_center_module.introduction_dialog_class_path = "UI/ActivityCenter/ActivityIntroductionDialog"
activity_center_module.top_tab_item_class_path = "UI/ActivityCenter/ActivityCenterTopTabItem"
activity_center_module.list_toggle_class_path = "UI/ActivityCenter/ActivityCenterActTabItem"
activity_center_module.activity_expire_tips_text_id = "Activity_ExpireTips"
activity_center_module.activity_end_dialog_text_id = "SpringFestival_Activity_EndDialog"
activity_center_module.activity_end_gate_key_prefix = "activity_end_"
activity_center_module.act_tab_type = {normal = 0, kv = 1}
activity_center_module.activity_time_phase = {
  none = 0,
  before_start = 1,
  running = 2,
  ended = 3
}
activity_center_module.tracking_kind = {task = 0, feature = 1}
activity_center_module.memo_navigable_task_states = {
  [1] = true,
  [5] = true
}
activity_center_module.tracking_state = {can_track = 0, tracking = 1}

function activity_center_module:get_panel_class_by_type(activity_type)
  local cls = self.activity_panel_registry[activity_type]
  if cls == nil or cls == "" then
    if activity_type ~= nil and activity_type ~= self.activity_type.none then
      Logger.LogWarning("[ActivityCenter] activity_panel_registry missing activity_type = " .. tostring(activity_type) .. ", fallback to default panel.")
    end
    return self.default_activity_panel_class
  end
  return cls
end

function activity_center_module:get_act_tab_type(activity_id)
  local ui_cfg = self:get_ui_cfg(activity_id)
  if ui_cfg == nil or not string.is_valid(ui_cfg.listicon) then
    return activity_center_module.act_tab_type.normal
  end
  return activity_center_module.act_tab_type.kv
end

return activity_center_module
