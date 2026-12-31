--!strict
-- ShopPanel: daftar produk Robux. Jendela beli selalu dibuka oleh server lewat PromptPurchase.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage:WaitForChild("Constants"))
local Remotes = require(ReplicatedStorage:WaitForChild("RemotesBootstrap"))
local Api = require(script.Parent.Api)
local Catalog = require(script.Parent.Catalog)
local Kit = require(script.Parent.Kit)
local State = require(script.Parent.State)
local Theme = require(script.Parent.Theme)
local Toast = require(script.Parent.Toast)
local Window = require(script.Parent.Window)

type Item = {
	Key: string, -- dikirim ke PromptPurchase
	Id: number, -- 0 = belum dijual
	InfoType: Enum.InfoType,
	Name: string,
	Text: string,
	-- Baris kedua keterangan yang mengikuti profil.
	GetNote: ((profile: State.Profile) -> string)?,
	-- Teks tombol jika barang tidak bisa dibeli sekarang, atau nil jika bisa.
	GetBlock: ((profile: State.Profile) -> string?)?,
}

type Row = { Item: Item, Button: Kit.Button, Text: TextLabel, Price: string? }

local localPlayer = Players.LocalPlayer
local ownsSwiftGrow = false

local UNAVAILABLE = "Unavailable"
local PolicyAttributes = Constants.PolicyAttributes

-- Paket Coins atau Shards: dibatasi PolicyService dan kuota mingguan. Server tetap memeriksa keduanya.
local function createPack(
	key: string,
	name: string,
	text: string,
	cap: number,
	getBought: (profile: State.Profile) -> number
): Item
	local function isRestricted(): boolean
		return localPlayer:GetAttribute(PolicyAttributes.GachaRestricted) == true
	end
	local function getLeft(profile: State.Profile): number
		local isNewWeek = workspace:GetServerTimeNow() >= profile.WeeklyResetAt
		return if isNewWeek then cap else math.max(0, cap - getBought(profile))
	end
	return {
		Key = key,
		Id = Constants.TopupProducts[key].ProductId,
		InfoType = Enum.InfoType.Product,
		Name = name,
		Text = text,
		GetNote = function(profile: State.Profile): string
			return if isRestricted()
				then "Not available in your region"
				else `Weekly Limit: {getLeft(profile)} / {cap} left`
		end,
		GetBlock = function(profile: State.Profile): string?
			if isRestricted() then
				return UNAVAILABLE
			elseif getLeft(profile) == 0 then
				return "Limit Reached"
			elseif localPlayer:GetAttribute(PolicyAttributes.CurrencyAllowed) ~= true then
				return "Checking..."
			end
			return nil
		end,
	}
end

local function createItems(): { Item }
	local items: { Item } = {}
	for tier, expansion in Constants.PlotExpansions do
		local key = `PlotExpansion{tier}`
		local product = Constants.TopupProducts[key]
		if product then
			table.insert(items, {
				Key = key,
				Id = product.ProductId,
				InfoType = Enum.InfoType.Product,
				Name = `Plot Expansion {tier}`,
				Text = `+{expansion.AddedPlots} garden plots ({expansion.TotalPlots} in total)`,
				GetBlock = function(profile: State.Profile): string?
					if profile.UnlockedPlots >= expansion.TotalPlots then
						return "Owned"
					elseif profile.UnlockedPlots < expansion.TotalPlots - expansion.AddedPlots then
						return "Locked"
					end
					return nil
				end,
			})
		end
	end
	table.insert(items, {
		Key = "SwiftGrowPass",
		Id = Constants.SwiftGrowPassId,
		InfoType = Enum.InfoType.GamePass,
		Name = "Swift Grow Pass",
		Text = "Newly planted seeds grow 1.4x faster, forever",
		GetBlock = function(_profile: State.Profile): string?
			return if ownsSwiftGrow then "Owned" else nil
		end,
	})
	local shards = Constants.TopupProducts.ShardPack
	if shards and shards.Reward.Shards then
		local text = `{Catalog.Number(shards.Reward.Shards)} Shards`
		table.insert(
			items,
			createPack("ShardPack", "Shard Pack", text, Constants.WeeklyShardPackCap, function(profile)
				return profile.WeeklyShardPacksBought
			end)
		)
	end
	local coins = Constants.TopupProducts.CoinPack
	if coins and coins.Reward.Coins then
		local text = `{Catalog.Number(coins.Reward.Coins)} Coins`
		table.insert(
			items,
			createPack("CoinPack", "Coin Pack", text, Constants.WeeklyCoinPackCap, function(profile)
				return profile.WeeklyCoinPacksBought
			end)
		)
	end
	return items
end

local ShopPanel = {}

function ShopPanel.Create(parent: Instance): Window.Window
	local window: Window.Window
	local rows: { Row } = {}

	local function refresh()
		local profile = State.Get()
		if not profile or not window.IsOpen() then
			return
		end
		for _, row in rows do
			local item = row.Item
			local block = if item.GetBlock then item.GetBlock(profile) else nil
			if item.Id == 0 and (block == nil or block == "Locked" or block == "Checking...") then
				block = "Coming soon"
			end
			if item.GetNote then
				row.Text.Text = `{item.Text}\n{item.GetNote(profile)}`
			end
			row.Button.SetText(block or row.Price or "Buy")
			row.Button.SetEnabled(block == nil)
		end
	end

	local function checkSwiftGrow()
		if Constants.SwiftGrowPassId == 0 or ownsSwiftGrow then
			return
		end
		local ok, owned = pcall(function(): boolean
			return MarketplaceService:UserOwnsGamePassAsync(localPlayer.UserId, Constants.SwiftGrowPassId)
		end)
		if ok and owned then
			ownsSwiftGrow = true
			refresh()
		end
	end

	-- Harga dibaca dari Roblox, supaya selalu sama dengan Creator Dashboard.
	local function loadPrice(row: Row)
		if row.Item.Id == 0 or row.Price then
			return
		end
		local ok, info = pcall(function(): any
			return MarketplaceService:GetProductInfoAsync(row.Item.Id, row.Item.InfoType)
		end)
		if ok and type(info.PriceInRobux) == "number" then
			row.Price = `{Catalog.Number(info.PriceInRobux)} Robux`
			refresh()
		end
	end

	window = Window.Create(parent, "Shop", function()
		refresh()
		task.spawn(checkSwiftGrow)
		for _, row in rows do
			task.spawn(loadPrice, row)
		end
	end)

	local list = Kit.Scroll({ Parent = window.Body, Size = UDim2.fromScale(1, 1) }, { Kit.List(8), Kit.Padding(2, 2) })
	for index, item in createItems() do
		local button = Kit.Button("Buy", Theme.Gold, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.fromOffset(104, 44),
			TextSize = 15,
		}, function()
			Api.Call(Remotes.Functions.PromptPurchase, item.Key)
		end)
		local text = Kit.Label({
			Position = UDim2.fromOffset(12, 29),
			Size = UDim2.new(1, -136, 0, 38),
			Text = item.Text,
			TextColor3 = Theme.TextMuted,
			TextSize = 14,
			TextYAlignment = Enum.TextYAlignment.Top,
		})
		Kit.Create("Frame", {
			Name = item.Key,
			BackgroundColor3 = Theme.Card,
			BorderSizePixel = 0,
			LayoutOrder = index,
			Parent = list,
			Size = UDim2.new(1, -10, 0, 74),
		}, {
			Kit.Corner(12),
			Kit.Stroke(Theme.Wood, 1.5),
			Kit.Label({
				FontFace = Theme.Bold,
				Position = UDim2.fromOffset(12, 8),
				Size = UDim2.new(1, -136, 0, 20),
				Text = item.Name,
			}),
			text,
			button.Instance,
		})
		table.insert(rows, { Item = item, Button = button, Text = text })
	end

	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, _productId, isPurchased)
		if userId == localPlayer.UserId and isPurchased then
			Toast.Show("Thank you! Your items are on the way.")
		end
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, wasPurchased)
		if player == localPlayer and passId == Constants.SwiftGrowPassId and wasPurchased then
			Toast.Show("Thank you! Swift Grow Pass is active for new plants.")
			checkSwiftGrow()
		end
	end)
	State.OnChanged(refresh)
	localPlayer:GetAttributeChangedSignal(PolicyAttributes.GachaRestricted):Connect(refresh)
	localPlayer:GetAttributeChangedSignal(PolicyAttributes.CurrencyAllowed):Connect(refresh)
	return window
end

return table.freeze(ShopPanel)
