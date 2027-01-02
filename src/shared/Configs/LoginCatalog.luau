--!strict
-- LoginCatalog: hadiah Login 7 Hari dari Lumi dan aturan klaimnya. Progres disimpan di Profile.Login dan hanya diubah
-- server. Angka hadiah masih nilai sementara. Jangan beri Essence, karena Essence dibatasi per minggu.

export type Reward = {
	Coins: number?, -- dibayar penuh, di luar batas harian
	Shards: number?, -- dibayar penuh, di luar batas harian
	Seeds: { [string]: number }, -- kunci: Id di SeedCatalog
}

export type LoginState = {
	Step: number, -- hari yang sudah diklaim dalam putaran ini, 0 sampai jumlah Rewards
	LastClaimDay: number, -- nomor hari UTC saat klaim terakhir; 0 = belum pernah
}

export type LoginStatus = {
	CanClaim: boolean,
	NextDay: number, -- indeks hadiah berikutnya di Rewards
	ClaimedDays: number, -- hari yang ditampilkan sebagai sudah diklaim
}

-- Indeks = hari ke-1 sampai ke-7.
local REWARDS: { Reward } = {
	{ Coins = 100, Seeds = {} },
	{ Seeds = { CommonSeed = 1 } },
	{ Shards = 150, Seeds = {} },
	{ Coins = 150, Seeds = {} },
	{ Seeds = { UncommonSeed = 1 } },
	{ Shards = 300, Seeds = {} },
	{ Coins = 200, Seeds = { RareSeed = 1 } },
}
for _, reward in REWARDS do
	table.freeze(reward.Seeds)
	table.freeze(reward)
end
table.freeze(REWARDS)

local LoginCatalog = {
	NpcName = "NPC_Guide_Lumi", -- nama Model di Workspace.NPCs; pemain harus berada di dekatnya
	Rewards = REWARDS,
}

-- today: nomor hari UTC dari jam server. Hari yang terlewat tidak mengulang putaran, dan jam yang mundur tidak membuka
-- klaim kedua.
function LoginCatalog.GetStatus(state: LoginState, today: number): LoginStatus
	local canClaim = today > state.LastClaimDay
	local stepInCycle = state.Step % #REWARDS
	return {
		CanClaim = canClaim,
		NextDay = stepInCycle + 1,
		-- Setelah hari terakhir, semua kotak tetap tertandai sampai hari berikutnya.
		ClaimedDays = if canClaim then stepInCycle else state.Step,
	}
end

return table.freeze(LoginCatalog)
