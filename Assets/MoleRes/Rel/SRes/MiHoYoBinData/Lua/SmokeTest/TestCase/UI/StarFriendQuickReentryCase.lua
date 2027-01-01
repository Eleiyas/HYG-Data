local TestCaseNode = require("SmokeTest/Framework/TestCaseNode")
local NodeResult = require("SmokeTest/Framework/BehaviorTree/BehaviorTreeNodeResult")
local M = G.Class("StarFriendQuickReentryCase", TestCaseNode)
local INFO_PAGE = "UI/StarFriend/StarFriendInfoPage"
local RESULT_WAIT = 4.0

function M:on_create(args)
  self._reenter_delay = args.reenter_delay or 0.5
end

function M:check_ready()
  if UIManagerInstance == nil or star_friend_module == nil then
    return false
  end
  local all_info = star_friend_module:get_all_friend_info() or {}
  for uid, _ in pairs(all_info) do
    self._uid = uid
    return true
  end
  TestUtil.record_error("StarFriendQuickReentry: 无星空友人数据, 无法测试")
  return false
end

function M:on_ready()
  local uid = self._uid
  star_friend_module:open_star_friend_info_page(uid)
  self._phase = "opening"
  self._timer = 0
  CsCoroutineManagerUtil.Invoke(1.5, function()
    local info_page = UIManagerInstance:is_show(INFO_PAGE)
    if info_page == nil then
      TestUtil.record_error("StarFriendQuickReentry: 详情页1.5s内未显示, 前置失败")
      self._phase = "pre_fail"
      return
    end
    info_page:close_self()
    CsCoroutineManagerUtil.Invoke(self._reenter_delay, function()
      star_friend_module:open_star_friend_info_page(uid)
      self._phase = "reentered"
      self._timer = 0
    end)
  end)
end

function M:on_update(delta_time)
  if self._phase == "pre_fail" then
    return NodeResult.Failure, "前置失败: 详情页未打开"
  end
  if self._phase ~= "reentered" then
    return NodeResult.Running
  end
  self._timer = self._timer + delta_time
  local info_page = UIManagerInstance:is_show(INFO_PAGE)
  if info_page ~= nil and info_page._is_closing == false then
    return NodeResult.Success
  end
  if self._timer < RESULT_WAIT then
    return NodeResult.Running
  end
  local sf = star_friend_module
  local tp = UIManagerInstance:is_show("UI/Friend/StarFriendSocialTransitionPage")
  TestUtil.record_error(string.format("StarFriendQuickReentry(delay=%s): BUG复现 详情页%d秒未打开(或卡closing) transition_show=%s scene_active=%s art_active=%s env_suspended=%s", tostring(self._reenter_delay), RESULT_WAIT, tostring(tp ~= nil), tostring(sf._info_scene_obj and sf._info_scene_obj.gameObject.activeSelf), tostring(sf._info_art and sf._info_art.gameObject.activeSelf), tostring(sf._is_env_suspended)))
  return NodeResult.Failure, "详情页快速重入卡死: 揭幕回调丢失"
end

function M:on_finish()
  if InputManagerIns and input_lock_from then
    InputManagerIns:unlock_input(input_lock_from.Common)
  end
  local sf = star_friend_module
  if sf ~= nil and sf._is_env_suspended then
    sf._is_env_suspended = false
    CsUIUtil.ResumeEnvRegistration()
  end
end

function M:get_timeout()
  return 30
end

return M
