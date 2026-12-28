--!strict
-- Looks up hybrid recipes. Parent order never matters.

local GameConfig = require(script.Parent.Parent.GameConfig)

export type Recipe = { a: string, b: string, child: string, clue: string }

local BreedingRules = {}

function BreedingRules.find(first: string, second: string): Recipe?
	for _, recipe in GameConfig.Breeding.recipes do
		if (recipe.a == first and recipe.b == second) or (recipe.a == second and recipe.b == first) then
			return recipe
		end
	end
	return nil
end

function BreedingRules.recipeFor(child: string): Recipe?
	for _, recipe in GameConfig.Breeding.recipes do
		if recipe.child == child then
			return recipe
		end
	end
	return nil
end

return BreedingRules
