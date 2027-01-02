--!strict
-- QuestCatalog: daftar quest Toma (mingguan dan sekali klaim) dan Lumi (harian), serta aturan statusnya. Progres disimpan di Profile.Quests dan hanya diubah server.
-- Id quest tersimpan di data pemain, jadi jangan diubah. Angka hadiah dan target masih nilai sementara.

export type QuestEvent = "Plant" | "Harvest" | "FloorCleared"

export type Quest = {
	Id: string,
	NpcName: string, -- pemberi quest; pemain harus berada di dekatnya
	Order: number, -- urutan di panel NPC-nya, mulai dari 1
	DisplayName: string,
	Description: string,
	Event: QuestEvent?, -- dilaporkan server lewat ProfileStore; nil untuk TurnInTier
	TurnInTier: string?, -- quest langsung selesai dengan menyerahkan Goal pet tier ini, tanpa diambil dulu
	IsWeekly: boolean?, -- statusnya dihapus saat siklus mingguan profil (WeeklyResetAt) berganti
	Goal: number,
	IsDaily: boolean, -- true = bisa diambil lagi pada hari UTC berikutnya setelah diklaim
	Coins: number, -- ikut dihitung dalam batas Coins harian hanya jika IsDaily
	Seeds: { [string]: number }, -- kunci: Id di SeedCatalog
}

export type QuestState = {
	Progress: number,
	ClaimedDay: number?, -- nomor hari UTC saat hadiah diklaim; nil = belum diklaim
}

export type QuestStatus = "Available" | "Active" | "Complete" | "Claimed"

-- Nama Model di Workspace.NPCs.
local NPCS = table.freeze({
	Toma = "NPC_QuestMaster_Toma",
	Lumi = "NPC_Guide_Lumi",
})

local QUESTS: { Quest } = {
	{
		Id = "WeeklyMythicTribute",
		NpcName = NPCS.Toma,
		Order = 1,
		DisplayName = "Mythic Tribute",
		Description = "Hand in 3 Mythic pets.",
		TurnInTier = "Mythic",
		IsWeekly = true,
		Goal = 3,
		IsDaily = false,
		Coins = 0,
		Seeds = { AncientSeed = 1 },
	},
	{
		Id = "FirstHarvest",
		NpcName = NPCS.Toma,
		Order = 2,
		DisplayName = "First Sprout",
		Description = "Harvest a pet from your garden.",
		Event = "Harvest",
		Goal = 1,
		IsDaily = false,
		Coins = 100,
		Seeds = { CommonSeed = 1 },
	},
	{
		Id = "PlantMany",
		NpcName = NPCS.Toma,
		Order = 3,
		DisplayName = "Green Thumb",
		Description = "Plant 15 seeds.",
		Event = "Plant",
		Goal = 15,
		IsDaily = false,
		Coins = 150,
		Seeds = { CommonSeed = 1 },
	},
	{
		Id = "HarvestMany",
		NpcName = NPCS.Toma,
		Order = 4,
		DisplayName = "Growing Family",
		Description = "Harvest 10 pets from your garden.",
		Event = "Harvest",
		Goal = 10,
		IsDaily = false,
		Coins = 200,
		Seeds = { UncommonSeed = 1 },
	},
	{
		Id = "ClearManyFloors",
		NpcName = NPCS.Toma,
		Order = 5,
		DisplayName = "Seasoned Delver",
		Description = "Clear 10 dungeon floors.",
		Event = "FloorCleared",
		Goal = 10,
		IsDaily = false,
		Coins = 250,
		Seeds = { UncommonSeed = 1 },
	},
	{
		Id = "DailyPlanter",
		NpcName = NPCS.Lumi,
		Order = 1,
		DisplayName = "Busy Hands",
		Description = "Plant 3 seeds.",
		Event = "Plant",
		Goal = 3,
		IsDaily = true,
		Coins = 50,
		Seeds = {},
	},
	{
		Id = "DailyGardener",
		NpcName = NPCS.Lumi,
		Order = 2,
		DisplayName = "Garden Rounds",
		Description = "Harvest 3 pets from your garden.",
		Event = "Harvest",
		Goal = 3,
		IsDaily = true,
		Coins = 60,
		Seeds = { CommonSeed = 1 },
	},
	{
		Id = "DailyDelver",
		NpcName = NPCS.Lumi,
		Order = 3,
		DisplayName = "Into the Depths",
		Description = "Clear 3 dungeon floors.",
		Event = "FloorCleared",
		Goal = 3,
		IsDaily = true,
		Coins = 80,
		Seeds = { CommonSeed = 2 },
	},
}

local byId: { [string]: Quest } = {}
for _, quest in QUESTS do
	byId[quest.Id] = quest
	table.freeze(quest)
end
table.freeze(QUESTS)

local QuestCatalog = {
	Npcs = NPCS,
	Quests = QUESTS,
}

function QuestCatalog.Get(questId: string): Quest?
	return byId[questId]
end

-- today: nomor hari UTC dari jam server.
function QuestCatalog.GetStatus(quest: Quest, state: QuestState?, today: number): QuestStatus
	if not state then
		return "Available"
	elseif state.ClaimedDay then
		return if quest.IsDaily and today > state.ClaimedDay then "Available" else "Claimed"
	end
	return if state.Progress >= quest.Goal then "Complete" else "Active"
end

return table.freeze(QuestCatalog)
