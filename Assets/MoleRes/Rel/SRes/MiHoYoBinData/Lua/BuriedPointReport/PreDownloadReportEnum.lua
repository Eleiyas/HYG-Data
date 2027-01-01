local pre_download_report_enum = {
  entry_source = {login = 1, setting = 2},
  pause_reason = {
    manual = 1,
    enter_game = 2,
    preempted = 3
  },
  cancel_reason = {confirm_refused = 1, switch_server = 2}
}
return pre_download_report_enum
