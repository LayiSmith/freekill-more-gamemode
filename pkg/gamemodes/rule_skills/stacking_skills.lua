local rule = fk.CreateSkill {
  name = "#stacking_skills&",
  global = true,
  event = fk.GameOverJudge,
}

-- 重置状态方法
local resetStatus = function(player)
  local room = player.room
  local generalData = Fk.generals[player.general]

  -- 令所有角色取消休整
  room:setPlayerRest(player, 0)

  -- 弃置所有牌
  player:throwAllCards()

  -- 死人复活
  if player.dead then
    room:revivePlayer(player, false)
  end

  -- 重置体力上限
  room:setPlayerProperty(player, "maxHp", generalData.maxHp)

  -- 重置体力
  room:setPlayerProperty(player, "hp", generalData.hp)

  -- 重置护甲
  room:setPlayerProperty(player, "shield", generalData.shield or 0)

  -- 恢复区域
  room:resumePlayerArea(player, player.equipSlots)

  -- 解除横置
  room:setPlayerProperty(player, "chained", false)

  -- 不放心，再弃一遍
  player:throwAllCards()
end

-- 监听游戏准备时，为每名玩家添加一个Tag，表示其拥有的所有武将
rule:addEffect(fk.GamePrepared, {
  can_refresh = function (self, event, target, player, data)
    return true
  end,
  on_refresh = function (self, event, target, player, data)
    local room = player.room

    -- 初始化tag
    for _, p in ipairs(room.players) do
      p.tag["generals"] = {}
    end

    -- 为每名角色选将时获得的武将加入tag
    for _, p in ipairs(room.players) do
      -- 这是一个列表
      table.insert(p.tag["generals"], p.general)
    end
  end
})

-- 监听游戏开始时，如果没有tag，就创建tag，否则tag++
rule:addEffect(fk.GameStart, {
  can_refresh = function (self, event, target, player, data)
    return target == player
  end,
  on_refresh = function (self, event, target, player, data)
    local room = player.room
    if room:getTag("roundNum") == nil then
      room:setTag("roundNum", 1)
    else
      player.room:setTag("roundNum", player.room:getTag("roundNum") +1)
    end
  end
})



--阵亡添加武将
rule:addEffect(fk.GameOverJudge, {
  can_refresh = function(self, event, target, player, data)
    local room = player.room

    if target == player then
      -- 是否有休整
      if player.rest < 1 then
        -- 判断是否达到指定场次数
        if room:getTag("roundNum") < room:getSettings("roundNum") then
          return true
        end
      end
    end

    return false
  end,
  on_refresh = function(self, event, target, player, data)
    local room = Fk:currentRoom()
    room:setTag("SkipGameRule", true)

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

      -- 发送一个选将页面，将选择的武将添加到player.tag["generals"]上

      local req = Request:new(room.players, "AskForGeneral")
      req.timeout = room:getSettings("generalTimeout") or 15

      for _, p in ipairs(room.players) do
        local candidatesPool = room:getNGenerals(5)
        req:setData(p, { candidatesPool, 1})
        req:setDefaultReply(p, { candidatesPool[1] })
      end

      req:ask()

      for _, p in ipairs(room.players) do
        local chosen = req:getResult(p)[1]
        -- 将获得的武将名添加到tag中，如果你忘了，去看看上面监听游戏准备时那块吧
        table.insert(p.tag["generals"], chosen)
      end


      -- 再获得技能
      for _, p in ipairs(room.players) do
        local skills = {}
        for _, g in ipairs(p.tag["generals"]) do
            for _, skillName in ipairs(Fk.generals[g]:getSkillNameList()) do
              table.insert(skills, skillName)
            end
        end
        local skill_str = table.concat(skills, "|")
        room:handleAddLoseSkills(p, skill_str, nil, false)
      end

      -- 重新随机座次
      local players = table.simpleClone(room.players)
      room:shuffleTable(players)
      room:arrangeSeats(players)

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
      round_event:shutdown() -- 这行代码之后不执行
    -- end)
  end
})

return rule