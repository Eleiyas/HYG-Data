GMCommand = GMCommand or {}
local commands = {}

function GMCommand:_init_local_command()
  for _, val in pairs(commands) do
    self:_add_local_command(val)
  end
end

function GMCommand:_init_cs_local_command()
  for _, val in pairs(self._cs_local_commands) do
    self:_add_local_command(val)
  end
end

commands.RoomViewOverview = {
  name = "RoomViewOverview",
  cname = "家装-整体/多房间(全显)",
  desc = "切到全房间显示(Overview)。家装编辑态下生效。",
  param = {},
  examples = "RoomViewOverview",
  keyword = "家装视角",
  fun = function(params)
    EditorViewModeController.SwitchToOverview()
  end
}
commands.RoomViewSingle = {
  name = "RoomViewSingle",
  cname = "家装-单房间(第一个)",
  desc = "切到单房间视角并聚焦排序后的第一个房间。家装编辑态下生效。",
  param = {},
  examples = "RoomViewSingle",
  keyword = "家装视角",
  fun = function(params)
    local editor = CS.miHoYo.HYG.WorldEdit.Runtime.RuntimeWorldEditor.Current
    if editor then
      editor:FocusFirstRoomAndFrame()
    end
  end
}
commands.RoomViewNext = {
  name = "RoomViewNext",
  cname = "家装-下一个房间",
  desc = "单房间视角下切到下一个房间(环形)。",
  param = {},
  examples = "RoomViewNext",
  keyword = "家装视角",
  fun = function(params)
    local editor = CS.miHoYo.HYG.WorldEdit.Runtime.RuntimeWorldEditor.Current
    if editor then
      editor:FocusNextRoomAndFrame()
    end
  end
}
commands.RoomViewPrev = {
  name = "RoomViewPrev",
  cname = "家装-上一个房间",
  desc = "单房间视角下切到上一个房间(环形)。",
  param = {},
  examples = "RoomViewPrev",
  keyword = "家装视角",
  fun = function(params)
    local editor = CS.miHoYo.HYG.WorldEdit.Runtime.RuntimeWorldEditor.Current
    if editor then
      editor:FocusPrevRoomAndFrame()
    end
  end
}
commands.RoomViewTopdown = {
  name = "RoomViewTopdown",
  cname = "家装-整体俯瞰(只读)",
  desc = "进入整体俯瞰视角:全显+只读+独立俯瞰相机。模拟点击户型图。家装编辑态下生效。",
  param = {},
  examples = "RoomViewTopdown",
  keyword = "家装视角",
  fun = function(params)
    local editor = CS.miHoYo.HYG.WorldEdit.Runtime.RuntimeWorldEditor.Current
    if editor then
      editor:EnterOverview()
    end
  end
}
commands.RoomViewBack = {
  name = "RoomViewBack",
  cname = "家装-俯瞰返回上一房",
  desc = "俯瞰下「返回键」:回到进入俯瞰前所在的单房间编辑视角(无记录则取镜头最近房)。",
  param = {},
  examples = "RoomViewBack",
  keyword = "家装视角",
  fun = function(params)
    local editor = CS.miHoYo.HYG.WorldEdit.Runtime.RuntimeWorldEditor.Current
    if editor then
      editor:ExitOverviewToPrevious()
    end
  end
}
commands.RoomCamInfo = {
  name = "RoomCamInfo",
  cname = "家装-打印相机臂长/信息",
  desc = "打印当前相机臂长(CurrLen)、zoomRange、注视点、模式、聚焦房。家装编辑态下用于调参。",
  param = {},
  examples = "RoomCamInfo",
  keyword = "家装视角",
  fun = function(params)
    local editor = CS.miHoYo.HYG.WorldEdit.Runtime.RuntimeWorldEditor.Current
    if editor then
      editor:LogCameraInfo()
    end
  end
}
commands.RoomViewEnterRoom = {
  name = "RoomViewEnterRoom",
  cname = "家装-俯瞰进指定房",
  desc = "俯瞰下进入第 N 个房间(按中点排序,从0开始)的单房间编辑视角。模拟点击房间。",
  param = {
    {
      index = 1,
      name = "房间序号(从0开始)",
      type = "int",
      default = 0
    }
  },
  examples = "RoomViewEnterRoom 0",
  keyword = "家装视角",
  fun = function(params)
    local editor = CS.miHoYo.HYG.WorldEdit.Runtime.RuntimeWorldEditor.Current
    if editor then
      editor:ExitOverviewToOrderedRoom(tonumber(params[1]) or 0)
    end
  end
}
commands.OpenLuaUI = {
  name = "OpenLuaUI",
  cname = "OpenLuaUI",
  desc = "通过OpenLuaUI事件来，强制调起一个界面",
  param = {
    {
      index = 1,
      name = "界面代号(代码中的界面和数字之间的映射)",
      type = "uint",
      value_dropdown = "",
      default_value = ""
    },
    {
      index = 2,
      name = "子类别",
      type = "uint",
      is_unrequired = true,
      value_dropdown = "",
      default_value = ""
    },
    {
      index = 3,
      name = "额外参数",
      type = "int",
      is_unrequired = true,
      value_dropdown = "",
      default_value = ""
    },
    {
      index = 4,
      name = "额外参数",
      type = "int",
      is_unrequired = true,
      value_dropdown = "",
      default_value = ""
    }
  },
  examples = "OpenLuaUI",
  keyword = "界面",
  fun = function(params)
    local param_nums = {}
    local ui_type = 0
    for i = 1, #params do
      local num = tonumber(params[i])
      if num then
        if i == 1 then
          ui_type = num
        else
          table.insert(param_nums, num)
        end
      end
    end
    if 0 <= #param_nums then
      open_lua_ui_module:open_lua_ui(ui_type, param_nums)
    end
  end
}
commands.ShowPage = {
  name = "ShowPage",
  cname = "通用显示界面",
  desc = "强制调起一个界面，对于需要额外数据的界面可能会出现异常，仅仅是为了测试使用",
  param = {
    {
      index = 1,
      name = "界面类相对路径",
      type = "",
      value_dropdown = "",
      default_value = ""
    }
  },
  examples = "ShowPage UI/ConfirmDialog",
  keyword = "界面",
  fun = function(params)
    if #params == 1 then
      page_path = params[1]
      if string.is_valid(page_path) then
        UIManagerInstance:open(page_path)
      end
    end
  end
}
local GUDUOMAN_INTERVIEW_DEFAULT_NPC_ID = 80003
local GUDUOMAN_INTERVIEW_DEFAULT_TARGET_ID = "0"
local GUDUOMAN_INTERVIEW_DEFAULT_TOPIC = "1"

local function send_guduoman_interview_decision(ability_id, params)
  local npc_id = tonumber(params[1]) or GUDUOMAN_INTERVIEW_DEFAULT_NPC_ID
  local target_id = params[2] and params[2] ~= "" and params[2] or GUDUOMAN_INTERVIEW_DEFAULT_TARGET_ID
  local interview_topic = params[3] and params[3] ~= "" and params[3] or GUDUOMAN_INTERVIEW_DEFAULT_TOPIC
  local cmd = "LLM_DECISION " .. npc_id .. " " .. ability_id
  if target_id then
    cmd = cmd .. " target_id " .. target_id
  end
  if interview_topic then
    cmd = cmd .. " interview_topic " .. interview_topic
  end
  GMPro:send_gm(cmd, true)
end

commands.TestGuduomanInterviewInvite = {
  name = "TestGuduomanInterviewInvite",
  cname = "发起采访",
  desc = "向谷多曼(80003)下发「发起采访」(30003) 模拟 LLM 决策:发服务器 GM(LLM_DECISION),走完整仲裁/存档/广播。未填 target_id 默认 0(自测本端);未填 interview_topic 默认配置 ID 1。",
  param = {
    {
      index = 1,
      name = "npcId",
      type = "uint",
      is_unrequired = true,
      default_value = "value:80003"
    },
    {
      index = 2,
      name = "target_id(可选,0=自测本端)",
      type = "uint",
      is_unrequired = true,
      default_value = "value:0"
    },
    {
      index = 3,
      name = "interview_topic(可选,GoodmanInterviewCfg ID)",
      type = "uint",
      is_unrequired = true,
      default_value = "value:1"
    }
  },
  examples = "TestGuduomanInterviewInvite",
  keyword = "谷多曼",
  fun = function(params)
    send_guduoman_interview_decision(30003, params)
  end
}
commands.TestGuduomanInterview = {
  name = "TestGuduomanInterview",
  cname = "正式采访",
  desc = "向谷多曼(80003)下发「正式采访」(30006) 模拟 LLM 决策:发服务器 GM(LLM_DECISION),走完整仲裁/存档/广播。未填 target_id 默认 0(自测本端);未填 interview_topic 默认配置 ID 1。",
  param = {
    {
      index = 1,
      name = "npcId",
      type = "uint",
      is_unrequired = true,
      default_value = "value:80003"
    },
    {
      index = 2,
      name = "target_id(可选,0=自测本端)",
      type = "uint",
      is_unrequired = true,
      default_value = "value:0"
    },
    {
      index = 3,
      name = "interview_topic(可选,GoodmanInterviewCfg ID)",
      type = "uint",
      is_unrequired = true,
      default_value = "value:1"
    }
  },
  examples = "TestGuduomanInterview",
  keyword = "谷多曼",
  fun = function(params)
    send_guduoman_interview_decision(30006, params)
  end
}
commands.NaLuoLeaveLetter = {
  name = "NaLuoLeaveLetter",
  cname = "娜洛小纸条",
  desc = "模拟收到娜洛离开小纸条通知: 1=离开(显示按钮) 0=恢复(隐藏按钮)",
  param = {
    {
      index = 1,
      name = "is_leave (1离开/0恢复)",
      type = "int",
      default_value = "1"
    },
    {
      index = 2,
      name = "content (信件正文，离开时必填)",
      type = "",
      is_unrequired = true,
      default_value = "咖啡馆太忙了，我先离开了，期待下次为你特调。"
    }
  },
  examples = "NaLuoLeaveLetter 1 咖啡馆太忙了",
  keyword = "娜洛",
  fun = function(params)
    local is_leave = (tonumber(params[1]) or 1) == 1
    local content = params[2] or ""
    coffee_rp_module:on_na_luo_letter_notify({is_leave = is_leave, content = content})
  end
}
commands.CreatePlayer = {
  name = "CreatePlayer",
  cname = "创角界面",
  desc = "单纯的强制调起创角，为了测试使用，也会想服务器发送消息更新玩家装扮",
  param = nil,
  keyword = "界面",
  fun = function(params)
    CsCreatePlayerManagerUtil.CreatePlayer()
  end
}
commands.JoinDance = {
  name = "JoinDance",
  cname = "加入街舞",
  desc = "单纯的强制调起创角，为了测试使用，也会想服务器发送消息更新玩家装扮",
  param = nil,
  keyword = "界面",
  fun = function(params)
    CsSceneActivityModuleUtil.JoinDanceCompetition(1, 1)
  end
}
commands.DanceFinishShow = {
  name = "DanceFinishShow",
  cname = "街舞结束展示",
  desc = "单纯的强制调起创角，为了测试使用，也会想服务器发送消息更新玩家装扮",
  param = nil,
  keyword = "界面",
  fun = function(params)
    galactic_bazaar_module:open_dance_finished_panel(player_module:get_player_uid())
  end
}
commands.DanceSettlementShow = {
  name = "DanceSettlementShow",
  cname = "街舞结算界面",
  desc = "单纯的强制调起创角，为了测试使用，也会想服务器发送消息更新玩家装扮",
  param = nil,
  keyword = "界面",
  fun = function(params)
    galactic_bazaar_module:open_dance_settlement_page()
  end
}
commands.PhotoShowingPage = {
  name = "PhotoShowingPage",
  cname = "照片展示界面",
  desc = "照片展示界面强制调起",
  param = nil,
  keyword = "界面",
  fun = function(params)
    UIManagerInstance:open("UI/Photography/PhotoShowingPage")
  end
}
commands.LucaHeartPage = {
  name = "LucaHeartPage",
  cname = "露卡之心界面",
  desc = "露卡之心界面",
  param = nil,
  keyword = "界面",
  fun = function(params)
    luca_heart_module:enter_luca_heart()
  end
}
commands.DepotPackPage = {
  name = "DepotPackPage",
  cname = "仓库界面",
  desc = "仓库界面",
  param = nil,
  keyword = "界面",
  fun = function(params)
    back_bag_module:open_packet_page({
      back_bag_module.bag_show_type.depot_bag,
      back_bag_module.bag_main_type.normal
    })
  end
}
commands.FurnitureDyeingPackPage = {
  name = "FurnitureDyeingPackPage",
  cname = "家具染色背包界面",
  desc = "打开家具染色背包界面",
  param = nil,
  keyword = "界面",
  fun = function(params)
    back_bag_module:open_packet_page({
      back_bag_module.bag_show_type.furniture_dyeing,
      back_bag_module.bag_main_type.normal
    })
  end
}
commands.OpenInstrumentPlayPage = {
  name = "OpenInstrumentPlayPage",
  cname = "打开乐器演奏界面",
  desc = "打开乐器演奏界面",
  param = {
    {
      index = 1,
      name = "乐器类型",
      type = "int",
      value_dropdown = "fun:get_all_instrument_type"
    }
  },
  keyword = "界面",
  fun = function(params)
    if #params == 1 then
      EventCenter.Broadcast(EventID.LuaOpenInstrumentPlayPage, {
        instrument_type = tonumber(params[1])
      })
    end
  end
}
commands.AddBagItem = {
  name = "AddBagItem",
  cname = "添加包裹道具",
  desc = "本地实现的快捷版AddItem",
  param = {
    {
      index = 1,
      name = "id",
      type = "uint",
      value_dropdown = "cfg:IdCfg:id&name",
      default_value = ""
    },
    {
      index = 2,
      name = "个数",
      type = "uint",
      value_dropdown = "",
      default_value = "value:1"
    }
  },
  examples = "AddBagItem 22005 1",
  keyword = "背包",
  fun = function(params)
    if #params == 2 then
      msg = CS.Proto.GMCmdReq()
      msg.CmdData = "additem " .. params[1] .. " " .. params[2]
      NetHandlerIns:send_msg(msg)
    end
  end
}
commands.ClearAllRecipes = {
  name = "ClearAllRecipes",
  cname = "清除所有菜谱",
  desc = "清除玩家学会的所有菜谱",
  param = {},
  examples = "ClearAllRecipes",
  keyword = "Cook",
  fun = function(params)
    CsCookManagerUtil.ClearAllRecipe()
  end
}
commands.StarExploreSettlementPage = {
  name = "StarExploreSettlementPage",
  cname = "打开星海探索结算界面",
  desc = "打开星海探索结算界面",
  param = {},
  examples = "StarExploreSettlementPage",
  keyword = "界面",
  fun = function(params)
    star_explore_module:open_star_explore_settlement_page(3, {1005, 1010})
  end
}
commands.PrintEcology = {
  name = "PrintEcology",
  cname = "打印当前世界生态值",
  desc = "打印当前世界生态值",
  param = {},
  examples = "PrintEcology",
  keyword = "星海",
  fun = function(params)
    local comp_data = CsWorldInfoLuaBridgeUtil.GetCurrentSceneEcologyCapacityComp()
    if is_null(comp_data) then
      return
    end
    local max_energy = comp_data.UpperBound
    local cur_energy = max_energy - comp_data.LostValue
    Logger.Log("打印当前世界生态值 上限>> " .. max_energy .. " 当前值>> " .. cur_energy)
    UIUtil.show_tips("打印当前世界生态值 上限>> " .. max_energy .. " 当前值>> " .. cur_energy)
  end
}
commands.LearnRecipe = {
  name = "LearnRecipe",
  cname = "学会菜谱",
  desc = "根据ID学会一个菜谱",
  param = {
    {
      index = 1,
      name = "菜谱ID",
      type = "uint",
      default_value = "value:2010003",
      value_dropdown = "fun:get_all_recipe_config_id"
    },
    {
      index = 2,
      name = "熟练度",
      type = "uint",
      default_value = "value:0"
    }
  },
  examples = "LearnRecipe 2010003 50",
  keyword = "Cook",
  fun = function(params)
    if #params == 1 then
      CsCookManagerUtil.LearnRecipe(tonumber(params[1]))
    end
    if #params == 2 then
      CsCookManagerUtil.LearnRecipe(tonumber(params[1]), tonumber(params[2]))
    end
  end
}
commands.LearnAllRecipes = {
  name = "LearnAllRecipes",
  cname = "学会所有菜谱",
  desc = "学会所有可用的菜谱",
  param = {},
  examples = "LearnAllRecipes",
  keyword = "Cook",
  fun = function(params)
    CsCookManagerUtil.LearnAllRecipe()
  end
}
commands.GM_ClearPasserbyFriendRed = {
  name = "GM_ClearPasserbyFriendRed",
  cname = "清空擦肩友人New红点记录",
  desc = "清空擦肩友人红点记录",
  examples = "GM_ClearPasserbyFriendRed",
  keyword = "好友",
  fun = function(params)
    CsSocialModuleUtil.GM_ClearPasserbyFriendRed()
  end
}
commands.ClearNPCEventTime = {
  name = "ClearNPCEventTime",
  cname = "清空指定NPC事件的倒计时",
  desc = "清空指定NPC事件的倒计时",
  param = {
    {
      index = 1,
      name = "NPCId",
      type = "uint"
    },
    {
      index = 1,
      name = "事件Id",
      type = "uint"
    }
  },
  examples = "ClearNPCEventTime",
  keyword = "NPC事件",
  fun = function(params)
    CsNpcGrowthModuleUtil.ClearNpcEventEndTime(params[1], params[2])
  end
}
commands.ResetNPCEventTime = {
  name = "ResetNPCEventTime",
  cname = "重置指定NPC事件的倒计时",
  desc = "重置指定NPC事件的倒计时",
  param = {
    {
      index = 1,
      name = "NPCId",
      type = "uint"
    },
    {
      index = 1,
      name = "事件Id",
      type = "uint"
    }
  },
  examples = "ResetNPCEventTime",
  keyword = "NPC事件",
  fun = function(params)
    CsNpcGrowthModuleUtil.ResetNpcEventEndTime(params[1], params[2])
  end
}
commands.UnlockAll = {
  name = "UnlockAll",
  cname = "解除封印",
  desc = "通过发送一系列gm扩充背包+获得工具+获得各种衣服+... 不关心任务的同学使用",
  param = {},
  examples = "UnlockAll",
  keyword = "离线模式",
  fun = function(params)
    GMPro:send_gm("bag extend 1000")
    GMPro:send_gm("addequ")
    GMPro:send_gm("request goto 2028")
  end
}
commands.SwitchAvatarFollowCamera = {
  name = "SwitchAvatarFollowCamera",
  cname = "切换至跟随不同人物的相机",
  desc = "切换至跟随不同人物的相机，用于Debug",
  param = {
    {
      index = 1,
      name = "角色Guid",
      type = "ulong",
      value_dropdown = "fun:get_all_scene_avatar_config_guid"
    }
  },
  keyword = "角色",
  fun = function(params)
    if #params == 1 then
      CsGameplayUtilitiesCameraUtil.PushSimpleFreelook(params[1])
    end
  end
}
commands.AddClothing = {
  name = "AddClothing",
  cname = "扩包+服饰",
  desc = "扩背包格子到1000，并添加全部服装",
  param = nil,
  examples = "AddClothing",
  keyword = "测试",
  fun = function(params)
    GMPro:send_gm("bag extend 1000")
    GMPro:send_gm("additemgroup 5")
    GMPro:send_gm("additemgroup 6")
  end
}
commands.HttpPost = {
  name = "HttpPost",
  cname = "Post请求",
  desc = "Post请求",
  param = {
    {
      index = 1,
      name = "url",
      type = "string",
      value_dropdown = nil
    }
  },
  examples = "HttpPost",
  keyword = "网络",
  fun = function(params)
    if #params == 1 then
      HttpUtil.Post(params[1], "", 10, function(result)
        Logger.Log(params[1] .. " >> result:" .. result)
      end)
    end
  end
}
commands.HttpGet = {
  name = "HttpGet",
  cname = "Get请求",
  desc = "Get请求",
  param = {
    {
      index = 1,
      name = "url",
      type = "string",
      value_dropdown = nil
    }
  },
  examples = "HttpGet",
  keyword = "网络",
  fun = function(params)
    if #params == 1 then
      HttpUtil.Get(params[1], 10, function(result)
        Logger.Log(params[1] .. " >> result:" .. result)
      end)
    end
  end
}
commands.SwitchRenderFeature = {
  name = "SwitchRenderFeature",
  cname = "开关RenderFeature",
  desc = "开关RenderFeature",
  param = {
    {
      index = 1,
      name = "Feature名字",
      type = "string",
      value_dropdown = "fun:get_all_render_feature_name"
    },
    {
      index = 2,
      name = "On 开关 0关闭 1打开",
      type = "uint",
      default_value = "value:0"
    }
  },
  examples = "",
  keyword = "性能",
  fun = function(params)
    CsUIUtil.SwitchRenderFeature(params[1], tonumber(params[2]) > 0)
  end
}
commands.SkipTutorial = {
  name = "SkipTutorial",
  cname = "跳过引导",
  desc = "跳过引导",
  param = nil,
  examples = "",
  keyword = "测试",
  fun = function(params)
    EventCenter.Broadcast(EventID.Tutorial.OnDebugSkipTutorial)
  end
}
commands.NewbieGuideClear = {
  name = "Newbie_Guide_Clear",
  cname = "清除已完成引导",
  desc = "清除指定引导ID（支持英文逗号分隔列表）",
  param = {
    {
      index = 1,
      name = "id（英文逗号分隔）",
      type = "string"
    }
  },
  examples = "Newbie_Guide_Clear 1001,1002,1003",
  keyword = "教程",
  fun = function(params)
    local raw = params and params[1] or ""
    if not string.is_valid(raw) then
      EventCenter.Broadcast(EventID.LuaShowTips, "id 不能为空")
      return
    end
    raw = string.gsub(raw, "，", ",")
    local any = false
    for part in string.gmatch(raw, "[^,]+") do
      local s = string.match(part, "^%s*(.-)%s*$")
      if string.is_valid(s) then
        local msg = CS.Proto.GMCmdReq()
        msg.CmdData = "newbie_guide_clear " .. s
        NetHandlerIns:send_msg(msg)
        any = true
      end
    end
    if not any then
      EventCenter.Broadcast(EventID.LuaShowTips, "id 不能为空")
    end
  end
}
commands.ShowKnockBubble = {
  name = "ShowKnockBubble",
  cname = "敲门的气泡",
  desc = "显示/隐藏敲门的气泡",
  param = {
    {
      index = 1,
      name = "guid",
      type = "ulong"
    },
    {
      index = 2,
      name = "state",
      type = "uint"
    }
  },
  examples = "",
  keyword = "测试",
  fun = function(params)
    if params[1] and params[2] then
      if params[2] == "1" then
        EventCenter.Broadcast(EventID.LuaShowKnockBubble, tonumber(params[1]))
      else
        EventCenter.Broadcast(EventID.LuaRemoveKnockBubble, tonumber(params[1]))
      end
    end
  end
}
commands.NpcFavour1 = {
  name = "NpcFavour1",
  cname = "创建墨尔斯",
  desc = "转到墨尔斯可捐赠流程并创建墨尔斯",
  param = nil,
  examples = "",
  keyword = "好感度",
  fun = function(params)
    GMPro:send_gm("request goto 7001", true)
    GMPro:send_gm("ADDNPC(7)", true)
  end
}
commands.NpcFavour2 = {
  name = "NpcFavour2",
  cname = "测试道具包",
  desc = "测试道具包",
  param = nil,
  examples = "",
  keyword = "好感度",
  fun = function(params)
    GMPro:send_gm("bag extend 500", true)
    GMPro:send_gm("additem 41025 1", true)
    GMPro:send_gm("additem 41026 1", true)
    GMPro:send_gm("additem 41027 1", true)
    GMPro:send_gm("additem 44003 1", true)
    GMPro:send_gm("additem 44025 1", true)
    GMPro:send_gm("additem 44026 1", true)
    GMPro:send_gm("additem 20001 1", true)
    GMPro:send_gm("additem 30212 6", true)
    GMPro:send_gm("additem 200002 500000", true)
    GMPro:send_gm("additem 30104 40", true)
    GMPro:send_gm("additem 30128 20", true)
    GMPro:send_gm("additem 30129 20", true)
    GMPro:send_gm("additem 30130 20", true)
    GMPro:send_gm("additem 30107 20", true)
    GMPro:send_gm("additem 30106 20", true)
    GMPro:send_gm("additem 30108 20", true)
    GMPro:send_gm("additem 30030 50", true)
    GMPro:send_gm("additem 20007 1", true)
    GMPro:send_gm("additem 30200 5", true)
    GMPro:send_gm("additem 50191 1", true)
    GMPro:send_gm("additem 1144004 3", true)
    GMPro:send_gm("additem 2040002 1", true)
  end
}
commands.NpcFavour4 = {
  name = "NpcFavour4",
  cname = "完成NPC房屋建造",
  desc = "完成NPC房屋建造",
  param = nil,
  examples = "",
  keyword = "好感度",
  fun = function(params)
    GMPro:send_gm("mitai speed 301 1", true)
    GMPro:send_gm("mitai speed 302 1", true)
    GMPro:send_gm("mitai speed 401 1", true)
    GMPro:send_gm("mitai speed 402 1", true)
    GMPro:send_gm("mitai speed 501 1", true)
    GMPro:send_gm("mitai speed 502 1", true)
    GMPro:send_gm("mitai speed 601 1", true)
    GMPro:send_gm("mitai speed 602 1", true)
    GMPro:send_gm("mitai speed 701 1", true)
    GMPro:send_gm("mitai speed 702 1", true)
    GMPro:send_gm("mitai speed 801 1", true)
    GMPro:send_gm("mitai speed 802 1", true)
    GMPro:send_gm("refresh daily 0", true)
  end
}
commands.NpcFavour8 = {
  name = "NpcFavour8",
  cname = "放下房屋和车",
  desc = "原地生成房屋，需要先购买车",
  param = nil,
  examples = "",
  keyword = "好感度",
  fun = function(params)
    GMPro:send_gm("request goto 6002", true)
    GMPro:send_gm("addmapobj 80003 1", true)
    GMPro:send_gm("request goto 6009", true)
    GMPro:send_gm("ADDNPC(5)", true)
  end
}
commands.NpcFavour9 = {
  name = "NpcFavour9",
  cname = "解锁4S店",
  desc = "解锁米泰订购机交互解锁星海",
  param = nil,
  examples = "",
  keyword = "好感度",
  fun = function(params)
    GMPro:send_gm("request goto 3028", true)
    GMPro:send_gm("request finish 3028", true)
    GMPro:send_gm("additem 30200 5", true)
    GMPro:send_gm("tmp_unlock 22 1", true)
    GMPro:send_gm("addmapobj 1450", true)
    GMPro:send_gm("additem 200003 5000", true)
  end
}
commands.NpcFavour3 = {
  name = "NpcFavour3",
  cname = "重刷所有事件",
  desc = "全部事件清零并重新生成",
  param = nil,
  examples = "",
  keyword = "好感度",
  fun = function(params)
    GMPro:send_gm("refresh daily 0", true)
    GMPro:send_gm("GO 2", true)
    GMPro:send_gm("npc affair drop 1010", true)
    GMPro:send_gm("npc affair drop 1009", true)
    GMPro:send_gm("npc affair drop 1012", true)
    GMPro:send_gm("npc affair drop 1011", true)
    GMPro:send_gm("npc affair drop 1005", true)
    GMPro:send_gm("npc affair drop 12", true)
    GMPro:send_gm("npc affair clear_count 1 1", true)
  end
}
commands.NpcFavour14 = {
  name = "NpcFavour14",
  cname = "次日随机事件",
  desc = "过天且随机生成一组事件",
  param = nil,
  examples = "",
  keyword = "好感度",
  fun = function(params)
    GMPro:send_gm("refresh daily 0", true)
    GMPro:send_gm("GO 2", true)
    GMPro:send_gm("npc affair drop 1010", true)
    GMPro:send_gm("npc affair drop 1009", true)
    GMPro:send_gm("npc affair drop 1012", true)
    GMPro:send_gm("npc affair drop 1011", true)
    GMPro:send_gm("npc affair drop 1005", true)
    GMPro:send_gm("npc affair drop 1005", true)
  end
}
commands.ShowNpcInfoPage = {
  name = "ShowNpcInfoPage",
  cname = "显示Npc好感度",
  desc = "",
  param = nil,
  examples = "",
  keyword = "好感度",
  fun = function(params)
    UIManagerInstance:open("UI/GMPage/GMInfoPage/GMNpcInfoPage")
  end
}
commands.GetAllNpc = {
  name = "GetAllNpc",
  cname = "获得指定版本所有npc",
  desc = "获得指定版本所有npc",
  param = {
    {
      index = 1,
      name = "version",
      type = "string",
      value_dropdown = "valuelist:CB4_AddAll#CB3_AddAll#Add_11#Add_1018#Add_1019#Add_12Mianduo#Add_1005Huanxue#Add_1009Yizuoqi#Add_1010Yunguo#Add_1011Duojielang#Add_1008Rebeier#Add_1013Safeili#Add_1015Naleina#Add_1017Hapeinuo",
      default_value = "value:CB3_AddAll"
    }
  },
  examples = "GetAllNpc CB3_AddAll",
  keyword = "npc",
  fun = function(params)
    if not params or #params ~= 1 then
      return
    end
    local version_configs = {
      cb4_addall = {
        npc_ids = {
          1005,
          12,
          1010,
          1009,
          1011,
          1008,
          1013,
          1015,
          1017,
          11,
          1018,
          1019
        }
      },
      cb3_addall = {
        npc_ids = {
          1005,
          12,
          1010,
          1009,
          1011,
          1008,
          1013,
          1015,
          1017
        }
      },
      add_11 = {
        npc_ids = {11}
      },
      add_1018 = {
        npc_ids = {1018}
      },
      add_1019 = {
        npc_ids = {1019}
      },
      add_12mianduo = {
        npc_ids = {12}
      },
      add_1005huanxue = {
        npc_ids = {1005}
      },
      add_1009yizuoqi = {
        npc_ids = {1009}
      },
      add_1010yunguo = {
        npc_ids = {1010}
      },
      add_1011duojielang = {
        npc_ids = {1011}
      },
      add_1008rebeier = {
        npc_ids = {1008}
      },
      add_1013safeili = {
        npc_ids = {1013}
      },
      add_1015naleina = {
        npc_ids = {1015}
      },
      add_1017hapeinuo = {
        npc_ids = {1017}
      }
    }
    
    local function send_for_npcs(npc_ids)
      if not npc_ids or #npc_ids == 0 then
        return
      end
      local cmds = {}
      for _, id in ipairs(npc_ids) do
        for _ = 1, 4 do
          table.insert(cmds, "NPC_FAVOR_ADD " .. id .. " 999")
          table.insert(cmds, "NPC_FAVOR_UNLOCK " .. id)
        end
        table.insert(cmds, "NPC_SET_OBTAINED " .. id .. " 1")
        table.insert(cmds, "NPC_SET_LIVING_STATE " .. id .. " 1")
      end
      GMPro:send_gm(table.concat(cmds, ";"), true)
    end
    
    local lower_ver = string.lower(params[1])
    if version_configs[lower_ver] then
      send_for_npcs(version_configs[lower_ver].npc_ids)
    end
  end
}
commands.ShowLukaRewardTip = {
  name = "ShowLukaRewardTip",
  cname = "露卡奖励提示",
  desc = "强制调起露卡奖励提示",
  param = {
    {
      index = 1,
      name = "奖励的物品id",
      type = "uint",
      value_dropdown = "valuelist:200101#200102#200103#200104#200105#200100",
      default_value = ""
    }
  },
  examples = "ShowLukaRewardTip 200101",
  keyword = "测试",
  fun = function(params)
    if params and #params == 1 then
      local item_id = tonumber(params[1])
      local data = {firstreward = item_id}
      EventCenter.Broadcast(EventID.showLukaRewardTips, data)
    end
  end
}
commands.OpenLuaUIMakeFinished = {
  name = "OpenLuaUIMakeFinished",
  cname = "制作完成",
  desc = "强制调起制作完成",
  param = nil,
  examples = "",
  keyword = "测试",
  fun = function()
    UIManagerInstance:open("UI/Item/GMMakeFinishedInfo")
  end
}
commands.AddDineTogetherNpc = {
  name = "AddDineTogetherNpc",
  cname = "添加聚餐NPC",
  desc = "添加聚餐NPC，并修改好感度",
  param = nil,
  examples = "",
  keyword = "npc",
  fun = function(params)
    local send_data = {}
    table.insert(send_data, {
      add_npc = "AddNpc(1010)",
      add_favor = "npc addFavor 1010 22"
    })
    table.insert(send_data, {
      add_npc = "AddNpc(2)",
      add_favor = "npc addFavor 1008 24"
    })
    table.insert(send_data, {
      add_npc = "AddNpc(1005)",
      add_favor = "npc addFavor 1005 25"
    })
    table.insert(send_data, {
      add_npc = "AddNpc(12)",
      add_favor = "npc addFavor 12 2"
    })
    for i, data in ipairs(send_data) do
      CsCoroutineManagerUtil.Invoke(i * 0.5, function()
        GMPro:send_gm(data.add_npc, true)
        GMPro:send_gm(data.add_favor, true)
      end)
    end
  end
}
commands.ShowKite = {
  name = "ShowKite",
  cname = "放风筝",
  desc = "放风筝",
  param = nil,
  examples = "",
  keyword = "测试",
  fun = function(params)
    EventCenter.Broadcast(EventID.ChangeUIControlMode, PlayerCtrlUIMode.KiteCtrl)
  end
}
commands.ShowDonatePage = {
  name = "UI/Donate/DonateDialog",
  cname = "捐赠显示界面",
  desc = "打开捐赠显示界面",
  param = nil,
  keyword = "界面",
  fun = function(params)
    EventCenter.Broadcast(EventID.OpenLuaUI, {1, 5})
  end
}
commands.PVCloseGameInfo = {
  name = "PVCloseGameInfo",
  cname = "PV 关闭游戏信息",
  desc = "销毁 UIDOverlayController，并关闭 GMFPSPage",
  param = nil,
  keyword = "PV",
  fun = function(params)
    local page = UIManagerInstance:get_window_by_class("UI/GMPage/GMFPSPage")
    if not is_null(page) then
      UIManagerInstance:close(page.guid)
    end
    local topLayer
    if not is_null(UIManagerInstance._ui_root) then
      topLayer = UIUtil.find_trans(UIManagerInstance._ui_root, "Canvas/TopLayer")
    end
    local ctrl
    if not is_null(topLayer) then
      ctrl = UIUtil.find_cmpt(topLayer, nil, typeof(CS.miHoYo.HYG.UI.UIDOverlayController))
    end
    if not is_null(ctrl) then
      GameObject.Destroy(ctrl.gameObject)
    end
  end
}
commands.AddNpcFavor = {
  name = "AddNpcFavor",
  cname = "新增好感度",
  desc = "新增指定npc的好感度",
  param = {
    {
      index = 1,
      name = "npcId",
      type = "uint",
      value_dropdown = "cfg:NpcCfg:id&name"
    },
    {
      index = 2,
      name = "新增的值",
      type = "uint",
      default_value = "value:1"
    }
  },
  examples = "",
  keyword = "好感度",
  fun = function(params)
    if params[1] and params[2] then
      local npc_id = tonumber(params[1])
      local value = tonumber(params[2])
      GMPro:send_gm("npc addFavor " .. tonumber(npc_id) .. " " .. tonumber(value), true)
    end
  end
}
commands.ResetNpcFavor = {
  name = "ResetNpcFavor",
  cname = "重置Npc好感度",
  desc = "重置指定npc的好感度",
  param = {
    {
      index = 1,
      name = "npcId",
      type = "uint",
      value_dropdown = "cfg:NpcCfg:id&name"
    }
  },
  examples = "",
  keyword = "好感度",
  fun = function(params)
    if params[1] then
      local npc_id = tonumber(params[1])
      GMPro:send_gm("npc reset " .. tonumber(npc_id), true)
    end
  end
}
commands.NewAccount = {
  name = "NewAccount",
  cname = "新建账号",
  desc = "新建账号",
  fun = function()
    local num = CsLocalSaveDataUtil.GetInt(LocalSaveID.PlayerID)
    if num then
      CsLocalSaveDataUtil.SetInt(LocalSaveID.MutilPlayerID2, num)
      num = num + math.random(1, 50)
      CsLocalSaveDataUtil.SetInt(LocalSaveID.PlayerID, num)
    end
  end
}
commands.AddArchpor = {
  name = "AddArchpor",
  cname = "新增阿奇宝",
  desc = "新增阿奇宝",
  param = {
    {
      index = 1,
      name = "id",
      type = "uint",
      value_dropdown = "valuelist:45000&普通阿奇宝#45001&红色阿奇宝#45002&蓝色阿奇宝#45003&绿色阿奇宝#45004&黄色阿奇宝"
    },
    {
      index = 2,
      name = "新增的值",
      type = "uint",
      default_value = "value:1"
    }
  },
  examples = "",
  keyword = "npc",
  fun = function(params)
    if params[1] and params[2] then
      local npc_id = tonumber(params[1])
      local value = tonumber(params[2])
      GMPro:send_gm("ADD_ARCHPOR " .. tonumber(npc_id) .. " " .. tonumber(value), true)
    end
  end
}
commands.LoadSkyModel = {
  name = "LoadSkyModel",
  cname = "添加NPC星球到主星",
  desc = "添加NPC星球到主星",
  param = {
    {
      index = 1,
      name = "NPC Config ID",
      type = "uint",
      value_dropdown = "fun:get_all_npc_config_id"
    }
  },
  keyword = "npc",
  fun = function(params)
    local npcConfigId = params[1]
    CsCompanionStarManagerUtil.AddStar(tonumber(npcConfigId))
  end
}
commands.UnloadSkyModel = {
  name = "UnloadSkyModel",
  cname = "移除NPC星球离开主星",
  desc = "移除NPC星球离开主星",
  param = {
    {
      index = 1,
      name = "NPC Config ID",
      type = "uint",
      value_dropdown = "fun:get_all_npc_config_id"
    }
  },
  keyword = "npc",
  fun = function(params)
    local npcConfigId = params[1]
    CsCompanionStarManagerUtil.RemoveStar(tonumber(npcConfigId))
  end
}
commands.SetPlayerPosRot = {
  name = "SetPlayerPosRot",
  cname = "强制设置玩家位置朝向（待修复）",
  desc = "强制设置玩家位置朝向",
  param = {
    {
      index = 1,
      name = "朝向欧拉值",
      type = "float",
      default_value = "value:0"
    },
    {
      index = 2,
      name = "位置X",
      type = "float",
      default_value = "value:0"
    },
    {
      index = 3,
      name = "位置Y",
      type = "float",
      default_value = "value:0"
    },
    {
      index = 4,
      name = "位置Z",
      type = "float",
      default_value = "value:0"
    }
  },
  keyword = "测试",
  fun = function(params)
  end
}
commands.Biotechnology = {
  name = "Biotechnology",
  cname = "生物难度测试",
  desc = "生物难度测试",
  param = {
    {
      index = 1,
      name = "难度",
      type = "int",
      value_dropdown = "fun:get_all_biology_difficulty_grade"
    },
    {
      index = 2,
      name = "生物id",
      type = "uint",
      value_dropdown = "fun:get_biology_difficulty_grade_cfg",
      dynamic_value_dropdown = true
    }
  },
  keyword = "测试",
  fun = function(params)
    local level = params[1]
    local id = params[2]
    GMPro:send_gm("addmapobj " .. id, true)
  end
}
commands.TempUnlock = {
  name = "tmp_unlock",
  cname = "功能解锁",
  desc = "功能解锁",
  param = {
    {
      index = 1,
      name = "功能id",
      type = "int",
      value_dropdown = "cfg:OpenStateCfg:id&name"
    },
    {
      index = 2,
      name = "关闭/开启",
      type = "uint",
      value_dropdown = "valuelist:1&开启#0&关闭",
      default_value = "value:1"
    }
  },
  keyword = "测试",
  fun = function(params)
    local id = params[1]
    local switch = params[2]
    GMPro:send_gm("tmp_unlock " .. id .. " " .. switch, true, true)
  end
}
commands.OpenStarFriendPage = {
  name = "OpenStarFriendPage",
  cname = "星系友邻页面",
  desc = "星系友邻页面",
  param = nil,
  keyword = "界面",
  fun = function(params)
    star_friend_module:open_star_friend_page()
  end
}
commands.OpenSeasonCodexPage = {
  name = "OpenSeasonCodexPage",
  cname = "赛季图鉴",
  desc = "打开赛季图鉴主界面（GM调试用，奖励配置/领奖协议尚未接入，奖励弹窗为空属预期）。可带赛季ID参数：OpenSeasonCodexPage 1001；不传则自动取第一个有效赛季",
  param = nil,
  examples = "OpenSeasonCodexPage 1001",
  keyword = "界面",
  fun = function(params)
    require("UI/Codex/SeasonCodex/SeasonCodexSeasonMgr")
    local season_id = tonumber(params and params[1]) or 0
    if season_id == 0 then
      local ids = codex_module:get_all_season_ids()
      season_id = ids and ids[1] or 0
    end
    if season_id == 0 then
      Logger.LogError("[GM] OpenSeasonCodexPage: 未找到任何赛季生物组，请先配置 BCodexCfg.seasonid")
      return
    end
    UIManagerInstance:open("UI/Codex/SeasonCodex/SeasonCodexMainPage", {season_id = season_id})
  end
}
commands.ShowKickOutTip = {
  name = "ShowKickOutTip",
  cname = "显示踢出提示",
  desc = "显示踢出提示",
  param = nil,
  keyword = "界面",
  fun = function(params)
    EventCenter.Broadcast(EventID.OnWorldTempCloseCountDown, {9015786, 10})
  end
}
commands.GetAllCompletedTutorial = {
  name = "GetAllCompletedTutorial",
  cname = "打印所有完成的教程",
  desc = "打印所有完成的教程",
  param = nil,
  keyword = "教程",
  fun = function(params)
    local list = {}
    local tutorialData = CsTutorialModuleUtil.tutorialData
    if tutorialData then
      local enumerator = tutorialData.tutorialSaveData:GetEnumerator()
      while enumerator:MoveNext() do
        table.insert(list, enumerator.Current)
      end
      enumerator:Dispose()
    end
    local str = ""
    for i, v in ipairs(list) do
      str = str .. "" .. tostring(v) .. "|"
    end
    UIUtil.show_tips(str)
    Logger.Log("GetAllCompletedTutorial : " .. str)
  end
}
commands.PlayDubbing = {
  name = "PlayDubbing",
  cname = "播放配音",
  desc = "播放配音",
  param = {
    {
      index = 1,
      name = "相对路径",
      type = "string"
    }
  },
  keyword = "测试",
  fun = function(params)
    local path = params[1]
    CsAudioManagerUtil.PlayDubbingByPath(path, nil, false, function(asset)
      if is_null(asset) == false then
        self._voice_asset = asset
        UIUtil.show_tips("播放成功" .. path)
      end
    end, function()
    end)
  end
}
commands.PlayPhrasePoint = {
  name = "PlayPhrasePoint",
  cname = "播放语气词",
  desc = "按 groupId + itemId + npcConfigId 播放语气词语音，用于运行中快速验收配置是否生效",
  param = {
    {
      index = 1,
      name = "语气词配置组 groupId",
      type = "uint"
    },
    {
      index = 2,
      name = "配置项 itemId",
      type = "int"
    },
    {
      index = 3,
      name = "NPC ConfigId",
      type = "uint"
    },
    {
      index = 4,
      name = "showLog(0/1，可选)",
      type = "int",
      is_unrequired = true
    }
  },
  examples = "PlayPhrasePoint 1001 101 7001 1",
  keyword = "音效",
  fun = function(params)
    local group_id = tonumber(params[1]) or 0
    local item_id = tonumber(params[2]) or 0
    local npc_config_id = tonumber(params[3]) or 0
    local show_log = (tonumber(params[4]) or 0) ~= 0
    if group_id == 0 then
      UIUtil.show_tips("groupId 不能为 0")
      return
    end
    if item_id == 0 then
      UIUtil.show_tips("itemId 不能为 0")
      return
    end
    if npc_config_id == 0 then
      UIUtil.show_tips("npcConfigId 不能为 0")
      return
    end
    UIUtil.play_phrase_point(group_id, item_id, npc_config_id, nil, false, show_log)
    UIUtil.show_tips(string.format("已触发语气词播放: groupId=%d itemId=%d npcConfigId=%d showLog=%s", group_id, item_id, npc_config_id, show_log and "true" or "false"))
  end
}
commands.GmShowBubble = {
  name = "GmShowBubble",
  cname = "弹出NPC气泡",
  desc = "在指定 NPC（或玩家）头上弹出气泡。npcid=0 弹在玩家头上；bubbleid=0 将整组气泡依次全弹一遍；duration 省略则使用配置默认时长",
  param = {
    {
      index = 1,
      name = "NPC ID（0=玩家）",
      type = "uint"
    },
    {
      index = 2,
      name = "气泡组 groupId",
      type = "uint"
    },
    {
      index = 3,
      name = "气泡 bubbleId（0=整组依次弹）",
      type = "uint"
    },
    {
      index = 4,
      name = "持续时长（秒，可选，缺省=配置默认）",
      type = "float",
      is_unrequired = true
    }
  },
  examples = "GmShowBubble 1005 5 0 10",
  keyword = "气泡",
  fun = function(params)
    local npc_id = tonumber(params[1]) or 0
    local group_id = tonumber(params[2]) or 0
    local bubble_id = tonumber(params[3]) or 0
    local duration = tonumber(params[4]) or -1
    if group_id == 0 then
      UIUtil.show_tips("groupId 不能为 0")
      return
    end
    
    local function do_show_bubble()
      CsBubbleModuleUtil.GMShowBubble(npc_id, group_id, bubble_id, duration)
      local tip = string.format("已触发气泡: npcId=%d groupId=%d bubbleId=%d duration=%s", npc_id, group_id, bubble_id, 0 < duration and tostring(duration) .. "s" or "默认")
      UIUtil.show_tips(tip)
    end
    
    if npc_id == 0 then
      do_show_bubble()
      return
    end
    local npc_guid = CsUIUtil.GetNpcGuidByConfigId(npc_id)
    if npc_guid ~= 0 then
      do_show_bubble()
    else
      UIUtil.show_tips(string.format("NPC %d 不在场景中，正在添加，1.5秒后弹气泡...", npc_id))
      GMPro:send_gm("ADDNPC " .. npc_id, true)
      CsCoroutineManagerUtil.Invoke(1.5, do_show_bubble)
    end
  end
}
commands.GmShowStarSeaEncounterTip = {
  name = "GmShowStarSeaEncounterTip",
  cname = "弹出星海偶遇HUD提示",
  desc = "弹出星海探索偶遇 HUD 4区提示，文本固定为“弹出测试”",
  examples = "GmShowStarSeaEncounterTip",
  keyword = "星海偶遇HUD",
  fun = function()
    EventCenter.Broadcast(EventID.ShowStarSeaEncounterTip, "弹出测试")
    UIUtil.show_tips("已触发星海偶遇HUD提示")
  end
}
commands.AudioNetDiskHowTo = {
  name = "AudioNetDiskHowTo",
  cname = "[说明] 网盘下载使用流程",
  desc = "点「发送」在屏幕顶部堆叠弹出完整 4 步流程(单行 toast,约 20 秒自动消失)",
  param = nil,
  keyword = "音效",
  fun = function()
    local toast = CS.miHoYo.HYG.Audio.NetDisk.AudioNetDiskToast
    local lines = {
      "【网盘下载/刷新音频 PCK 的 4 步流程】",
      "步骤1 设置网盘账密:点「设置网盘账密」填账号密码,仅存进程内存,重启需重设",
      "步骤2 同步网盘索引:点「同步音频网盘索引」,成功后 branch/platform/revision 三级下拉刷新",
      "步骤3 下载音频:点「从网盘下载音频」选三级参数后发送,下载完自动热刷(建议先回登陆/主城)",
      "步骤4 排查:401→重做1;下拉空→重做2;提示白名单→联系运维;音效未更新→查 LogCat ReloadAllPck"
    }
    for i = #lines, 1, -1 do
      toast.Show(lines[i], 20)
    end
  end
}
commands.DownloadAudioFromNetDisk = {
  name = "DownloadAudioFromNetDisk",
  cname = "从网盘下载音频",
  desc = "从内网网盘下载指定 branch/platform/revision 的音频 PCK,覆盖到 persistentData 后热刷。若下拉空请先点'同步音频网盘索引'",
  param = {
    {
      index = 1,
      name = "分支(branch)",
      type = "string",
      value_dropdown = "fun:AudioNetDisk_GetBranches"
    },
    {
      index = 2,
      name = "平台(platform)",
      type = "string",
      value_dropdown = "fun:AudioNetDisk_GetPlatforms",
      dynamic_value_dropdown = true
    },
    {
      index = 3,
      name = "版本号(revision)",
      type = "string",
      value_dropdown = "fun:AudioNetDisk_GetRevisions",
      dynamic_value_dropdown = true
    }
  },
  keyword = "音效",
  fun = function(params)
    local branch = params[1]
    local platform = params[2]
    local revision = params[3]
    CS.miHoYo.HYG.GM.GM.DoDownloadAudioFromNetDisk(branch, platform, revision)
  end
}
commands.SyncAudioNetDiskIndex = {
  name = "SyncAudioNetDiskIndex",
  cname = "同步音频网盘索引",
  desc = "清理本地 index 缓存并强制从网盘重新拉取全局索引,用于'从网盘下载音频'的三级下拉刷新",
  param = nil,
  keyword = "音效",
  fun = function()
    CS.miHoYo.HYG.GM.GM.DoSyncAudioNetDiskIndex()
  end
}
commands.SetAudioNetDiskAuth = {
  name = "SetAudioNetDiskAuth",
  cname = "设置网盘账密",
  desc = "配置音频网盘 Basic Auth 账号密码,仅存进程内存。index/manifest/pck 下载共用",
  no_history_save = true,
  param = {
    {
      index = 1,
      name = "账号(user)",
      type = "string"
    },
    {
      index = 2,
      name = "密码(password)",
      type = "string"
    }
  },
  keyword = "音效",
  fun = function(params)
    local user = params[1]
    local password = params[2]
    CS.miHoYo.HYG.GM.GM.DoSetAudioNetDiskAuth(user, password)
  end
}
commands.ClearAudioNetDiskAuth = {
  name = "ClearAudioNetDiskAuth",
  cname = "清除网盘账密",
  desc = "清除已保存的音频网盘 Basic Auth 账密",
  param = nil,
  keyword = "音效",
  fun = function()
    CS.miHoYo.HYG.GM.GM.DoClearAudioNetDiskAuth()
  end
}
commands.ITEM_SET_EXPIRE_TIME = {
  name = "ITEM_SET_EXPIRE_TIME",
  cname = "设置道具过期时间并刷新天",
  desc = "输入ConfigId选择背包中的道具GUID，设置过期时间(天)",
  param = {
    {
      index = 1,
      name = "ConfigId",
      type = "uint",
      value_dropdown = "cfg:IdCfg:id&name"
    },
    {
      index = 2,
      name = "道具GUID",
      type = "ulong",
      value_dropdown = "fun:get_bag_guid_by_config_id",
      dynamic_value_dropdown = true
    },
    {
      index = 3,
      name = "过期时间(偏移天)",
      type = "int",
      value_dropdown = "",
      default_value = "value:0"
    }
  },
  examples = "ITEM_SET_EXPIRE_TIME123456 0",
  keyword = "背包",
  fun = function(params)
    if #params == 3 then
      local msg = CS.Proto.GMCmdReq()
      msg.CmdData = "ITEM_SET_EXPIRE_TIME " .. params[2] .. " " .. params[3]
      NetHandlerIns:send_msg(msg)
      msg.CmdData = "REFRESH_DAILY 0"
      NetHandlerIns:send_msg(msg)
    end
  end
}
commands.ShowCurrentSceneIndex = {
  name = "ShowCurrentSceneIndex",
  cname = "显示当前场景ID",
  desc = "弹气泡显示当前 SceneIndex(WorldId/SceneId/InstanceId) 与 GameSceneUtility 配置 ID",
  param = nil,
  examples = "ShowCurrentSceneIndex",
  keyword = "场景",
  fun = function()
    if not GameSceneUtility.HasScene() then
      UIUtil.show_tips("[场景] 当前没有加载场景")
      Logger.Log("[场景] 当前没有加载场景")
      return
    end
    local idx = GameplayUtilities_Common.GetCurSceneIndex()
    local world_id = idx and tostring(idx.WorldId) or "nil"
    local idx_scene_id = idx and tostring(idx.SceneId) or "nil"
    local idx_inst_id = idx and tostring(idx.InstanceId) or "nil"
    local cfg_scene_id = GameSceneUtility.GetCurrentSceneId()
    local scene_type = GameSceneUtility.GetCurrentSceneType()
    local msg = string.format("[场景] WorldId=%s SceneId=%s InstanceId=%s | Util.SceneId=%s Type=%s", world_id, idx_scene_id, idx_inst_id, tostring(cfg_scene_id), tostring(scene_type))
    Logger.Log(msg)
    UIUtil.show_tips(msg)
  end
}
commands.DialogSpeedDebug = {
  name = "DialogSpeedDebug",
  cname = "对话速度Debug",
  desc = "开关对话加速(Debug)。参数 1 开启加速，0 恢复正常速度；缺省则切换当前状态",
  param = {
    {
      index = 1,
      name = "开关(1开启加速/0恢复，缺省切换)",
      type = "uint",
      is_unrequired = true,
      value_dropdown = "valuelist:1&开启加速#0&恢复正常",
      default_value = "value:1"
    }
  },
  examples = "DialogSpeedDebug 1",
  keyword = "性能",
  fun = function(params)
    local arg = params and params[1]
    local switch_on
    if arg == nil or arg == "" then
      switch_on = not CsPerformanceManagerUtil.DebugDialogSpeedSwitch
    else
      arg = string.lower(tostring(arg))
      switch_on = arg == "1" or arg == "on" or arg == "true"
    end
    CsPerformanceManagerUtil.DebugDialogSpeedSwitch = switch_on
    if switch_on then
      UIUtil.show_tips("对话已加速")
    else
      UIUtil.show_tips("对话恢复正常速度")
    end
  end
}
commands.ThemeBpSetPurchased = {
  name = "TS_SetBpPurchased",
  cname = "BP购买状态",
  desc = "设置指定BP的购买状态。0=取消购买, 1=购买（服务器命令 THEME_BP_SET_PURCHASED）",
  param = {
    {
      index = 1,
      name = "BP_id",
      type = "uint"
    },
    {
      index = 2,
      name = "开关(0取消/1购买)",
      type = "uint",
      value_dropdown = "valuelist:1&购买#0&取消购买",
      default_value = "value:1"
    }
  },
  keyword = "赛季&BP",
  fun = function(params)
    GMPro:send_gm("THEME_BP_SET_PURCHASED " .. table.concat(params, " "), true, true)
  end
}
commands.OpenStateChange = {
  name = "OPEN_STATE_CHANGE",
  cname = "功能开关",
  desc = "修改OpenState开关。赛季BP功能ID=73",
  param = {
    {
      index = 1,
      name = "OpenState ID",
      type = "uint",
      default_value = "value:73"
    },
    {
      index = 2,
      name = "开关",
      type = "uint",
      value_dropdown = "valuelist:1&开启#0&关闭",
      default_value = "value:1"
    }
  },
  keyword = "赛季&BP",
  fun = function(params)
    GMPro:send_gm("OPEN_STATE_CHANGE " .. params[1] .. " " .. params[2], true, true)
  end
}

local function _collect_open_state_list()
  local list = {}
  local names = Enum.GetNames(typeof(OpenStateType))
  for i = 0, names.Length - 1 do
    local name = names:GetValue(i)
    local value = OpenStateUtil.ConvertStringToStateTypeValue(name)
    if value ~= 0 then
      local state_type = OpenStateType[name]
      table.insert(list, {
        value = value,
        name = name,
        is_open = OpenStateUtil.GetStateIsOpen(state_type),
        open_time = OpenStateUtil.GetStateOpenTime(state_type)
      })
    end
  end
  table.sort(list, function(a, b)
    return a.value < b.value
  end)
  return list
end

local function _format_open_state(info)
  return string.format("%d\t%s\t%s\topen_time=%d", info.value, info.name, info.is_open and "开启" or "关闭", info.open_time)
end

commands.OpenStateQuery = {
  name = "OpenStateQuery",
  cname = "查看OpenState",
  desc = "查看客户端缓存的OpenState开关状态（数据来自服务器下发）。填枚举值查单条；留空则输出全部到日志",
  param = {
    {
      index = 1,
      name = "OpenState ID(留空=全部)",
      type = "uint",
      is_unrequired = true
    }
  },
  examples = "OpenStateQuery 73 / OpenStateQuery",
  keyword = "测试",
  fun = function(params)
    local arg = params and params[1]
    local list = _collect_open_state_list()
    if arg ~= nil and arg ~= "" then
      local target = tonumber(arg)
      if target == nil then
        UIUtil.show_tips("参数无效：" .. tostring(arg))
        return
      end
      for _, info in ipairs(list) do
        if info.value == target then
          local msg = "[GM][OpenState] " .. _format_open_state(info)
          Logger.Log(msg)
          UIUtil.show_tips(msg)
          return
        end
      end
      UIUtil.show_tips("未找到OpenState：" .. tostring(target))
      return
    end
    local open_count = 0
    local lines = {}
    for _, info in ipairs(list) do
      if info.is_open then
        open_count = open_count + 1
      end
      table.insert(lines, _format_open_state(info))
    end
    local summary = string.format("[GM][OpenState] 共%d项，开启%d项，关闭%d项", #list, open_count, #list - open_count)
    Logger.Log(summary .. "\n" .. table.concat(lines, "\n"))
    UIUtil.show_tips(summary .. "，明细见日志")
  end
}
commands.OpenThemeSeasonPage = {
  name = "OpenThemeSeasonPage",
  cname = "打开赛季主界面",
  desc = "直接打开赛季集合页",
  param = nil,
  keyword = "赛季&BP",
  fun = function(params)
    theme_season_module:open_theme_season_main_page()
    GMPro:close_self()
  end
}
commands.ThemeBpOpenItemExchange = {
  name = "OpenBpItemExchange",
  cname = "开启道具购买BP",
  desc = "为当前账号开启道具兑换购买BP的应急开关（服务器命令 ES_ADD 62）",
  param = nil,
  keyword = "赛季&BP",
  fun = function(params)
    GMPro:send_gm("ES_ADD 62 {}", true, true)
  end
}
commands.ThemeSeasonResetSeason = {
  name = "TS_ResetSeason",
  cname = "重置赛季",
  desc = "重置赛季状态并重新检测当前赛季（服务器命令 THEME_BP_RESET_SEASON）。高影响操作，仅测试环境使用",
  param = nil,
  keyword = "赛季&BP",
  fun = function(params)
    GMPro:send_gm("THEME_BP_RESET_SEASON", true, true)
  end
}
commands.ThemeSeasonExpireAllGifts = {
  name = "TS_ExpireAllGifts",
  cname = "退回全部赠礼",
  desc = "强制退回当前所有社交赠礼（服务器命令 SOCIAL_GIFT_EXPIRE_ALL），用于验证赠礼超时退回表现",
  param = nil,
  keyword = "赛季&BP",
  fun = function(params)
    GMPro:send_gm("SOCIAL_GIFT_EXPIRE_ALL", true, true)
  end
}
commands.ThemeSeasonDebugMode = {
  name = "TS_DebugMode",
  cname = "BP调试模式",
  desc = "本地调试开关：开启后赛季故事详情desc追加BeginTask/EndTask/ActivityId，季卡选购界面追加当前BP档位ID与枚举名",
  param = {
    {
      index = 1,
      name = "开关",
      type = "uint",
      value_dropdown = "valuelist:1&开启#0&关闭",
      default_value = "value:1"
    }
  },
  keyword = "赛季&BP",
  fun = function(params)
    local on = tonumber(params[1]) == 1
    theme_season_module:set_debug_mode(on)
    UIUtil.show_tips(on and "BP调试模式已开启" or "BP调试模式已关闭")
  end
}
commands.ThemeSeasonNpcStage = {
  name = "TS_NpcStage",
  cname = "BP展示NPC模型",
  desc = "本地开关：开启后印象馆页/星湾兑换页签展示 NPC 星球（默认态看 NPC，点物品运镜预览）；关闭时星球照常加载但隐藏，界面只留 UI 且进界面即选中默认项。特殊奖励演出不受本开关影响，恒走星球舞台",
  param = {
    {
      index = 1,
      name = "开关",
      type = "uint",
      value_dropdown = "valuelist:1&开启#0&关闭",
      default_value = "value:1"
    }
  },
  keyword = "赛季&BP",
  fun = function(params)
    local on = tonumber(params[1]) == 1
    theme_season_module:set_npc_stage_enabled(on)
    theme_season_module:refresh_active_exchange_stage_visible()
    UIUtil.show_tips(on and "BP展示NPC模型：已开启" or "BP展示NPC模型：已关闭")
  end
}
commands.ThemeSeasonBonusPerform = {
  name = "TS_BonusPerform",
  cname = "BP特殊奖励演出",
  desc = "在兑换界面（印象馆页 / 星湾兑换页签）打开时触发一次特殊奖励演出：收起UI → 相机回全景 → 阿奇宝飞入 → NPC台词 → 奖励弹窗 → 恢复UI。只走表现，不发兑换请求也不改兑换数据",
  param = {
    {
      index = 1,
      name = "奖励物品id(0=取当前NPC的bonus商品)",
      type = "uint",
      default_value = "value:0"
    },
    {
      index = 2,
      name = "复数领取",
      type = "uint",
      value_dropdown = "valuelist:0&单件#1&复数",
      default_value = "value:0"
    }
  },
  keyword = "赛季&BP",
  fun = function(params)
    local item_id = tonumber(params[1]) or 0
    local is_batch = tonumber(params[2]) == 1
    local started, reason = theme_season_module:debug_start_npc_bonus_perform(item_id, is_batch)
    UIUtil.show_tips(started and "特殊奖励演出已触发" or "触发失败：" .. reason)
  end
}
commands.ThemeSeasonForceSeasonEnd = {
  name = "TS_ForceSeasonEnd",
  cname = "模拟赛季关闭",
  desc = "本地模拟赛季已关闭：客户端赛季状态恒为已结束，不受服务器活动通知重算影响，关闭开关后立刻按服务器数据恢复。只改客户端表现，已打开的界面需重开才刷新",
  param = {
    {
      index = 1,
      name = "开关",
      type = "uint",
      value_dropdown = "valuelist:1&开启#0&关闭",
      default_value = "value:1"
    }
  },
  keyword = "赛季&BP",
  fun = function(params)
    local on = tonumber(params[1]) == 1
    theme_season_module:set_force_season_ended(on)
    UIUtil.show_tips(on and "已模拟赛季关闭" or "已恢复服务器赛季状态")
  end
}
commands.ThemeSeasonDumpStory = {
  name = "TS_DumpStory",
  cname = "输出剧情章节状态",
  desc = "把所有赛季剧情幕/章节的任务状态(begin/end)、活动时间与状态、章节状态、锁定原因、奖励领取状态输出到日志",
  param = nil,
  keyword = "赛季&BP",
  fun = function(params)
    theme_season_module:dump_story_chapters_to_log()
    UIUtil.show_tips("剧情章节状态已输出到日志")
  end
}
commands.ThemeSeasonClearEntryTip = {
  name = "TS_ClearEntryTip",
  cname = "清除赛季入口tip记录",
  desc = "清除指定赛季HUD入口tip的已展示记录（红点持久化），清除后重新进入可再次弹出tip，供QA复测。赛季ID填0则用当前赛季",
  param = {
    {
      index = 1,
      name = "赛季ID(0=当前赛季)",
      type = "uint",
      default_value = "value:0"
    }
  },
  keyword = "赛季&BP",
  fun = function(params)
    local season_id = tonumber(params[1]) or 0
    if season_id <= 0 then
      season_id = theme_season_module:get_cur_season_id()
    end
    red_point_module:delete_record_with_id(red_point_module.red_point_type.theme_season_entry_tip_shown, season_id)
    UIUtil.show_tips("已清除赛季" .. tostring(season_id) .. "的入口tip记录")
  end
}
commands.ThemeSeasonClearPvRecord = {
  name = "TS_ClearPvRecord",
  cname = "清除赛季PV观看记录",
  desc = "清除赛季PV已观看记录（红点持久化，按PV配置ID记录），清除后重新进入赛季集合页（故事已开启）会再次自动全屏首播，供QA复测。PV配置ID填0则清空全部PV记录",
  param = {
    {
      index = 1,
      name = "PV配置ID(0=清空全部)",
      type = "uint",
      default_value = "value:0"
    }
  },
  examples = "TS_ClearPvRecord 0",
  keyword = "赛季&BP",
  fun = function(params)
    local pv_id = tonumber(params and params[1]) or 0
    local record_type = red_point_module.red_point_type.theme_season_pv_played
    if pv_id <= 0 then
      red_point_module:delete_all_record(record_type)
      UIUtil.show_tips("已清空全部赛季PV观看记录")
      return
    end
    red_point_module:delete_record_with_id(record_type, pv_id)
    UIUtil.show_tips("已清除PV" .. tostring(pv_id) .. "的观看记录")
  end
}
commands.ThemeSeasonNpcGoodsClear = {
  name = "TS_NpcGoodsClear",
  cname = "清空NPC兑换线",
  desc = "清空NPC商品兑换记录。填NPC配置ID清空单个NPC（服务器命令 NPC_GOODS_CLEAR），填ALL清空全部NPC（服务器命令 NPC_GOODS_CLEAR_ALL）",
  param = {
    {
      index = 1,
      name = "NPC配置ID / ALL",
      type = "string"
    }
  },
  examples = "TS_NpcGoodsClear 1008 / TS_NpcGoodsClear ALL",
  keyword = "赛季&BP",
  fun = function(params)
    local arg = params and params[1]
    if arg == nil or arg == "" then
      UIUtil.show_tips("请填写NPC配置ID或ALL")
      return
    end
    if string.upper(arg) == "ALL" then
      GMPro:send_gm("NPC_GOODS_CLEAR_ALL", true, true)
      return
    end
    if tonumber(arg) == nil then
      UIUtil.show_tips("参数无效：" .. tostring(arg))
      return
    end
    GMPro:send_gm("NPC_GOODS_CLEAR " .. table.concat(params, " "), true, true)
  end
}
commands.XhsSetLevel = {
  name = "XHS_SET_LEVEL",
  cname = "小街角-设置创作者等级",
  desc = "设置当前玩家小街角创作者等级（服务器命令，等级/经验服务器权威）",
  param = {
    {
      index = 1,
      name = "等级",
      type = "uint",
      default_value = "value:1"
    }
  },
  examples = "XHS_SET_LEVEL 5",
  keyword = "小街角",
  fun = function(params)
    GMPro:send_gm("XHS_SET_LEVEL " .. params[1], true, true)
  end
}
commands.XhsAddExp = {
  name = "XHS_ADD_EXP",
  cname = "小街角-增加创作者经验",
  desc = "为当前玩家增加小街角创作者经验（服务器命令，累计/晋级判定服务器权威）",
  param = {
    {
      index = 1,
      name = "经验值",
      type = "uint",
      default_value = "value:1"
    }
  },
  examples = "XHS_ADD_EXP 100",
  keyword = "小街角",
  fun = function(params)
    GMPro:send_gm("XHS_ADD_EXP " .. params[1], true, true)
  end
}
commands.OpenMapPage = {
  name = "OpenMapPage",
  cname = "打开地图",
  desc = "强制调起地图界面（等价手机-地图App）",
  param = nil,
  keyword = "界面",
  fun = function(params)
    CsMap3DManagerUtil.OpenMapUI()
  end
}
commands.OpenWorldEditor = {
  name = "OpenWorldEditor",
  cname = "星球建设",
  desc = "进入星球建设/俯视编辑（等价手机-星球建设App）",
  param = nil,
  keyword = "界面",
  fun = function(params)
    if world_editor_module:check_can_enter_world_editor() then
      world_editor_module:enter_world_editor()
    end
  end
}
commands.OpenCamera = {
  name = "OpenCamera",
  cname = "打开相机",
  desc = "进入拍照模式（等价手机-相机App）",
  param = nil,
  keyword = "界面",
  fun = function(params)
    UINavigatorIns.enter_photograph()
  end
}
commands.CloseAllUI = {
  name = "CloseAllUI",
  cname = "关闭所有界面",
  desc = "关闭栈中所有 UI 界面(保留主城)，用于自动化用例间复位",
  param = nil,
  keyword = "界面",
  fun = function(params)
    UIManagerInstance:close_all_stack_window_without_main_page()
  end
}
commands.ExitWorldEditor = {
  name = "ExitWorldEditor",
  cname = "退出星球建设",
  desc = "退出星球建设/俯视编辑(不保存)，自动化专属退出",
  param = nil,
  keyword = "界面",
  fun = function(params)
    world_editor_module:exit_world_editor(false)
  end
}
commands.ClosePage = {
  name = "ClosePage",
  cname = "关闭指定界面",
  desc = "按界面路径关闭(调其 close_self)，关 CloseAllUI 关不掉的页，如 ClosePage UI/Friend/StarFriendSocialPage",
  param = {
    {
      index = 1,
      name = "界面类相对路径",
      type = ""
    }
  },
  keyword = "界面",
  fun = function(params)
    if 1 <= #params then
      local page = UIManagerInstance:is_show(params[1])
      if not is_null(page) then
        page:close_self()
      end
    end
  end
}
commands.OpenFriendSocial = {
  name = "OpenFriendSocial",
  cname = "打开友呼社交页",
  desc = "正规打开好友社交页(走 social_module、带 view_type 正常注册)，配 CloseFriendSocial 才能正常关+卸场景",
  param = nil,
  keyword = "界面",
  fun = function(params)
    social_module:open_star_friend_social_page()
  end
}
commands.CloseFriendSocial = {
  name = "CloseFriendSocial",
  cname = "关闭友呼社交页",
  desc = "关好友社交页并卸载好友信息场景(SceneMap_405)。友呼带子场景，ClosePage 只关UI不卸场景，故专门处理",
  param = nil,
  keyword = "界面",
  fun = function(params)
    local page = UIManagerInstance:is_show("UI/Friend/StarFriendSocialPage") or UIManagerInstance:get_window_by_class("UI/Friend/StarFriendSocialPage")
    if not is_null(page) then
      page:close_self()
    end
    if star_friend_social_module and star_friend_social_module.exit_star_friend_info_page then
      star_friend_social_module:exit_star_friend_info_page(true)
    end
  end
}
commands.OpenHairDyeingPage = {
  name = "OpenHairDyeingPage",
  cname = "打开发型染色界面",
  desc = "打开发型染色主界面（模式选择 → 花朵染 / 染色剂染），GM 调试用",
  param = nil,
  examples = "OpenHairDyeingPage",
  keyword = "界面",
  fun = function(params)
    hair_dyeing_module:open_hair_dyeing_page()
  end
}
commands.ResetHUDCustomize = {
  name = "ResetHUDCustomize",
  cname = "重置HUD自定义布局",
  desc = "清空HUD自定义布局本地存储(LocalSaveData)。若自定义页面已打开,需手动关闭重新打开以刷新布局",
  param = nil,
  examples = "ResetHUDCustomize",
  keyword = "界面",
  fun = function(params)
    PlayerControlConfig.ResetHUDCustomize()
    Logger.Log("[GM] ResetHUDCustomize: storage cleared")
  end
}
commands.AddBuff = {
  name = "AddBuff",
  cname = "添加Buff",
  desc = "给玩家添加指定Buff，targetGuid/sourceGuid 均为玩家自身",
  param = {
    {
      index = 1,
      name = "BuffId",
      type = "uint"
    },
    {
      index = 2,
      name = "叠层数",
      type = "int",
      default_value = "value:1"
    }
  },
  examples = "AddBuff 1001 1",
  keyword = "Buff",
  fun = function(params)
    local buff_id = tonumber(params[1])
    local stack_count = tonumber(params[2]) or 1
    local player_guid = player_module:get_player_guid()
    CsGameplayUtilitiesBuffUtil.ApplyBuff(player_guid, buff_id, player_guid, stack_count)
  end
}
commands.RemoveBuff = {
  name = "RemoveBuff",
  cname = "移除Buff",
  desc = "移除玩家身上的指定Buff，targetGuid/sourceGuid 均为玩家自身",
  param = {
    {
      index = 1,
      name = "BuffId",
      type = "uint"
    },
    {
      index = 2,
      name = "叠层数",
      type = "int",
      default_value = "value:1"
    }
  },
  examples = "RemoveBuff 1001 1",
  keyword = "Buff",
  fun = function(params)
    local buff_id = tonumber(params[1])
    local stack_count = tonumber(params[2]) or 1
    local player_guid = player_module:get_player_guid()
    CsGameplayUtilitiesBuffUtil.RemoveBuff(player_guid, buff_id, player_guid, stack_count)
  end
}
commands.ShowSpringFestivalFireworkOpenTip = {
  name = "ShowSpringFestivalFireworkOpenTip",
  cname = "春节-烟火大会开启Tips",
  desc = "强制播放烟火大会开启Tips，用于反复测试动效；不修改活动状态、红点或已展示记录。",
  param = {},
  examples = "ShowSpringFestivalFireworkOpenTip",
  keyword = "春节 烟火大会 Tips 动效",
  fun = function(_params)
    local tip_state = spring_festival_activity_module.corner_open_tip_state.firework
    hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.spring_festival_corner_open_tip, tip_state)
  end
}
commands.ShowSpringFestivalTasselTip = {
  name = "ShowSpringFestivalTasselTip",
  cname = "春节-福袋掉落上限Tips",
  desc = "强制播放春节福袋掉落上限Tips；group_id 2=数量降低，3=无法再获得。",
  param = {
    {
      index = 1,
      name = "提示状态",
      type = "uint",
      value_dropdown = "valuelist:2&数量降低#3&无法再获得",
      default_value = "value:2"
    }
  },
  examples = "ShowSpringFestivalTasselTip 2",
  keyword = "春节 福袋 绶带 Tips 动效",
  fun = function(params)
    local group_id = tonumber(params[1]) or 2
    if group_id ~= 2 and group_id ~= 3 then
      Logger.LogWarning("[GM][ShowSpringFestivalTasselTip] invalid group_id: " .. tostring(group_id))
      return
    end
    hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.spring_festival_tassel_tip, group_id)
  end
}
commands.ShowHUDRequest = {
  name = "ShowHUDRequest",
  cname = "HUD请求区弹窗",
  desc = "调起分区6(HUDRequestAreaPanel)的请求弹窗，用于纯显示测试，回调只打日志不发真协议。" .. "显示时间：玩家申请拜访/NPC申请写 timeout_seconds，场景活动邀请写 count_down；" .. "NPC来电无倒计时、挚友邀请倒计时在UI里写死10秒，这两种该参数无效。" .. "分区6同一时刻只展示一个：优先级更高的会顶掉正在展示的，同级或更低的排队等前一个结束" .. "(玩家申请拜访/场景活动/挚友邀请=50，NPC申请/NPC来电=10)。",
  param = {
    {
      index = 1,
      name = "请求类别",
      type = "uint",
      value_dropdown = "valuelist:1&SocialConfirmDialog-玩家申请拜访#2&SocialConfirmDialog-NPC申请#13&SocialConfirmDialog-场景活动邀请#6&PhoneCallDialog-NPC来电#24&PlayerIntimacyConfirmDialog-挚友邀请",
      default_value = "value:1"
    },
    {
      index = 2,
      name = "显示时间(秒)",
      type = "float",
      is_unrequired = true,
      default_value = "value:10"
    },
    {
      index = 3,
      name = "npc_id(NPC申请/NPC来电) 或 好友uid(挚友邀请)",
      type = "uint",
      is_unrequired = true,
      value_dropdown = "fun:get_all_npc_config_id",
      default_value = "value:0"
    }
  },
  examples = "ShowHUDRequest 1 10",
  keyword = "界面",
  fun = function(params)
    params = params or {}
    local ui_types = hud_info_module.hud_ui_type
    local interact_types = social_module.social_multi_play_visite_interact_type
    local ui_type = tonumber(params[1]) or ui_types.social_confirm_popup
    local duration = tonumber(params[2]) or 10
    local target_id = tonumber(params[3]) or 0
    if duration <= 0 then
      duration = 10
    end
    
    local function gm_log_choice(choice)
      Logger.Log("[GM][ShowHUDRequest] ui_type=" .. tostring(ui_type) .. " choice=" .. tostring(choice))
      EventCenter.Broadcast(EventID.LuaShowTips, "HUD请求弹窗：" .. tostring(choice))
    end
    
    if ui_type == ui_types.social_confirm_popup then
      hud_info_module:show_hud_info_ui(ui_type, {
        uid = 0,
        from_name = "GM测试玩家",
        interact_type = interact_types.apply_visit_player_mainland,
        source = "player_visit",
        timeout_seconds = duration,
        callback = function(from_uid, accept)
          gm_log_choice(accept and "同意" or "拒绝")
        end
      })
    elseif ui_type == ui_types.npc_confirm_popup then
      if target_id <= 0 then
        EventCenter.Broadcast(EventID.LuaShowTips, "NPC申请需要填第3个参数 npc_id")
        return
      end
      hud_info_module:show_hud_info_ui(ui_type, {
        npc_id = target_id,
        interact_type = interact_types.npc_confirm,
        timeout_seconds = duration,
        agree_callback = function()
          gm_log_choice("同意")
        end,
        refuse_callback = function()
          gm_log_choice("拒绝")
        end,
        timeout_callback = function()
          gm_log_choice("超时")
        end
      })
    elseif ui_type == ui_types.scene_activity then
      hud_info_module:show_hud_info_ui(ui_type, {
        uid = 0,
        source = "scene_activity",
        count_down = duration,
        callback = function(from_uid, accept)
          gm_log_choice(accept and "同意" or "拒绝")
        end
      })
    elseif ui_type == ui_types.npc_phone_call then
      if target_id <= 0 then
        EventCenter.Broadcast(EventID.LuaShowTips, "NPC来电需要填第3个参数 npc_id")
        return
      end
      hud_info_module:show_hud_info_ui(ui_type, {npc_id = target_id})
    elseif ui_type == ui_types.bestie_request_tip then
      if target_id <= 0 or not social_module:is_friend(target_id) then
        EventCenter.Broadcast(EventID.LuaShowTips, "挚友邀请需要在第3个参数填一个真实好友uid")
        return
      end
      hud_info_module:show_hud_info_ui(ui_type, {uid = target_id})
    else
      EventCenter.Broadcast(EventID.LuaShowTips, "ui_type " .. tostring(ui_type) .. " 未注册在请求区(分区6)")
    end
  end
}
commands.CloseHUDRequest = {
  name = "CloseHUDRequest",
  cname = "关闭HUD请求区弹窗",
  desc = "按类别移除分区6的请求弹窗，对应 hud_info_module:remove_hud_info_ui",
  param = {
    {
      index = 1,
      name = "请求类别",
      type = "uint",
      value_dropdown = "valuelist:1&SocialConfirmDialog-玩家申请拜访#2&SocialConfirmDialog-NPC申请#13&SocialConfirmDialog-场景活动邀请#6&PhoneCallDialog-NPC来电#24&PlayerIntimacyConfirmDialog-挚友邀请",
      default_value = "value:1"
    }
  },
  examples = "CloseHUDRequest 1",
  keyword = "界面",
  fun = function(params)
    local ui_type = tonumber(params and params[1])
    if not ui_type then
      return
    end
    hud_info_module:remove_hud_info_ui(ui_type)
  end
}
commands.ShowHUDAchieve = {
  name = "ShowHUDAchieve",
  cname = "HUD成就区弹窗",
  desc = "调起分区7(HUDAchieveAreaPanel)的成就/提示弹窗，用于纯显示测试，回调只打日志不发真协议。" .. "分区7与分区6(请求区)的顶替策略不同：HUDAchieveAreaPanel:_update_ui_queue 只要队列里还有 preparing/showing 的条目就直接return，" .. "从不主动关闭正在展示的面板——是严格串行排队，新来的不会顶掉正在展示的。" .. "achieve_area_ui_priority 里这9种类型优先级全部是10(同级)，所以实际表现基本是先到先播的FIFO队列。" .. "部分类型的 ui_data 里必须带一个真实存在的配置/数据id(络米成就id/图鉴物品id/派遣NPC特殊互动配置id/蓝图或栖息地配置id)，" .. "填错或不填会走提示分支而不会硬造假数据；另几种类型(玩家抵达/离开、每日任务、星订单完成、灯谜活跃度)不依赖具体id，可以直接测。",
  param = {
    {
      index = 1,
      name = "成就类别",
      type = "uint",
      value_dropdown = "valuelist:3&络米成就(足迹)提示#7&玩家抵达提示#8&玩家离开提示#11&图鉴解锁/更新提示#18&星空街市每日任务提示#23&NPC派遣奖励领取提示#28&星订单完成提示#34&蓝图/栖息地发现提示#36&猜灯谜活跃度提示",
      default_value = "value:3"
    },
    {
      index = 2,
      name = "辅助id(络米成就id/图鉴物品id/派遣互动配置id/蓝图或栖息地配置id，其余类型不需要)",
      type = "uint",
      is_unrequired = true,
      default_value = "value:0"
    },
    {
      index = 3,
      name = "蓝图/栖息地发现提示专用：0=官方蓝图 1=栖息地",
      type = "uint",
      is_unrequired = true,
      value_dropdown = "valuelist:0&官方蓝图#1&栖息地",
      default_value = "value:0"
    }
  },
  examples = "ShowHUDAchieve 11 10001",
  keyword = "界面",
  fun = function(params)
    params = params or {}
    local ui_types = hud_info_module.hud_ui_type
    local ui_type = tonumber(params[1]) or ui_types.lemi_achieve_tip
    local target_id = tonumber(params[2]) or 0
    local sub_flag = tonumber(params[3]) or 0
    
    local function gm_log(msg)
      Logger.Log("[GM][ShowHUDAchieve] ui_type=" .. tostring(ui_type) .. " " .. tostring(msg))
    end
    
    if ui_type == ui_types.lemi_achieve_tip then
      if target_id <= 0 then
        EventCenter.Broadcast(EventID.LuaShowTips, "络米成就提示需要在第2个参数填一个玩家当前进行中的络米成就id")
        return
      end
      local achieve_data = le_mi_achievement_module:get_cur_achieve_data_by_id(target_id)
      if is_null(achieve_data) then
        EventCenter.Broadcast(EventID.LuaShowTips, "找不到络米成就id=" .. tostring(target_id) .. "对应的进行中数据，换一个id试试")
        return
      end
      gm_log("id=" .. tostring(target_id))
      hud_info_module:show_hud_info_ui(ui_type, {id = target_id})
    elseif ui_type == ui_types.player_arrived_tip then
      gm_log("GM测试玩家 抵达")
      hud_info_module:show_hud_info_ui(ui_type, "GM测试玩家")
    elseif ui_type == ui_types.player_leave_tip then
      gm_log("GM测试玩家 离开")
      hud_info_module:show_hud_info_ui(ui_type, "GM测试玩家")
    elseif ui_type == ui_types.codex_update_tip then
      if target_id <= 0 then
        EventCenter.Broadcast(EventID.LuaShowTips, "图鉴解锁提示需要在第2个参数填一个真实存在的图鉴物品id")
        return
      end
      local codex_data = codex_module:get_data_by_id(target_id)
      if is_null(codex_data) then
        EventCenter.Broadcast(EventID.LuaShowTips, "找不到图鉴物品id=" .. tostring(target_id) .. "对应的数据，换一个id试试")
        return
      end
      gm_log("codex item id=" .. tostring(target_id))
      hud_info_module:show_hud_info_ui(ui_type, {
        id = target_id,
        data = codex_data,
        type = codex_data.Type,
        hud_sub_type = codex_module.hud_sub_type.unlock,
        is_color_variant = false
      })
    elseif ui_type == ui_types.galactic_bazaar_daily_mission_tip then
      gm_log("GM测试任务")
      hud_info_module:show_hud_info_ui(ui_type, {
        [0] = "GM测试街市任务",
        [1] = "Startup"
      })
    elseif ui_type == ui_types.dispatch_awards_tip then
      if target_id <= 0 then
        EventCenter.Broadcast(EventID.LuaShowTips, "派遣奖励提示需要在第2个参数填一个真实存在的BNpcSpecialInteractionCfg配置id")
        return
      end
      local interaction_cfg = ExcelDataUtil.get_value(typeof(BNpcSpecialInteractionCfg), target_id)
      if is_null(interaction_cfg) then
        EventCenter.Broadcast(EventID.LuaShowTips, "找不到BNpcSpecialInteractionCfg id=" .. tostring(target_id) .. "，换一个id试试")
        return
      end
      gm_log("interaction cfg id=" .. tostring(target_id))
      hud_info_module:show_hud_info_ui(ui_type, target_id)
    elseif ui_type == ui_types.star_express_main_tip then
      gm_log("GM测试星订单完成")
      hud_info_module:show_hud_info_ui(ui_type, {})
    elseif ui_type == ui_types.blueprint_habitat_discover then
      if target_id <= 0 then
        EventCenter.Broadcast(EventID.LuaShowTips, "蓝图/栖息地发现提示需要在第2个参数填一个真实存在的蓝图或栖息地配置id")
        return
      end
      local is_habitat = sub_flag == 1
      if is_habitat then
        local ui_cfg = blueprint_habitat_module:get_habitat_ui_cfg(target_id)
        if is_null(ui_cfg) then
          EventCenter.Broadcast(EventID.LuaShowTips, "找不到栖息地id=" .. tostring(target_id) .. "的BHabitatUICfg，换一个id试试")
          return
        end
        gm_log("habitat id=" .. tostring(target_id))
        hud_info_module:show_hud_info_ui(ui_type, {id = target_id, is_habitat = true})
      else
        local official_cfg = new_blueprint_module:get_official_cfg(target_id)
        if is_null(official_cfg) then
          EventCenter.Broadcast(EventID.LuaShowTips, "找不到蓝图id=" .. tostring(target_id) .. "的BNewBlueprintCfg，换一个id试试")
          return
        end
        gm_log("blueprint id=" .. tostring(target_id))
        hud_info_module:show_hud_info_ui(ui_type, {
          id = target_id,
          is_habitat = false,
          icon = official_cfg.icon
        })
      end
    elseif ui_type == ui_types.lantern_riddle_active_tip then
      gm_log("活跃度 30 -> 50 / 100")
      hud_info_module:show_hud_info_ui(ui_type, {
        before_active = 30,
        after_active = 50,
        max_active = 100,
        is_correct = true,
        is_full = false
      })
    else
      EventCenter.Broadcast(EventID.LuaShowTips, "ui_type " .. tostring(ui_type) .. " 未注册在成就区(分区7)")
    end
  end
}
commands.CloseHUDAchieve = {
  name = "CloseHUDAchieve",
  cname = "关闭HUD成就区弹窗",
  desc = "按类别移除分区7的成就/提示弹窗，对应 hud_info_module:remove_hud_info_ui。" .. "会把该类别在 HUDAchieveAreaPanel._ui_queue 里排队中和正在展示的条目一起清掉。",
  param = {
    {
      index = 1,
      name = "成就类别",
      type = "uint",
      value_dropdown = "valuelist:3&络米成就(足迹)提示#7&玩家抵达提示#8&玩家离开提示#11&图鉴解锁/更新提示#18&星空街市每日任务提示#23&NPC派遣奖励领取提示#28&星订单完成提示#34&蓝图/栖息地发现提示#36&猜灯谜活跃度提示",
      default_value = "value:3"
    }
  },
  examples = "CloseHUDAchieve 3",
  keyword = "界面",
  fun = function(params)
    local ui_type = tonumber(params and params[1])
    if not ui_type then
      return
    end
    hud_info_module:remove_hud_info_ui(ui_type)
  end
}
commands.SetGalleryInteractionTokenIds = {
  name = "SetGalleryInteractionTokenIds",
  cname = "万象馆纪念品TokenId调试",
  desc = "调试用：直接设置万象馆纪念品交互数据的token_id列表（逗号分隔），is_souvenir_unavailable 恒为true",
  param = {
    {
      index = 1,
      name = "token_id列表(逗号分隔)",
      type = "string"
    }
  },
  examples = "SetGalleryInteractionTokenIds 1001,1002,1003",
  keyword = "万象馆",
  fun = function(params)
    local raw = params and params[1] or ""
    if not string.is_valid(raw) then
      EventCenter.Broadcast(EventID.LuaShowTips, "token_id 不能为空")
      return
    end
    raw = string.gsub(raw, "，", ",")
    local token_id_list = {}
    for part in string.gmatch(raw, "[^,]+") do
      local s = string.match(part, "^%s*(.-)%s*$")
      local num = tonumber(s)
      if num then
        table.insert(token_id_list, num)
      end
    end
    if #token_id_list == 0 then
      EventCenter.Broadcast(EventID.LuaShowTips, "token_id 解析失败")
      return
    end
    if is_null(player_controller_module) then
      EventCenter.Broadcast(EventID.LuaShowTips, "player_controller_module 未初始化")
      return
    end
    player_controller_module:_handle_lua_add_gallery_interaction_data(token_id_list)
    lua_event_module:send_event(lua_event_module.event_type.refresh_gallery_coin_panel)
    EventCenter.Broadcast(EventID.LuaShowTips, "已设置万象馆token_id: " .. raw)
  end
}
commands.SendLoadingTip = {
  name = "SendLoadingTip",
  cname = "发送LoadingTip",
  desc = "把指定 tip id 加入 Loading Tips 的 GM 优先队列，下次 loading 挑选时优先展示（需当前场景可显示且已解锁）",
  param = {
    {
      index = 1,
      name = "tip id",
      type = "uint"
    }
  },
  examples = "SendLoadingTip 1001",
  keyword = "界面",
  fun = function(params)
    local tip_id = tonumber(params and params[1])
    if tip_id == nil then
      EventCenter.Broadcast(EventID.LuaShowTips, "tip id 不能为空")
      return
    end
    local _, msg = loading_tips_module:gm_enqueue_tip(tip_id)
    EventCenter.Broadcast(EventID.LuaShowTips, msg)
  end
}
local _safe_area_overlay_go, _safe_area_overlay_timer
commands.ShowSafeArea = {
  name = "ShowSafeArea",
  cname = "显示SafeArea区域",
  desc = "在屏幕最顶层绘制50%半透明白色SafeArea遮罩，3秒后自动关闭",
  param = {},
  examples = "ShowSafeArea",
  keyword = "界面",
  fun = function(params)
    if not is_null(GMPro) then
      GMPro:close_self()
    end
    if _safe_area_overlay_timer then
      CsTimerManagerUtil.StopTimer(_safe_area_overlay_timer)
      _safe_area_overlay_timer = nil
    end
    if not is_null(_safe_area_overlay_go) then
      GameObject.Destroy(_safe_area_overlay_go)
      _safe_area_overlay_go = nil
    end
    local canvas_rect = UIManagerInstance and UIManagerInstance.canvas_rect
    if is_null(canvas_rect) or Screen.width <= 0 or 0 >= Screen.height then
      return
    end
    local safe = Screen.safeArea
    local go = GameObject("GM_SafeAreaOverlay")
    go.transform:SetParent(canvas_rect, false)
    go.transform:SetAsLastSibling()
    local img = go:AddComponent(typeof(Image))
    img.color = Color(1, 1, 1, 0.5)
    img.raycastTarget = false
    local rect = go:GetComponent(typeof(RectTransform))
    rect.anchorMin = Vector2(safe.xMin / Screen.width, safe.yMin / Screen.height)
    rect.anchorMax = Vector2(safe.xMax / Screen.width, safe.yMax / Screen.height)
    rect.offsetMin = Vector2.zero
    rect.offsetMax = Vector2.zero
    rect.localScale = Vector3.one
    _safe_area_overlay_go = go
    _safe_area_overlay_timer = CsTimerManagerUtil.StartTimer(3, function()
      _safe_area_overlay_timer = nil
      if not is_null(_safe_area_overlay_go) then
        GameObject.Destroy(_safe_area_overlay_go)
        _safe_area_overlay_go = nil
      end
    end)
  end
}
return GMCommand
