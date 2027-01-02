--!strict
-- DungeonPanel: status run, pertarungan, Essence mingguan, milestone, serta masuk dan keluar dungeon.
-- Client hanya mengirim serangan tim sesuai jadwal; kerusakan, HP musuh, dan HP pet dihitung server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("Constants"))
local Remotes = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("RemotesBootstrap"))
local Api = require(script.Parent.Api)
local Catalog = require(script.Parent.Catalog)
local CurrencyIcon = require(script.Parent.CurrencyIcon)
local Dialog = require(script.Parent.Dialog)
local Kit = require(script.Parent.Kit)
local State = require(script.Parent.State)
local Theme = require(script.Parent.Theme)
local Toast = require(script.Parent.Toast)
local Window = require(script.Parent.Window)

local TICK = 0.25
local FETCH_INTERVAL = 1 -- jeda minimal GetDungeonState saat panel dibuka-tutup dengan cepat

type BattleState = {
	Floor: number,
	Wave: number,
	WaveCount: number,
	EnemyHP: number,
	EnemyMaxHP: number,
	IsBoss: boolean,
	IsCleared: boolean,
	ClearableAt: number, -- jam server
	Revision: number, -- naik setiap HP musuh berubah
}

-- Urut slot tim. HP 0 = kalah sampai run selesai.
type TeamMember = { PetId: string, AttackCooldown: number, HP: number, MaxHP: number }

-- CoinBonus dan ShardBonus dari skill pet yang masih hidup; 0.15 = +15%.
type BattleData = { State: BattleState, Team: { TeamMember }, CoinBonus: number, ShardBonus: number }

type TeamCell = { Instance: Frame, Name: TextLabel, HP: TextLabel, Bar: Kit.Bar }

local milestoneFloors: { number } = {}
for floor in Constants.MilestoneEssenceBonus do
	table.insert(milestoneFloors, floor)
end
table.sort(milestoneFloors)

-- Misalnya "7,200 / 9,000 · 25% Rate". Setelah jatah penuh habis, dihitung sampai batas kerasnya.
local function getDailyText(earned: number, softCap: number, overRate: number, hardCap: number): string
	local cap, note = softCap, ""
	if earned >= softCap then
		cap = hardCap
		note = if earned >= hardCap then " · Limit Reached" else ` · {overRate * 100}% Rate`
	end
	return `{Catalog.Number(earned)} / {Catalog.Number(cap)}{note}`
end

local DungeonPanel = {}

function DungeonPanel.Create(parent: Instance): Window.Window
	local window: Window.Window
	local refresh: () -> ()
	local modifier: string? = nil -- hanya diketahui dari balasan server
	local lastFetch = -math.huge
	local battle: BattleState? = nil
	local team: { TeamMember } = {}
	local coinBonus, shardBonus = 0, 0
	local battleId = 0 -- naik setiap pertarungan baru, supaya loop serangan yang lama berhenti
	local lastHit = ""

	-- Balasan serangan bisa datang tidak berurutan; keadaan yang lebih lama diabaikan.
	local function updateBattle(new: BattleState)
		local current = battle
		if current and current.Floor == new.Floor and new.Revision < current.Revision then
			return
		end
		battle = new
	end

	local function getPetName(petId: string): string
		local profile = State.Get()
		local pet = if profile then profile.Pets[petId] else nil
		return if pet then Catalog.PetName(pet) else "Pet"
	end

	local function isAlive(petId: string): boolean
		for _, member in team do
			if member.PetId == petId then
				return member.HP > 0
			end
		end
		return false
	end

	local function attackOnce(id: number, petId: string)
		local data = Api.CallQuietly(Remotes.Functions.PetAttackTick, petId)
		if not data or id ~= battleId then
			return
		end
		updateBattle(data.State)
		local name = getPetName(petId)
		lastHit = if data.IsSkill
			then `{name} used {data.SkillName}: {Catalog.Number(data.Damage)} DMG!`
			else `{name} hit for {Catalog.Number(data.Damage)} DMG`
	end

	local function isFighting(id: number): boolean
		local current = battle
		return id == battleId and current ~= nil and not current.IsCleared
	end

	-- data nil = tidak ada pertarungan.
	local function startBattle(data: BattleData?)
		battleId += 1
		lastHit = ""
		if not data then
			battle = nil
			team = {}
			return
		end
		battle = data.State
		team = data.Team
		coinBonus, shardBonus = data.CoinBonus, data.ShardBonus
		local id = battleId
		for _, member in data.Team do
			task.spawn(function()
				local nextAttack = os.clock()
				while isFighting(id) and isAlive(member.PetId) do
					task.spawn(attackOnce, id, member.PetId)
					nextAttack = math.max(nextAttack + member.AttackCooldown, os.clock())
					task.wait(nextAttack - os.clock())
				end
			end)
		end
	end

	Remotes.Events.DungeonStateChanged.OnClientEvent:Connect(function(data: any)
		if data.DefeatedOnFloor then
			modifier = nil
			startBattle(nil)
			Toast.Error(`Your team was defeated on Floor {data.DefeatedOnFloor}. Rewards from cleared floors are kept.`)
		elseif battle and data.Battle.State.Floor == battle.Floor then
			updateBattle(data.Battle.State)
			team = data.Battle.Team
			coinBonus, shardBonus = data.Battle.CoinBonus, data.Battle.ShardBonus
			if data.RebornPetId then
				Toast.Show(`{getPetName(data.RebornPetId)} was reborn: {data.SkillName}!`, Theme.Gold)
			end
		end
		refresh()
	end)

	window = Window.Create(parent, "Dungeon", function()
		refresh()
		-- Sekaligus meminta server memulai minggu baru jika jadwalnya sudah lewat.
		if os.clock() - lastFetch >= FETCH_INTERVAL then
			lastFetch = os.clock()
			local data = Api.Call(Remotes.Functions.GetDungeonState)
			if data then
				modifier = data.ActiveModifier
				if not battle then
					startBattle(data.Battle)
				end
				refresh()
			end
		end
	end)

	local title = Kit.Label({
		FontFace = Theme.Title,
		Position = UDim2.fromOffset(14, 10),
		Size = UDim2.new(1, -28, 0, 26),
		TextSize = 20,
	})
	local status = Kit.Label({
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 1,
		Size = UDim2.fromScale(1, 0),
		TextColor3 = Theme.TextMuted,
		TextSize = 15,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	-- Hadiah lantai ini; turun baris di layar sempit
	local coinsRow, coinsText = CurrencyIcon.Amount("Coins", 1)
	local shardsRow, shardsText = CurrencyIcon.Amount("Shards", 2)
	local essenceRow, essenceRewardText = CurrencyIcon.Amount("Essence", 3)
	local rewards: Frame = Kit.Create("Frame", {
		Name = "Rewards",
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = 2,
		Size = UDim2.fromScale(1, 0),
		Visible = false,
	}, {
		Kit.List(12, { FillDirection = Enum.FillDirection.Horizontal, Wraps = true }),
		coinsRow,
		shardsRow,
		essenceRow,
	})
	local enemyText = Kit.Label({ FontFace = Theme.Bold, Size = UDim2.new(1, 0, 0, 22) })
	local enemyBar = Kit.Bar(Theme.Clay, { Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 0, 16) })
	local hitText = Kit.Label({
		Position = UDim2.fromOffset(0, 46),
		Size = UDim2.new(1, 0, 0, 20),
		TextColor3 = Theme.TextMuted,
		TextSize = 14,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextWrapped = false,
	})
	local teamFrame = Kit.Create("Frame", {
		Name = "Team",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 72),
		Size = UDim2.new(1, 0, 0, 58),
	}, { Kit.List(8, { FillDirection = Enum.FillDirection.Horizontal }) })
	local teamCells: { TeamCell } = {}
	for slot = 1, Constants.DungeonTeamSize do
		local name = Kit.Label({
			FontFace = Theme.Bold,
			Size = UDim2.new(1, 0, 0, 18),
			TextSize = 13,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextWrapped = false,
		})
		local bar = Kit.Bar(Theme.Sage, { Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, 0, 0, 12) })
		local hp = Kit.Label({
			Position = UDim2.fromOffset(0, 38),
			Size = UDim2.new(1, 0, 0, 18),
			TextColor3 = Theme.TextMuted,
			TextSize = 13,
			TextWrapped = false,
		})
		local cell: Frame = Kit.Create("Frame", {
			BackgroundTransparency = 1,
			LayoutOrder = slot,
			Parent = teamFrame,
			Size = UDim2.new(1 / Constants.DungeonTeamSize, -6, 1, 0),
		}, { name, bar.Instance, hp })
		teamCells[slot] = { Instance = cell, Name = name, HP = hp, Bar = bar }
	end
	local battleFrame: Frame = Kit.Create("Frame", {
		Name = "Battle",
		BackgroundTransparency = 1,
		LayoutOrder = 1, -- paling atas, supaya HP tim terlihat tanpa menggulir di layar pendek
		Size = UDim2.new(1, -10, 0, 130),
		Visible = false,
	}, { enemyText, enemyBar.Instance, hitText, teamFrame })
	local essenceText = Kit.Label({ Size = UDim2.new(1, 0, 0, 20), TextSize = 15 })
	local essenceBar = Kit.Bar(Theme.Sage, { Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, 12) })

	local milestones: { [number]: { Row: Frame, Text: TextLabel } } = {}
	local milestoneChildren: { Instance } = {
		Kit.List(6),
		Kit.Label({ FontFace = Theme.Bold, Size = UDim2.new(1, 0, 0, 22), Text = "Weekly milestones" }),
	}
	for index, floor in milestoneFloors do
		local text = Kit.Label({
			FontFace = Theme.Bold,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -36, 0, 0),
			Size = UDim2.new(0.5, 0, 1, 0),
			TextSize = 15,
			TextXAlignment = Enum.TextXAlignment.Right,
		})
		local row: Frame = Kit.Create("Frame", {
			BackgroundColor3 = Theme.Card,
			BorderSizePixel = 0,
			LayoutOrder = index,
			Size = UDim2.new(1, 0, 0, 30),
		}, {
			Kit.Corner(8),
			Kit.Label({
				Position = UDim2.fromOffset(12, 0),
				Size = UDim2.new(0.5, -12, 1, 0),
				Text = `Floor {floor}`,
				TextSize = 15,
			}),
			text,
			CurrencyIcon.Create("Essence", {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -10, 0.5, 0),
				Size = UDim2.fromOffset(20, 20),
			}),
		})
		milestones[floor] = { Row = row, Text = text }
		table.insert(milestoneChildren, row)
	end

	local dailyText = Kit.Label({
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 4,
		Size = UDim2.new(1, -10, 0, 20),
		TextSize = 14,
	})
	Kit.Scroll({ Parent = window.Body, Size = UDim2.new(1, 0, 1, -58) }, {
		Kit.List(12),
		Kit.Padding(2, 2),
		Kit.Create("Frame", {
			Name = "Status",
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = Theme.Card,
			BorderSizePixel = 0,
			LayoutOrder = 2,
			Size = UDim2.new(1, -10, 0, 84),
		}, {
			Kit.Corner(12),
			Kit.Stroke(Theme.Wood, 1.5),
			Kit.Create("UIPadding", { PaddingBottom = UDim.new(0, 8) }),
			title,
			Kit.Create("Frame", {
				Name = "Info",
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(14, 38),
				Size = UDim2.new(1, -28, 0, 40),
			}, { Kit.List(6), status, rewards }),
		}),
		battleFrame,
		Kit.Create("Frame", {
			Name = "Essence",
			BackgroundTransparency = 1,
			LayoutOrder = 3,
			Size = UDim2.new(1, -10, 0, 38),
		}, { essenceText, essenceBar.Instance }),
		dailyText,
		Kit.Create("Frame", {
			Name = "Milestones",
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			LayoutOrder = 5,
			Size = UDim2.new(1, -10, 0, 0),
		}, milestoneChildren),
	})

	local footer = Kit.Create("Frame", {
		Name = "Footer",
		AnchorPoint = Vector2.new(0, 1),
		BackgroundTransparency = 1,
		Parent = window.Body,
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 48),
	}, { Kit.List(10, { FillDirection = Enum.FillDirection.Horizontal }) })

	local clear = Kit.Button("Next Floor", Theme.Gold, {
		LayoutOrder = 2,
		Parent = footer,
		Size = UDim2.new(0.5, -5, 1, 0),
		Visible = false,
	}, function()
		local data = Api.Call(Remotes.Functions.ClearFloor)
		if not data then
			return
		end
		modifier = data.ActiveModifier
		Toast.Show(
			`Floor {data.Floor} cleared: +{data.Coins} Coins, +{data.Shards} Shards, +{data.Essence} Essence`
				.. (if data.Completed then ". Dungeon complete!" else "")
		)
		startBattle(data.Battle)
		refresh()
	end)
	local main = Kit.Button("Enter Dungeon", Theme.Sage, {
		LayoutOrder = 1,
		Parent = footer,
		Size = UDim2.fromScale(1, 1),
		TextSize = 18,
	}, function()
		local profile = State.Get()
		if not profile then
			return
		end
		if not profile.InDungeon then
			local data = Api.Call(Remotes.Functions.EnterDungeon)
			if data then
				modifier = data.ActiveModifier
				startBattle(data.Battle)
				refresh()
			end
			return
		end
		local confirmed = Dialog.Ask({
			Title = "Leave the dungeon?",
			Text = "Your run ends here and the next one starts at Floor 1. Rewards you already earned are kept.",
			ConfirmText = "Leave",
			ConfirmColor = Theme.Clay,
			CancelText = "Stay",
		})
		if confirmed and Api.Call(Remotes.Functions.LeaveDungeon) then
			modifier = nil
			startBattle(nil)
			refresh()
		end
	end)

	refresh = function()
		local profile = State.Get()
		if not profile or not window.IsOpen() then
			return
		end
		local coinsEarned, shardsEarned, dailyResetIn = Catalog.DailyEarned(profile)
		rewards.Visible = profile.InDungeon
		if profile.InDungeon then
			local floor = profile.CurrentFloor
			local coinReward = Constants.GetDungeonCoins(Constants.CoinsPerFloor[floor] or 0, coinsEarned, coinBonus)
			local shardReward = Constants.GetDungeonShards(Constants.ShardsPerFloor[floor] or 0, shardsEarned, shardBonus)
			title.Text = `Floor {floor} of {Constants.MaxFloors}`
			status.Text = `{if modifier then `{modifier}: {Catalog.ModifierText(modifier)}` else "..."}`
			coinsText.Text = `{coinReward} Coins`
			shardsText.Text = `{shardReward} Shards`
			essenceRewardText.Text = `Up to {Constants.EssencePerFloor[floor] or 0} Essence`
		else
			title.Text = "Ready to explore?"
			status.Text = "Runs start at Floor 1. Gacha, Garden and Fuse are locked while you're inside."
		end
		local resetIn = profile.WeeklyResetAt - workspace:GetServerTimeNow()
		essenceText.Text =
			`Weekly Essence {profile.WeeklyEssenceEarned}/{Constants.WeeklyEssenceCap} · resets in {Catalog.LongDuration(resetIn)}`
		local coinText = getDailyText(
			coinsEarned,
			Constants.DailyCoinCap,
			Constants.DailyCoinOverRate,
			Constants.DailyCoinHardCap
		)
		local shardText = getDailyText(
			shardsEarned,
			Constants.DailyShardCap,
			Constants.DailyShardOverRate,
			Constants.DailyShardHardCap
		)
		dailyText.Text = `Daily Coin Bonus: {coinText}\nDaily Shard Bonus: {shardText}\n`
			.. `Daily bonuses reset in {Catalog.Duration(dailyResetIn)}`
		essenceBar.Set(profile.WeeklyEssenceEarned / Constants.WeeklyEssenceCap)
		for floor, milestone in milestones do
			local isClaimed = table.find(profile.ClaimedMilestoneFloors, floor) ~= nil
			milestone.Row.BackgroundColor3 = if isClaimed then Theme.Sage else Theme.Card
			milestone.Text.Text = if isClaimed then "Claimed" else `+{Constants.MilestoneEssenceBonus[floor]} Essence`
		end

		main.SetText(if profile.InDungeon then "Leave Dungeon" else "Enter Dungeon")
		main.SetColor(if profile.InDungeon then Theme.Clay else Theme.Sage)
		main.Instance.Size = if profile.InDungeon then UDim2.new(0.5, -5, 1, 0) else UDim2.fromScale(1, 1)
		clear.Instance.Visible = profile.InDungeon
		battleFrame.Visible = profile.InDungeon and battle ~= nil
		if battle then
			local enemy = if battle.IsBoss then "Boss" else "Enemy"
			enemyText.Text = if battle.IsCleared
				then "All waves defeated!"
				else `Wave {battle.Wave}/{battle.WaveCount} · {enemy} {Catalog.Number(battle.EnemyHP)}/{Catalog.Number(battle.EnemyMaxHP)} HP`
			enemyBar.Set(battle.EnemyHP / battle.EnemyMaxHP)
			hitText.Text = lastHit
			for slot, cell in teamCells do
				local member = team[slot]
				cell.Instance.Visible = member ~= nil
				if member then
					cell.Name.Text = getPetName(member.PetId)
					cell.HP.Text = if member.HP > 0
						then `{Catalog.Number(member.HP)}/{Catalog.Number(member.MaxHP)} HP`
						else "Defeated"
					cell.Bar.Set(member.HP / member.MaxHP)
				end
			end
			local waitLeft = math.ceil(battle.ClearableAt - workspace:GetServerTimeNow())
			clear.SetEnabled(battle.IsCleared and waitLeft <= 0)
			clear.SetText(
				if not battle.IsCleared
					then "Fighting..."
					elseif waitLeft > 0 then `Next Floor in {waitLeft}s`
					elseif battle.Floor >= Constants.MaxFloors then "Finish Dungeon"
					else "Next Floor"
			)
		end
	end

	State.OnChanged(function()
		refresh()
	end)
	task.spawn(function()
		while true do
			task.wait(TICK)
			if battle then
				refresh()
			end
		end
	end)
	return window
end

return table.freeze(DungeonPanel)
