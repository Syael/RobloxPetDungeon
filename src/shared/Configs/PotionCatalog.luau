--!strict
-- PotionCatalog: ramuan Alchemy Shop. Buff aktif disimpan di Profile.Buffs sebagai waktu berakhir.
-- Id ramuan tersimpan di data pemain, jadi jangan diubah. Harga dan durasi masih nilai sementara.

export type Potion = {
	Id: string,
	Order: number, -- urutan di panel
	DisplayName: string,
	Description: string,
	CostCoins: number,
	DurationSec: number,
	MaxStackSec: number, -- pembelian ditolak jika sisa waktunya akan melewati ini
}

local SWIFT_SPEED_BONUS = 0.2

local POTIONS: { Potion } = {
	{
		Id = "GrowthTonic",
		Order = 1,
		DisplayName = "Growth Tonic",
		-- Angka 1.15 berasal dari SeedCatalog.GetEffectiveDuration.
		Description = "Seeds you plant while it lasts grow 1.15x faster (except Astral Crown).",
		CostCoins = 120,
		DurationSec = 30 * 60,
		MaxStackSec = 2 * 60 * 60,
	},
	{
		Id = "SwiftBrew",
		Order = 2,
		DisplayName = "Swift Brew",
		Description = `+{math.round(SWIFT_SPEED_BONUS * 100)}% walk speed.`,
		CostCoins = 60,
		DurationSec = 10 * 60,
		MaxStackSec = 60 * 60,
	},
}

local byId: { [string]: Potion } = {}
for _, potion in POTIONS do
	byId[potion.Id] = potion
	table.freeze(potion)
end
table.freeze(POTIONS)

local PotionCatalog = {
	NpcName = "NPC_Alchemist_Vespera", -- nama Model di Workspace.NPCs; pemain harus berada di dekatnya
	Potions = POTIONS,
	SwiftSpeedBonus = SWIFT_SPEED_BONUS,
	SpeedAttribute = "PotionSpeedBonus", -- atribut Player yang diisi AlchemyService dan dibaca RoyalKeeperService
}

function PotionCatalog.Get(potionId: string): Potion?
	return byId[potionId]
end

-- Sisa waktu buff dalam detik. now: os.time() di server, workspace:GetServerTimeNow() di client.
function PotionCatalog.GetRemaining(buffs: { [string]: number }, potionId: string, now: number): number
	return math.max(0, (buffs[potionId] or 0) - now)
end

return table.freeze(PotionCatalog)
