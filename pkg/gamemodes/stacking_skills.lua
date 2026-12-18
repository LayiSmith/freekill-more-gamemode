local descStackingSkills = [[
  # 叠加技能模式简介
  ___

  1v1，角色死亡后并不结束游戏，而是选择一名武将，获得其身上的所有技能再战
  可在模式设置中配置：结束对局所需场数，每次叠加选择武将数目，每次叠加武将数量

]]

local stackingSkillsLogic = function ()
  local logic = GameLogic:subclass("stackingSkillsLogic")

  -- 重写选将方法
  function logic:chooseGenerals()
    local room = self.room

    local lord = room:getLord() --[[@as ServerPlayer]]
    room:setCurrent(lord)

    local req = Request:new(room.players, "AskForGeneral")
    req.timeout = room:getSettings("generalTimeout") or 15

    for _, p in ipairs(room.players) do
      local candidatesPool = room:getNGenerals(room:getSettings("generalNum") or 5)
      req:setData(p, { candidatesPool, 1})
      req:setDefaultReply(p, { candidatesPool[1] })
    end

    req:ask()

    -- 设置武将
    for _, p in ipairs(room.players) do
      local chosen = req:getResult(p)[1]
      room:setPlayerGeneral(p, chosen, true, true)
    end

  end
  
  return logic
end

local stackingSkills = fk.CreateGameMode{
  name = "stackingSkills",
  minPlayer = 2,
  maxPlayer = 2,
  rule = "#stacking_skills&",
  logic = stackingSkillsLogic,  -- 游戏模式主逻辑
  surrender_func = function(self, playedTime)
    -- 投降条件
    return { { text = "time limitation: 2 min", passed = playedTime >= 120 } }
  end,
}

local W = require "ui_emu.preferences"

stackingSkills.ui_settings = {
  W.PreferenceGroup {
    title = "game_rule",

    -- 设置多少场后结束游戏
    W.SpinRow {
    _settingsKey = "roundNum",
    title = "round_num",
    from = 1,
    to = 999
    },

    -- 设置每次叠加的选将数目
    W.SpinRow {
      _settingsKey = "generalDisplayNum",
      title = "general_display_num",
      from = 1,
      to = 50
    },

    -- 设置每次叠加多少个武将
    W.SpinRow {
      _settingsKey = "generalDrawNum",
      title = "general_draw_num",
      from = 1,
      to = 50
    }
  }
}

Fk:loadTranslationTable{
  ["stackingSkills"] = "叠加技能模式",
  [":stackingSkills"] = descStackingSkills,
  ["game_rule"] = "游戏规则",
  ["round_num"] = "多少场对局后结束游戏",
  ["general_display_num"] = "每次叠加的选将数目",
  ["general_draw_num"] = "每次叠加多少张武将，不要超过选将数目"

}

return stackingSkills
