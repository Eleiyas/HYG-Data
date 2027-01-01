local RemoteSaveID = {}
RemoteSaveID.theme_season_exchange_track = 1
RemoteSaveID.little_corner_post_translate = 2
RemoteSaveID.riddle_lantern_day = 3
RemoteSaveID.riddle_lantern_remain = 4
local MAX_ID = 500

local function validate()
  local used = {}
  for name, id in pairs(RemoteSaveID) do
    if type(id) ~= "number" or id ~= math.floor(id) then
      Logger.LogError(string.format("RemoteSaveID.%s 必须是整数", name))
    elseif id <= 0 or id > MAX_ID then
      Logger.LogError(string.format("RemoteSaveID.%s = %d 越界，合法范围 (0, %d]", name, id, MAX_ID))
    elseif used[id] then
      Logger.LogError(string.format("RemoteSaveID 号段冲突：%s 与 %s 都是 %d", name, used[id], id))
    else
      used[id] = name
    end
  end
end

validate()
return RemoteSaveID
