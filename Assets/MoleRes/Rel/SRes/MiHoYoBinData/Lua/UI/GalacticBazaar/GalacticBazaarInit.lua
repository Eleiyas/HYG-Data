galactic_bazaar_module = galactic_bazaar_module or {}
galactic_bazaar_module._cname = "galactic_bazaar_module"
lua_module_mgr:require("UI/GalacticBazaar/GalacticBazaarMain")
lua_module_mgr:require("UI/GalacticBazaar/GalacticBazaarData")
galactic_bazaar_module.AppraisalUIStage = {
  Ready = 0,
  SpeakingSolo = 1,
  SpeakingMixed = 2,
  Offering = 3,
  Showcase = 4,
  Preheat = -1
}

function galactic_bazaar_module:init()
  self._events = nil
  self._ai_helper_schedule = nil
  self._ai_helper_round_start = nil
  self._ai_helper_prepare_start = nil
  self:_reset_ai_helper_round()
  galactic_bazaar_module:add_event()
  self.matching_person_list = {}
  self.music_id = 0
  self.dancing_action = nil
  self.dance_score_level_tbl = {}
  self._match_state = false
  self._match_state_to_open_tool = false
  self._pending_open_match_dialog_activity_id = 0
  self._pending_open_match_dialog_membership_observed = false
  galactic_bazaar_module:_reset_dance_match_snapshot()
  self._cur_appraisal_stage = -1
  self._appraisal_time_const = {}
  self.cached_completed_task = nil
  self.new_completed_startup_task = nil
end

function galactic_bazaar_module:close()
  galactic_bazaar_module:remove_event()
end

function galactic_bazaar_module:clear_on_disconnect()
end

function galactic_bazaar_module:on_level_destroy()
  galactic_bazaar_module:set_match_state_to_open_tool(false)
  galactic_bazaar_module:clear_pending_open_match_dialog()
  galactic_bazaar_module:_reset_dance_match_snapshot()
  self._ai_helper_schedule = nil
  self._ai_helper_round_start = nil
  self._ai_helper_prepare_start = nil
  self:_reset_ai_helper_round()
end

return galactic_bazaar_module
