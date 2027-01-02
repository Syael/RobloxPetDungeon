--!strict
-- HomePanel: membeli tier rumah dengan Coins atau Robux, dan memilih rumah yang tampil.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("Constants"))
local HomeCatalog = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("HomeCatalog"))
local Remotes = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("RemotesBootstrap"))
local Api = require(script.Parent.Api)
local CardList = require(script.Parent.CardList)
local Catalog = require(script.Parent.Catalog)
local Dialog = require(script.Parent.Dialog)
local Kit = require(script.Parent.Kit)
local State = require(script.Parent.State)
local Theme = require(script.Parent.Theme)
local Toast = require(script.Parent.Toast)
local Window = require(script.Parent.Window)

type Row = { Tier: number, Card: CardList.Card, Robux: Kit.Button, Price: string? }

local CARD_HEIGHT = 114 -- dua tombol setinggi 44 bersusun
local BUTTON_OFFSET = 26

local localPlayer = Players.LocalPlayer

local function getOwnedTier(profile: State.Profile): number
	return HomeCatalog.GetOwnedTier(profile.HomeTier, function(passKey)
		return localPlayer:GetAttribute(Constants.PassAttributes[passKey]) == true
	end)
end

local HomePanel = {}

function HomePanel.Create(parent: Instance): Window.Window
	local window: Window.Window
	local rows: { Row } = {}

	local function refresh()
		local profile = State.Get()
		if not profile or not window.IsOpen() then
			return
		end
		local owned = getOwnedTier(profile)
		local shown = HomeCatalog.GetShownTier(profile.HomeStyle, owned)
		for _, row in rows do
			local home = HomeCatalog.Homes[row.Tier]
			local isOwned = row.Tier <= owned
			local isNext = row.Tier == owned + 1
			local button = row.Card.Button
			local lines = { home.Description }
			if #home.Features > 0 then
				table.insert(lines, table.concat(home.Features, " · "))
			end
			if not isOwned and not isNext then
				table.insert(lines, `Coins: needs {HomeCatalog.Homes[row.Tier - 1].DisplayName}`)
			end
			row.Card.Text.Text = table.concat(lines, "\n")
			row.Robux.Instance.Visible = not isOwned
			button.Instance.Position = UDim2.new(1, -10, 0.5, if isOwned then 0 else -BUTTON_OFFSET)
			if isOwned then
				button.SetText(if row.Tier == shown then "In Use" else "Use")
				button.SetEnabled(row.Tier ~= shown)
			else
				button.SetText(`{Catalog.Number(home.CostCoins)}\nCoins`)
				button.SetEnabled(isNext and profile.Coins >= home.CostCoins)
				row.Robux.SetText(if home.PassId == 0 then "Coming soon" else row.Price or "Robux")
				row.Robux.SetEnabled(home.PassId ~= 0)
			end
		end
	end

	-- Harga dibaca dari Roblox, supaya selalu sama dengan Creator Dashboard.
	local function loadPrice(row: Row)
		local passId = HomeCatalog.Homes[row.Tier].PassId
		if passId == 0 or row.Price then
			return
		end
		local ok, info = pcall(function(): any
			return MarketplaceService:GetProductInfoAsync(passId, Enum.InfoType.GamePass)
		end)
		if ok and type(info.PriceInRobux) == "number" then
			row.Price = `{Catalog.Number(info.PriceInRobux)} Robux`
			refresh()
		end
	end

	-- Kit.Button mengabaikan ketukan berikutnya selama fungsi ini berjalan, termasuk saat dialog terbuka.
	local function onMainButton(tier: number)
		local profile = State.Get()
		if not profile then
			return
		end
		local home = HomeCatalog.Homes[tier]
		if tier <= getOwnedTier(profile) then
			if Api.Call(Remotes.Functions.SetHomeStyle, tier) then
				Toast.Show(`{home.DisplayName} is now your home!`)
			end
			return
		end
		local confirmed = Dialog.Ask({
			Title = home.DisplayName,
			Text = `Upgrade your home for {Catalog.Number(home.CostCoins)} Coins?`,
			ConfirmText = "Upgrade",
			ConfirmColor = Theme.Gold,
			CancelText = "Not yet",
		})
		if confirmed and Api.Call(Remotes.Functions.BuyHomeTier, tier) then
			Toast.Show(`Welcome to your {home.DisplayName}!`)
		end
	end

	window = Window.Create(parent, "Home Upgrade", function()
		refresh()
		for _, row in rows do
			task.spawn(loadPrice, row)
		end
	end)
	local list = CardList.Create(window.Body)
	for tier, home in HomeCatalog.Homes do
		local card = CardList.Add(list, home.DisplayName, tier, function()
			onMainButton(tier)
		end)
		local frame = card.Button.Instance.Parent :: Frame
		frame.Size = UDim2.new(1, -10, 0, CARD_HEIGHT)
		local robux = Kit.Button("Robux", Theme.Sage, {
			AnchorPoint = Vector2.new(1, 0.5),
			Parent = frame,
			Position = UDim2.new(1, -10, 0.5, BUTTON_OFFSET),
			Size = UDim2.fromOffset(104, 44),
			TextSize = 15,
		}, function()
			if home.PassKey then
				Api.Call(Remotes.Functions.PromptPurchase, home.PassKey)
			end
		end)
		table.insert(rows, { Tier = tier, Card = card, Robux = robux })
		if home.PassKey then
			localPlayer:GetAttributeChangedSignal(Constants.PassAttributes[home.PassKey]):Connect(refresh)
		end
	end

	State.OnChanged(refresh)
	return window
end

return table.freeze(HomePanel)
