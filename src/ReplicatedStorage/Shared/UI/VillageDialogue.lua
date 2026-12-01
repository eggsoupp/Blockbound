--[[
	VillageDialogue

	What the spawn village's interactables say before their window opens. Data
	only: StarterPlayerScripts.VillageDialogue draws it. Keyed by the prompt's
	Name (SpawnHub).

	  speaker   name over the box
	  start     first node
	  nodes     [id] = { lines = { ... } (one picked at random), options }
	  option    { text, open = VillageWindows name, tab = its option,
	              to = node id } ; neither open nor to: closes
]]

local VillageDialogue = {}

local LEAVE = { text = "Never mind" }

VillageDialogue.Prompts = {
	StarfallShop = {
		speaker = "Starfall Merchant",
		start = "greet",
		nodes = {
			greet = {
				lines = {
					"You want something? It'll cost ya...",
					"Ah, a customer. Finest wares under any sky. Not cheap, mind.",
					"Psst. Looking for something special? It'll cost ya...",
				},
				options = {
					{ text = "Buy wishes", open = "WishShop" },
					{ text = "What do you sell?", to = "about" },
					LEAVE,
				},
			},
			about = {
				lines = {
					"Wish Stars, friend - for coin. Take them to the shrine and make your wish there. Each one costs a little more than the last, mind.",
				},
				options = {
					{ text = "Buy wishes", open = "WishShop" },
					LEAVE,
				},
			},
		},
	},

	StarfallWish = {
		speaker = "Starfall Shrine",
		start = "greet",
		nodes = {
			greet = {
				lines = {
					"The fallen star hums softly. It seems to be waiting for a wish.",
					"Starlight pools on the dais. Something here listens.",
				},
				options = {
					{ text = "Make a wish", open = "Wish" },
					{ text = "What is this?", to = "about" },
					{ text = "Leave", },
				},
			},
			about = {
				lines = {
					"Spend Wish Stars here and the star grants a random aspect. Every wish has the same odds; the rarest aspects are rare indeed.",
				},
				options = {
					{ text = "Make a wish", open = "Wish" },
					{ text = "Leave" },
				},
			},
		},
	},

	VillageNotices = {
		speaker = "Notice Board",
		start = "greet",
		nodes = {
			greet = {
				lines = {
					"Notes are pinned all over the board, flapping in the breeze.",
					"Fresh ink on the board. Someone's been busy.",
				},
				options = {
					{ text = "Read updates", open = "Notices", tab = "Updates" },
					{ text = "Patch notes", open = "Notices", tab = "PatchNotes" },
					{ text = "What's coming", open = "Notices", tab = "Upcoming" },
					{ text = "Leave" },
				},
			},
		},
	},

	VillageShopkeeper = {
		speaker = "Shopkeeper",
		start = "greet",
		nodes = {
			greet = {
				lines = {
					"Got something to sell? I'll take almost anything... for the right price.",
					"Welcome, welcome! Buying, selling - what'll it be?",
					"Back from the wilds? Let's see what you dragged in.",
				},
				options = {
					{ text = "Sell items", open = "Shopkeeper", tab = "Sell" },
					{ text = "Buy supplies", open = "Shopkeeper", tab = "Buy" },
					{ text = "How does this work?", to = "about" },
					LEAVE,
				},
			},
			about = {
				lines = {
					"Show me what you've got and I'll name my price before any coin changes hands. Dirt and sticks? Worthless. Ore, gear, monster bits? Now we're talking.",
				},
				options = {
					{ text = "Sell items", open = "Shopkeeper", tab = "Sell" },
					{ text = "Buy supplies", open = "Shopkeeper", tab = "Buy" },
					LEAVE,
				},
			},
		},
	},
}

return VillageDialogue
