local descStackingSkills = [[
  # 叠加技能模式简介
  ___

  1v1，角色死亡后并不结束游戏，而是选择一名武将，获得其身上的所有技能再战
  可配置多少场后结束游戏

]]

local stackingSkillsLogic = function ()
  
  local logic = GameLogic:subclass("stackingSkillsLogic")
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

    W.SpinRow {
    _settingsKey = "roundNum",
    title = "round_num",
    from = 0,
    to = 999,
    }
  }
}

Fk:loadTranslationTable{
  ["stackingSkills"] = "叠加技能模式",
  [":stackingSkills"] = descStackingSkills,
  ["game_rule"] = "游戏规则",
  ["round_num"] = "多少场对局后结束游戏",
}

return stackingSkills