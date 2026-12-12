local rule = fk.CreateSkill {
  name = "#stacking_skills&",
  global = true,
  event = fk.GameOverJudge,
}


--阵亡添加武将
rule:addEffect(fk.GameOverJudge, {
  can_refresh = function(self, event, target, player, data)
    -- 判断是否达到指定场次数
    if player.room:getTag("roundNum") == nil then
      player.room:setTag("roundNum", 1)
    end
    -- print(type(player.room:getSettings("roundNum")))
    return target == player and player.rest <= 0 and player.room:getTag("roundNum") < player.room:getSettings("roundNum")
  end,
  on_refresh = function(self, event, target, player, data)
    local room = Fk:currentRoom()
    room:setTag("SkipGameRule", true)

    player.room:setTag("roundNum", player.room:getTag("roundNum") +1)

    local current = room.logic:getCurrentEvent()
    local last_event = current:findParent(GameEvent.Turn, true) or current

    last_event:addCleaner(function()
      -- 重置所有玩家的状态
      for _, p in ipairs(room.players) do
        local generalData = Fk.generals[p.general]

        -- 令所有角色取消休整
        room:setPlayerRest(p, 0)

        -- 弃置所有牌
        p:throwAllCards()

        -- 死的人复活
        if p.dead then
          room:revivePlayer(p, false)
        end

        -- 重置体力上限
        room:setPlayerProperty(p, "maxHp", generalData.maxHp)

        -- 重置体力
        room:setPlayerProperty(p, "hp", generalData.hp)

        -- 重置护甲
        room:setPlayerProperty(p, "shield", generalData.shield or 0)

        -- 恢复区域
        room:resumePlayerArea(p, p.equipSlots)

        -- 解除横置
        room:setPlayerProperty(p, "chained", false)

        -- 不放心，再弃一遍
        p:throwAllCards()
      end

      -- 发送一个选将页面，将武将技能添加到角色身上

      local req = Request:new(room.players, "AskForGeneral")
      req.timeout = room:getSettings("generalTimeout") or 15

      for _, p in ipairs(room.players) do
        local candidates_pool = room:getNGenerals(5)
        req:setData(p, { candidates_pool, 1})
        req:setDefaultReply(p, { candidates_pool[1] })
      end

      req:ask()

      for _, p in ipairs(room.players) do
        local chosen = req:getResult(p)[1]
        local general_data = Fk.generals[chosen]

        if general_data then
          local skill_list = general_data:getSkillNameList()
    
          if skill_list and #skill_list > 0 then
            local skill_str = table.concat(skill_list, "|")
            room:handleAddLoseSkills(p, skill_str, nil, false)
          end
        end
      end
      -- 令每名角色失去再获得技能
      for _, p in ipairs(room.players) do
        local skills = p:getSkillNameList()
        local skill_str = "-" .. (table.concat(skills, "|-"))
        room:handleAddLoseSkills(p, skill_str, nil, false)
        skill_str = table.concat(skills, "|")
        room:handleAddLoseSkills(p, skill_str, nil, false)
      end

      -- 触发游戏开始时
      local target = room.players[1]
      room.logic:trigger(fk.GameStart, target, nil)
      -- 重新随机座次
      local players = table.simpleClone(room.players)
      room:shuffleTable(players)
      room:arrangeSeats(players)

      -- 摸初始手牌
      local draw_initial_data = DrawInitialData:new({
        who = room.players,
      })
      GameEvent.DrawInitial:create(draw_initial_data):exec()

      -- 结束当前轮
      local current_event = room.logic:getCurrentEvent()
      -- 向上查找最近的轮次事件
      local round_event = current_event:findParent(GameEvent.Round, true)
      if round_event then
        round_event:shutdown()
      end
    end)
    -- 结束当前回合
    room:endTurn()
  end
})

return rule