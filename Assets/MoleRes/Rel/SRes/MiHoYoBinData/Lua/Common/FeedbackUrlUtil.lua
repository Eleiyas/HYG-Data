local FeedbackUrlUtil = {}
FeedbackUrlUtil._cname = "FeedbackUrlUtil"

function FeedbackUrlUtil.is_blocked()
  return CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseServiceCenter)
end

function FeedbackUrlUtil.is_hide_mode()
  return FeedbackUrlUtil.is_blocked() and CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchHideMode(EmergencySwitchType.EmergencySwitchCloseServiceCenter)
end

function FeedbackUrlUtil.try_block_with_tip()
  if not FeedbackUrlUtil.is_blocked() then
    return false
  end
  CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
  return true
end

local function _get_base_url()
  return GlobalVars and GlobalVars.FeedbackUrl or ""
end

function FeedbackUrlUtil.has_url()
  local base_url = _get_base_url()
  return base_url ~= nil and base_url ~= ""
end

function FeedbackUrlUtil.open()
  if FeedbackUrlUtil.try_block_with_tip() then
    return
  end
  local base_url = _get_base_url()
  if base_url == nil or base_url == "" then
    return
  end
  local platform_enum = ApplicationUtil.GetTargetPlatform()
  local platform_value = platform_enum and platform_enum or -1
  local platform_str = ApplicationUtil.GetTargetPlatformNameForSDK()
  local lang_str = CS.miHoYo.HYG.LuaBridge.CsLocalizationManagerUtil.curLanguageStr or "zh-cn"
  local os_system = CS.UnityEngine.SystemInfo.operatingSystem or ""
  local device_model = CS.UnityEngine.SystemInfo.deviceModel or ""
  local device_info = string.format("%s | %s", device_model, os_system)
  local client_version = CsGameManagerUtil.gameConfig and CsGameManagerUtil.gameConfig.version or ""
  local account_data = AccountData and AccountData.instance
  local account_type = account_data and account_data.accountType or 0
  local account_uid = account_data and account_data.accountUid or ""
  local params = {
    plat_type = platform_str,
    platform = platform_value,
    lang = string.lower(tostring(lang_str)),
    os_system = tostring(os_system),
    device_model = tostring(device_model),
    device_info = tostring(device_info),
    client_version = tostring(client_version),
    account_type = tostring(account_type),
    account_uid = tostring(account_uid)
  }
  
  local function urlencode(s)
    return CS.UnityEngine.Networking.UnityWebRequest.EscapeURL(tostring(s))
  end
  
  local query_tbl = {}
  for k, v in pairs(params) do
    table.insert(query_tbl, k .. "=" .. urlencode(v))
  end
  local fragment = ""
  local q_pos = string.find(base_url, "?", 1, true)
  local frag_pos = string.find(base_url, "#", 1, true)
  if frag_pos and (q_pos == nil or q_pos < frag_pos) then
    fragment = string.sub(base_url, frag_pos)
    base_url = string.sub(base_url, 1, frag_pos - 1)
  end
  local url = base_url
  if string.find(base_url, "?", 1, true) then
    url = base_url .. "&" .. table.concat(query_tbl, "&")
  else
    url = base_url .. "?" .. table.concat(query_tbl, "&")
  end
  url = url .. fragment
  Logger.Log("[FeedbackUrlUtil] Open Feedback URL=" .. tostring(url))
  local rp = CS.UnityEngine.Application.platform
  if rp == CS.UnityEngine.RuntimePlatform.WindowsPlayer or rp == CS.UnityEngine.RuntimePlatform.WindowsEditor then
    CsOpenURLUtil.OpenFeedBackUrlExternal(url)
  else
    CsOpenURLUtil.OpenFeedBackUrl(url)
  end
end

return FeedbackUrlUtil
