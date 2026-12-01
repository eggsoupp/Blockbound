--[[
	WishConfig

	The Starfall banner: what a wish costs, the odds, and where Wish Stars come
	from. Shared, because the banner window shows the rates and the server
	rolls from the same numbers.

	THE ODDS

	Each wish is one ASPECT (Shared.Abilities.AspectConfig), chosen in two
	steps: a rarity, then an aspect of that rarity, evenly. Duplicates are
	allowed - a second Ember goes to aspect storage like any other, even past
	the bought extra slots, so a wish is never lost.

	  Legendary  1.5%
	  Epic       7%
	  Rare       25%
	  Uncommon   the rest (66.5%)

	There are no Common aspects (since 2026-12-01). Aspects with no abilities
	yet (AspectConfig.rollable) never come out; a tier left with none passes
	its share to the next tier down, or up when nothing is below.

	There is no pity: every wish has the same odds, one wish at a time.

	PRODUCTS

	Wish Stars can be bought with Robux as two Developer Products. Create them
	on the Creator Dashboard (Monetization > Developer Products) and paste the
	ids below; 0 keeps a product off sale and hides its button.
]]

local WishConfig = {}

WishConfig.BannerName = "Starfall Wish"
WishConfig.CurrencyName = "Wish Stars"

-- Wish Stars per wish.
WishConfig.Cost = 1

-- One wish at a time: the banner has a single Wish button.
WishConfig.Batches = { 1 }

WishConfig.Rates = {
	Legendary = 0.015,
	Epic = 0.07,
	Rare = 0.25,
	-- Uncommon, the last tier, takes whatever is left.
}

-- Highest first: the order the summary and the meteor's colour are chosen in.
-- The last tier takes the share the rates above leave.
WishConfig.Tiers = { "Legendary", "Epic", "Rare", "Uncommon" }

-- A tier's chance, the last tier's being the rest.
function WishConfig.rate(tier: string): number
	local rate = WishConfig.Rates[tier]
	if rate then
		return rate
	end
	local rest = 1
	for _, other in ipairs(WishConfig.Tiers) do
		rest -= WishConfig.Rates[other] or 0
	end
	return math.max(0, rest)
end

-- Stars on a reveal card, by rarity.
WishConfig.Stars = { Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5 }

-- Aspects that never come out of the banner (a name from AspectConfig).
WishConfig.Excluded = {}

-- Robux products: Wish Stars each one grants. Ids from the Creator Dashboard.
WishConfig.Products = {
	{ id = 0, stars = 1, label = "1" },
	{ id = 0, stars = 10, label = "10" },
}

--[[
	Wish Stars for coins, from the Starfall Merchant (his "Buy wishes", the
	banner's coin buttons). Each star bought costs more than the last:
	Base for the first, Step more for each one after, never more than Cap.

	The cap is where a player who has cleared most of the game sits: by then
	they sell boss drops and legendary gear (150-170 coins apiece at the
	Shopkeeper) and mythril by the stack, so 2,000 a wish is a real but
	reachable sink. It is reached after (Cap - Base) / Step = 95 stars.
]]
WishConfig.CoinPrice = { Base = 100, Step = 20, Cap = 2000 }

-- What the next `count` stars cost a player who has bought `bought` so far.
function WishConfig.coinCost(bought: number, count: number): number
	local price = WishConfig.CoinPrice
	local total = 0
	for i = 0, count - 1 do
		total += math.min(price.Cap, price.Base + price.Step * (bought + i))
	end
	return total
end

-- Where Wish Stars come from.
WishConfig.Earn = {
	Welcome = 10, -- once, the first time a player's save loads with this feature
	Daily = 3, -- the first session of each UTC day
	Quest = 2, -- each quest completed
	Boss = 5, -- the killing blow on a boss
	EnemyChance = 0.01, -- any other kill: this chance of one star
}

return WishConfig
