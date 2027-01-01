local VERSION = "2.0.0"
local WRITTEN_AT_BEIJING = "2026-09-02 10:43:08 UTC+08:00"
Logger.Log(string.format("[BinDataHotUpdateTest] lua=%s, writtenAtBeijing=%s", VERSION, WRITTEN_AT_BEIJING))
return {version = VERSION, written_at_beijing = WRITTEN_AT_BEIJING}
