--!strict
-- GachaPanel: undi pet, tampilkan hasil terakhir, pity, dan peluang terkini per tier.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Constants = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("Constants"))
local GachaOdds = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GachaOdds"))
local Remotes = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("RemotesBootstrap"))
local Api = require(script.Parent.Api)
local Catalog = require(script.Parent.Catalog)
local Kit = require(script.Parent.Kit)
local State = require(script.Parent.State)
local Theme = require(script.Parent.Theme)
local Window = require(script.Parent.Window)

local ROLL_COOLDOWN = 0.5 -- sama dengan batas di GachaService
local POP = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local GACHA_RESTRICTED = Constants.PolicyAttributes.GachaRestricted
local ROLL_TEXT = `Roll · {Catalog.Number(Constants.GachaCost)} Coins`

local localPlayer = Players.LocalPlayer

local GachaPanel = {}

function GachaPanel.Create(parent: Instance): Window.Window
	local window: Window.Window
	local result: Frame = Kit.Create("Frame", {
		Name = "Result",
		BackgroundColor3 = Theme.Card,
		BorderSizePixel = 0,
		LayoutOrder = 1,
		Size = UDim2.new(1, -10, 0, 112),
	}, { Kit.Corner(12), Kit.Stroke(Theme.Wood, 1.5) })
	local content: Frame? = nil

	local pityText = Kit.Label({ Size = UDim2.new(1, 0, 0, 20), TextSize = 15 })
	local pityBar = Kit.Bar(Theme.Gold, { Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, 12) })

	local odds: { Instance } = { Kit.List(4) }
	local oddsLabels: { [number]: TextLabel } = {} -- kunci: indeks di PetTiers
	for index, tier in Constants.PetTiers do
		if tier.GachaWeight > 0 then
			local label = Kit.Label({
				FontFace = Theme.Bold,
				Position = UDim2.fromOffset(122, 0),
				Size = UDim2.new(1, -122, 0, 22),
			})
			oddsLabels[index] = label
			table.insert(
				odds,
				Kit.Create("Frame", {
					BackgroundTransparency = 1,
					LayoutOrder = tier.Order,
					Size = UDim2.new(1, 0, 0, 24),
				}, {
					Kit.TierChip(tier.Id, { Size = UDim2.fromOffset(110, 22) }),
					label,
				})
			)
		end
	end

	-- pet nil = belum ada hasil.
	local function showResult(pet: State.Pet?, isNew: boolean)
		if content then
			content:Destroy()
		end
		local scale: UIScale = Kit.Create("UIScale", { Scale = if pet then 0.6 else 1 })
		local children: { Instance } = { scale }
		if pet then
			local name = Catalog.PetName(pet)
			table.insert(
				children,
				Kit.PetOrb(Catalog.SpeciesName(pet.SpeciesId), pet.TierId, {
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 16, 0.5, 0),
					Size = UDim2.fromOffset(76, 76),
					TextSize = 36,
				})
			)
			table.insert(
				children,
				Kit.Label({
					FontFace = Theme.Title,
					Position = UDim2.fromOffset(108, 14),
					Size = UDim2.new(1, -116, 0, 26),
					Text = name,
					TextSize = 20,
				})
			)
			table.insert(
				children,
				Kit.TierChip(pet.TierId, { Position = UDim2.fromOffset(108, 44), Size = UDim2.fromOffset(110, 22) })
			)
			table.insert(
				children,
				Kit.Label({
					Position = UDim2.fromOffset(108, 72),
					Size = UDim2.new(1, -116, 0, 24),
					Text = if isNew then "New Codex entry!" else "Added to your pets",
					TextColor3 = Theme.TextMuted,
				})
			)
		else
			table.insert(
				children,
				Kit.Label({
					Size = UDim2.fromScale(1, 1),
					Text = "Roll to meet a new pet",
					TextColor3 = Theme.TextMuted,
					TextSize = 18,
					TextXAlignment = Enum.TextXAlignment.Center,
				})
			)
		end
		content = Kit.Create("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Parent = result,
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
		}, children)
		if pet then
			TweenService:Create(scale, POP, { Scale = 1 }):Play()
		end
	end

	local roll = Kit.Button(ROLL_TEXT, Theme.Gold, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 48),
		TextSize = 18,
	}, function()
		local data = Api.Call(Remotes.Functions.RollGacha)
		if data and data.Pet then
			showResult(data.Pet, data.IsNew == true)
		end
		task.wait(ROLL_COOLDOWN)
	end)

	local function refresh()
		local profile = State.Get()
		if not profile or not window.IsOpen() then
			return
		end
		local left = math.max(1, Constants.GachaPityLimit - profile.GachaPity)
		local pityTier = Catalog.TierName(Constants.GachaPityTierId)
		pityText.Text = if left == 1
			then `Next roll is {pityTier} or better!`
			else `{pityTier} or better guaranteed within {left} rolls`
		pityBar.Set(profile.GachaPity / (Constants.GachaPityLimit - 1))
		local weights, total = GachaOdds.GetWeights(profile.GachaPity, GachaOdds.GetLuck(localPlayer))
		local baseWeights, baseTotal = GachaOdds.GetWeights(0, 1)
		for index, label in oddsLabels do
			local now = string.format("%.4g%%", weights[index] / total * 100)
			local base = string.format("%.4g%%", baseWeights[index] / baseTotal * 100)
			label.Text = if now == base then now else `{now} (base {base})`
		end
		local isRestricted = localPlayer:GetAttribute(GACHA_RESTRICTED) == true
		roll.SetText(if isRestricted then "Not available in your region" else ROLL_TEXT)
		roll.SetEnabled(not isRestricted and profile.Coins >= Constants.GachaCost)
	end

	window = Window.Create(parent, "Pet Gacha", refresh)
	Kit.Scroll({ Parent = window.Body, Size = UDim2.new(1, 0, 1, -58) }, {
		Kit.List(12),
		Kit.Padding(2, 2),
		result,
		Kit.Create("Frame", {
			Name = "Pity",
			BackgroundTransparency = 1,
			LayoutOrder = 2,
			Size = UDim2.new(1, -10, 0, 38),
		}, { pityText, pityBar.Instance }),
		Kit.Label({
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = 3,
			Size = UDim2.new(1, -10, 0, 0),
			Text = `Odds for your next roll. {Catalog.TierName(Constants.GachaPityTierId)} and better become more likely after {Constants.GachaSoftPityStart} misses in a row.\nMutations: {Catalog.WeightedOdds(Constants.MutationWeights, "None")}\nSizes: {Catalog.WeightedOdds(
				Constants.SizeWeights,
				""
			)}`,
			TextColor3 = Theme.TextMuted,
			TextSize = 14,
		}),
		Kit.Create("Frame", {
			Name = "Odds",
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			LayoutOrder = 4,
			Size = UDim2.new(1, -10, 0, 0),
		}, odds),
	})
	roll.Instance.Parent = window.Body
	showResult(nil, false)
	State.OnChanged(refresh)
	localPlayer:GetAttributeChangedSignal(GACHA_RESTRICTED):Connect(refresh)
	localPlayer:GetAttributeChangedSignal("Luck"):Connect(refresh)
	return window
end

return table.freeze(GachaPanel)
