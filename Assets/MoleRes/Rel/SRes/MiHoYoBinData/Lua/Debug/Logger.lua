local Logger = G.Class("Logger")
local is_debug

local function in_debug_mode()
  if is_debug == nil then
    is_debug = ApplicationUtil.IsDebugMode()
  end
  return is_debug
end

local function emit_info(msg, level)
  if in_debug_mode() then
    print(debug.traceback(msg, level))
  else
    CsLogUtil.Log(LogCat.Lua, debug.traceback(msg, level))
  end
end

local function Log(msg)
  if not CsLogUtil.enableLogInfo then
    return
  end
  emit_info(msg, 3)
end

local function LogFormat(fmt, ...)
  if not CsLogUtil.enableLogInfo then
    return
  end
  emit_info(string.format(fmt, ...), 3)
end

local function LogError(msg)
  if in_debug_mode() then
    error(msg, 2)
  elseif CsLogUtil.enableLogError then
    CsLogUtil.LogError(LogCat.Lua, debug.traceback(msg, 2))
  end
end

local function LogErrorFormat(fmt, ...)
  if in_debug_mode() then
    error(string.format(fmt, ...), 2)
  elseif CsLogUtil.enableLogError then
    CsLogUtil.LogError(LogCat.Lua, debug.traceback(string.format(fmt, ...), 2))
  end
end

local function LogWarning(msg)
  if not CsLogUtil.enableLogWarning then
    return
  end
  CsLogUtil.LogWarning(LogCat.Lua, debug.traceback(msg, 2))
end

local function LogWarningFormat(fmt, ...)
  if not CsLogUtil.enableLogWarning then
    return
  end
  CsLogUtil.LogWarning(LogCat.Lua, debug.traceback(string.format(fmt, ...), 2))
end

function event_err_handle(msg)
  LogError(msg)
end

Logger.Log = Log
Logger.LogFormat = LogFormat
Logger.LogError = LogError
Logger.LogErrorFormat = LogErrorFormat
Logger.LogWarning = LogWarning
Logger.LogWarningFormat = LogWarningFormat
return Logger
