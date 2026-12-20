local rule = fk.CreateSkill {
  name = "#stacking_skills&",
  global = true,
  event = fk.GameOverJudge,
}


-- 重置状态方法
local resetStatus = function(player)
  local room = player.room
  local generalData = Fk.generals[player.general]

  -- 取消休整
  room:setPlayerRest(player, 0)

  -- 弃置所有牌
  player:throwAllCards()

  -- 死人复活
  if player.dead then
    room:revivePlayer(player, false)
  end

  -- 重置体力上限，体力和护甲
  room:setPlayerProperty(player, "maxHp", generalData.maxHp)
  room:setPlayerProperty(player, "hp", generalData.hp)
  room:setPlayerProperty(player, "shield", generalData.shield or 0)

  -- 恢复区域
  room:resumePlayerArea(player, player.equipSlots)
  room:resumePlayerArea(player, player.JudgeSlot)

  -- 复原武将牌
  room:setPlayerProperty(player, "chained", false)
  room:setPlayerProperty(player, "faceup", true)

  -- 不放心，再弃一遍所有牌
  player:throwAllCards()
end


-- 令player获得其.tag["generals"]里的技能，并重置武将和技能
local addSkill = function (player)
  local room = player.room
  local skillNameList = {}
  -- 清除副将
  if player.deputyGeneral then
    room:setPlayerProperty(player, "deputyGeneral", "")
  end
  -- 获得技能
  for _, g in ipairs(player.tag["generals"]) do
    for _, skillName in ipairs(Fk.generals[g]:getSkillNameList()) do
      table.insert(skillNameList, skillName)
      player:clearSkillHistory(skillName, Player.HistoryGame)
      room:validateSkill(player, skillName, false, false)
    end
  end
  local skill_str = table.concat(skillNameList, "|")
  room:handleAddLoseSkills(player, skill_str, nil, false)
end


-- 设置上方横幅
local setShowPlayerGeneralList = function (room)
  for _, p in ipairs(room.players) do
    room:setBanner(string.format(Fk:translate("@&player_generals"), p.seat), p.tag["generals"])
    end
end


-- 监听游戏准备时，为每名玩家添加一个Tag，表示其拥有的所有武将
rule:addEffect(fk.GamePrepared, {
  can_refresh = function (self, event, target, player, data)
    return true
  end,
  on_refresh = function (self, event, target, player, data)
    local room = player.room or Fk:currentRoom()

    -- 初始化武将列表
    for _, p in ipairs(room.players) do
      p.tag["generals"] = {}
    end

    -- 为每名角色选将时获得的武将加入tag
    for _, p in ipairs(room.players) do
      -- 这是一个列表
      table.insert(p.tag["generals"], p.general)
    end

    -- 初始化游戏轮数值
    room:setTag("roundNum", 0)
  end
})


-- 监听游戏开始时
rule:addEffect(fk.GameStart, {
  can_refresh = function (self, event, target, player, data)
    return target == player
  end,
  on_refresh = function (self, event, target, player, data)
    local room = player.room
    -- roundNum++
    room:setTag("roundNum", room:getTag("roundNum") +1)
    setShowPlayerGeneralList(room)
  end
})


--阵亡添加武将
rule:addEffect(fk.GameOverJudge, {
  can_refresh = function(self, event, target, player, data)
    local room = player.room

    if target == player then
      -- 判断是否达到指定场次数
      if room:getTag("roundNum") < room:getSettings("roundNum") then
        return true
      end
    end
    return false
  end,

  on_refresh = function(self, event, target, player, data)
    local room = Fk:currentRoom()
    room:setTag("SkipGameRule", true)
    -- 判断休整
    if player.rest > 0 then return end

    local current = room.logic:getCurrentEvent()
    local last_event = current:findParent(GameEvent.Turn, true) or current

    -- last_event:addCleaner(function()
      -- 令每名角色失去技能，重置角色，选择技能并加到tag中，再根据tag获得技能

      for _, p in ipairs(room.players) do
        local skills = p:getSkillNameList()
        local skill_str = "-" .. (table.concat(skills, "|-"))
        room:handleAddLoseSkills(p, skill_str, nil, false)
      end

      -- 重置所有玩家的状态
      for _, p in ipairs(room.players) do
        resetStatus(p)
      end

      -- 重置mark
      for _, p in ipairs(room.players) do
        p.mark = {}
      end
      for _, d in ipairs(Fk.cards) do
        d.mark = {}
      end
      for _, p in ipairs(room.players) do
        room:broadcastProperty(p, "mark")
      end

      -- 重新随机座次
      local players = table.simpleClone(room.players)
      room:shuffleTable(players)
      room:arrangeSeats(players)
      
      setShowPlayerGeneralList(room)

      -- 发送一个选将页面，将选择的武将添加到player.tag["generals"]上

      local req = Request:new(room.players, "AskForGeneral")
      req.timeout = room:getSettings("generalTimeout") or 30

      -- 发送一条提示，告诉玩家是几号位
      for _, p in ipairs(room.players) do
        local template = Fk:translate("#my_seat_prompt")
        local msg = string.format(template, p.seat)
        p:doNotify("ShowToast", msg)
      end
      for _, p in ipairs(room.players) do
        local candidatesPool = room:getNGenerals(room:getSettings("generalDisplayNum"))
        req:setData(p, { candidatesPool, room:getSettings("generalDrawNum")})
        -- 设置选择超时
        local timeoutToChoose = {}
        for i = 1, room:getSettings("generalDrawNum"), 1 do
          table.insert(timeoutToChoose, candidatesPool[i])
        end
        req:setDefaultReply(p, timeoutToChoose)
      end

      req:ask()

      -- 将获得的武将名添加到其.tag["generals"]中
      for _, p in ipairs(room.players) do
        for _, chosen in ipairs(req:getResult(p)) do
          table.insert(p.tag["generals"], chosen)
        end
      end

      -- 再获得技能
      for _, p in ipairs(room.players) do
        addSkill(p)
      end

      for _, p in ipairs(room.players) do
        room:broadcastProperty(p, "role")
        room:broadcastProperty(p, "general")
        room:broadcastProperty(p, "kingdom")
      end

      -- 摸初始手牌
      local draw_initial_data = DrawInitialData:new({
        who = room.players,
      })
      GameEvent.DrawInitial:create(draw_initial_data):exec()

      -- 触发游戏开始时
      local target = room.players[1]
      room.logic:trigger(fk.GameStart, target, nil)

      room:setTag("SkipGameRule", false)

      -- 结束当前轮

      local current_event = room.logic:getCurrentEvent()
      -- 向上查找最近的轮次事件
      local round_event = current_event:findParent(GameEvent.Round, true)
      round_event:shutdown()
    -- end)
  end
})

Fk:loadTranslationTable {
  ["#my_seat_prompt"] = "你是 %d 号位，请准备",
  ["@&player_generals"] = "@&  %d 号位武将牌:",
  ["@you_are_seat"] = "@你是 %d 号位"
}

return rule