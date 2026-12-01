-- Blades.luau — Shadow Blade blade data.
-- Plain data module: no Roblox services, no Studio dependency.
-- Loads cleanly under Lune: `local Blades = require("./Blades")`.
-- Color values are 0-255 RGB triples (convert to Color3 in Studio).

local Blades = {}

Blades.RARITIES = { "Common", "Rare", "Epic", "Legendary", "Mythic" }

-- Rarity damage multipliers. Higher tiers add glow and bigger numbers.
Blades.RARITY_MULTIPLIER = {
	Common = 1.0,
	Rare = 1.5,
	Epic = 2.25,
	Legendary = 3.5,
	Mythic = 5.5,
}

-- id, display name, element, base damage (at level 1, Common),
-- attack speed (attacks per second), special move, blade + glow colors.
Blades.ALL = {
	{
		Id = "stormfang_katana",
		Name = "Stormfang Katana",
		Element = "Lightning",
		BaseDamage = 5,
		AttackSpeed = 1.6,
		Special = "Stormfang Arc",
		Color = { 255, 214, 64 },
		Glow = { 255, 240, 150 },
	},
	{
		Id = "embermaw_greatsword",
		Name = "Embermaw Greatsword",
		Element = "Fire",
		BaseDamage = 9,
		AttackSpeed = 0.9,
		Special = "Embermaw Eruption",
		Color = { 255, 94, 42 },
		Glow = { 255, 160, 60 },
	},
	{
		Id = "nightfang_daggers",
		Name = "Nightfang Daggers",
		Element = "Shadow",
		BaseDamage = 4,
		AttackSpeed = 2.2,
		Special = "Nightfang Ambush",
		Color = { 148, 92, 255 },
		Glow = { 190, 140, 255 },
	},
	{
		Id = "soulreaper_scythe",
		Name = "Soulreaper Scythe",
		Element = "Soul",
		BaseDamage = 8,
		AttackSpeed = 1.1,
		Special = "Soulreaper Harvest",
		Color = { 64, 224, 208 },
		Glow = { 140, 255, 240 },
	},
	{
		Id = "zephyr_spear",
		Name = "Zephyr Spear",
		Element = "Wind",
		BaseDamage = 6,
		AttackSpeed = 1.4,
		Special = "Zephyr Cyclone",
		Color = { 140, 230, 120 },
		Glow = { 200, 255, 180 },
	},
	{
		Id = "terra_breaker_axe",
		Name = "Terra Breaker Axe",
		Element = "Earth",
		BaseDamage = 10,
		AttackSpeed = 0.8,
		Special = "Terra Breaker Quake",
		Color = { 180, 120, 60 },
		Glow = { 220, 170, 90 },
	},
	{
		Id = "dawnbringer_longsword",
		Name = "Dawnbringer Longsword",
		Element = "Holy",
		BaseDamage = 7,
		AttackSpeed = 1.3,
		Special = "Dawnbringer Judgement",
		Color = { 255, 240, 180 },
		Glow = { 255, 255, 220 },
	},
	{
		Id = "frostbite_rapier",
		Name = "Frostbite Rapier",
		Element = "Ice",
		BaseDamage = 5,
		AttackSpeed = 1.9,
		Special = "Frostbite Shatter",
		Color = { 120, 200, 255 },
		Glow = { 180, 230, 255 },
	},
	{
		Id = "thunderfall_hammer",
		Name = "Thunderfall Hammer",
		Element = "Thunder",
		BaseDamage = 11,
		AttackSpeed = 0.7,
		Special = "Thunderfall Crash",
		Color = { 255, 200, 40 },
		Glow = { 255, 230, 120 },
	},
	{
		Id = "tempest_twin_blades",
		Name = "Tempest Twin Blades",
		Element = "Storm",
		BaseDamage = 6,
		AttackSpeed = 1.8,
		Special = "Tempest Crosswind",
		Color = { 90, 160, 255 },
		Glow = { 150, 200, 255 },
	},
	{
		Id = "voidrend_chain_blade",
		Name = "Voidrend Chain Blade",
		Element = "Void",
		BaseDamage = 8,
		AttackSpeed = 1.2,
		Special = "Voidrend Pull",
		Color = { 120, 40, 180 },
		Glow = { 170, 90, 230 },
	},
	{
		Id = "venomspike_halberd",
		Name = "Venomspike Halberd",
		Element = "Poison",
		BaseDamage = 7,
		AttackSpeed = 1.2,
		Special = "Venomspike Plague",
		Color = { 110, 200, 60 },
		Glow = { 160, 240, 110 },
	},
}

-- The starting blade: rusted, weak, replaced by the first real drop.
Blades.RUSTED_BLADE = {
	Id = "rusted_blade",
	Name = "Rusted Blade",
	Element = "None",
	BaseDamage = 5,
	AttackSpeed = 1.0,
	Special = "Rusted Swing",
	Color = { 130, 120, 105 },
	Glow = { 160, 150, 135 },
}

function Blades.getById(id: string)
	for _, blade in ipairs(Blades.ALL) do
		if blade.Id == id then
			return blade
		end
	end
	if id == Blades.RUSTED_BLADE.Id then
		return Blades.RUSTED_BLADE
	end
	return nil
end

-- Damage for a blade at a given level and rarity.
-- Level 1 Common starts at the blade's BaseDamage (5 for the katana);
-- scaling compounds so numbers reach thousands, then millions.
function Blades.damageAtLevel(blade, level: number, rarity: string): number
	local rarityMult = Blades.RARITY_MULTIPLIER[rarity] or 1.0
	local levelMult = 1 + (level - 1) * 0.35 + (level - 1) * (level - 1) * 0.012
	return math.floor(blade.BaseDamage * rarityMult * levelMult + 0.5)
end

return Blades
