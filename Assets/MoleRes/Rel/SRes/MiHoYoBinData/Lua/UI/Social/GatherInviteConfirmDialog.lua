local TimeOutTime = ExcelDataUtil.get_value(typeof(BPlayerCfg), 79).value
local M = G.Class("GatherInviteConfirmDialog", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Social/GatherInviteConfirmDialog"
  self.config.type = EUIType.Info
  self._is_close = false
  self._owner_name = ""
  self._time_out_seconds = TimeOutTime
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self._time_out_seconds = TimeOutTime
  local owner_info = CsPlayerVisitModuleUtil.GetOwnerInfo()
  if owner_info then
    self._owner_name = owner_info.Name
  else
    local world_info = CsPlayerVisitModuleUtil.GetWorldInfo()
    self._owner_name = world_info and world_info.OwnerName or ""
  end
  UIUtil.set_player_avatar(self._img_head, owner_info and owner_info.CurAvatarId or 0, self:get_load_proxy())
  self._is_close = false
  self:_refresh_view()
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_level_destroy()
  base.on_level_destroy(self)
  self:close_self()
end

function M:update(deltaTime)
  self._time_out_seconds = self._time_out_seconds - deltaTime
  if self._time_out_seconds < 0 then
    self:close_self()
    return
  end
  UIUtil.set_text_by_id(self._txt_player_name, "Gather_Invite_Name_Countdown", self._owner_name, math.ceil(self._time_out_seconds))
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_confrim, pack(self, M._on_btn_confrim_click))
  self:bind_callback(self._btn_cancel, pack(self, M._on_btn_cancel_click))
end

function M:_on_btn_confrim_click()
  if CsGameplayUtilitiesUtil.IsPlayerBagFull() then
    UIUtil.show_tips_by_text_id("Packet_NumIsMax_CollectOnline")
    return
  end
  CsSocialModuleUtil.ReplyGatherInvitation(true)
  self:close_self()
end

function M:_on_btn_cancel_click()
  CsSocialModuleUtil.ReplyGatherInvitation(false)
  self:close_self()
end

function M:_refresh_view()
  UIUtil.set_text(self._txt_player_name, self._owner_name)
  local text1 = UIUtil.get_text_by_id("Visit_InviteHarvest_Confirm1", self._owner_name)
  local text2 = UIUtil.get_text_by_id("Gather_Invite_Name_Countdown", UIUtil.get_text_by_id("Visit_InviteHarvest_Confirm2"), CsSocialModuleUtil.MaxInviteGatherCount - CsSocialModuleUtil.CurAcceptGatherCount)
  local info_text = string.format([[
%s
%s]], text1, text2)
  UIUtil.set_text(self._txt_info, info_text)
end

return M
