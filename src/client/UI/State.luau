--!strict
-- State: salinan profil terakhir dari server. Hanya untuk ditampilkan; server tetap penentu semua hasil.

export type Pet = {
	Id: string,
	SpeciesId: string,
	TierId: string,
	MutationId: string?,
	SizeId: string?,
	Untradable: boolean?,
	MarketHoldUntil: number?,
}

export type Plot = {
	SeedId: string?,
	PlantedAt: number?,
	ReadyAt: number?,
	RitualSteps: number?,
	ChronoUses: number?,
	WateredUntil: number?,
}

-- Bagian Profile di ProfileStore yang dipakai UI.
export type Profile = {
	Coins: number,
	Essence: number,
	Shards: number,
	Pets: { [string]: Pet },
	Seeds: { [string]: number }, -- bibit gratis dari quest dan login
	Quests: { [string]: { Progress: number, ClaimedDay: number? } },
	Login: { Step: number, LastClaimDay: number },
	Buffs: { [string]: number }, -- waktu server saat ramuan berakhir
	PartyIds: { string }, -- kosong = tim dungeon dipilih otomatis
	Codex: { [string]: number },
	GachaPity: number,
	UnlockedPlots: number,
	Plots: { Plot },
	WeeklyEssenceEarned: number,
	WeeklyMythicsReceived: number,
	WeeklyResetAt: number,
	DailyCoinsEarned: number,
	DailyShardsEarned: number,
	DailyCoinDay: number,
	HeldPurchases: { { Coins: number?, Shards: number? } }, -- paket dibayar yang menunggu diserahkan
	WeeklyCoinPacksBought: number,
	WeeklyShardPacksBought: number,
	WeeklySeedsBought: { [string]: number },
	ClaimedMilestoneFloors: { number },
	CurrentFloor: number,
	HighestFloor: number,
	InDungeon: boolean,
	HomeTier: number, -- tier dari Coins saja; lihat HomeCatalog.GetOwnedTier
	HomeStyle: number,
	ShowTitle: boolean,
	AutoReplant: boolean,
}

local profile: Profile? = nil
local callbacks: { (profile: Profile) -> () } = {}
local scheduled = false

local State = {}

function State.Get(): Profile?
	return profile
end

-- Satu aksi server bisa mengirim beberapa pembaruan; callback cukup dipanggil sekali untuk semuanya.
function State.Set(new: Profile)
	profile = new
	if scheduled then
		return
	end
	scheduled = true
	task.defer(function()
		scheduled = false
		for _, callback in callbacks do
			task.spawn(callback, profile :: Profile)
		end
	end)
end

function State.OnChanged(callback: (profile: Profile) -> ())
	table.insert(callbacks, callback)
end

return table.freeze(State)
