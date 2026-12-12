local extension = Package:new("more-gamemode", Package.SpecialPack)


extension:loadSkillSkelsByPath("./packages/more-gamemode/pkg/gamemodes/rule_skills")
extension:addGameMode(require "packages.more-gamemode.pkg.gamemodes.stacking_skills")

Fk:loadTranslationTable{ ["more-gamemode"] = "更多游戏模式" }

return {
  extension
}