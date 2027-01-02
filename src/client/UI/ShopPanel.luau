--!strict
-- ShopPanel: daftar produk Robux. Jendela beli selalu dibuka oleh server lewat PromptPurchase.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("Constants"))
local Remotes = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("RemotesBootstrap"))
local Api = require(script.Parent.Api)
local Catalog = require(script.Parent.Catalog)
local CurrencyIcon = require(script.Parent.CurrencyIcon)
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
	Currency: CurrencyIcon.Currency?, -- isi paket, untuk ikon di sisi kiri kartu
	-- Baris kedua keterangan yang mengikuti profil.
	GetNote: ((profile: State.Profile) -> string)?,
	-- Teks tombol jika barang tidak bisa dibeli sekarang, atau nil jika bisa.
	GetBlock: ((profile: State.Profile) -> string?)?,
}

type Row = { Item: Item, Button: Kit.Button, Text: TextLabel, Price: string? }

local localPlayer = Players.LocalPlayer

local UNAVAILABLE = "Unavailable"
local PolicyAttributes = Constants.PolicyAttributes

-- Paket Coins atau Shards: dibatasi PolicyService dan kuota mingguan. Server tetap memeriksa keduanya.
local function createPack(
	key: string,
	name: string,
	text: string,
	currency: "Coins" | "Shards",
	cap: number,
	getBought: (profile: State.Profile) -> number
): Item
	local function isRestricted(): boolean
		return localPlayer:GetAttribute(PolicyAttributes.GachaRestricted) == true
	end
	local function getHeld(profile: State.Profile): number
		local count = 0
		for _, held in profile.HeldPurchases do
			if (held :: any)[currency] then
				count += 1
			end
		end
		return count
	end
	-- Titipan ikut memakai jatah, sama dengan aturan di server.
	local function getLeft(profile: State.Profile): number
		local isNewWeek = workspace:GetServerTimeNow() >= profile.WeeklyResetAt
		return math.max(0, cap - getHeld(profile) - (if isNewWeek then 0 else getBought(profile)))
	end
	return {
		Key = key,
		Id = Constants.TopupProducts[key].ProductId,
		InfoType = Enum.InfoType.Product,
		Name = name,
		Text = text,
		Currency = currency,
		GetNote = function(profile: State.Profile): string
			if isRestricted() then
				return "Not available in your region"
			end
			local held = getHeld(profile)
			return `Weekly Limit: {getLeft(profile)} / {cap} left` .. (if held > 0 then ` · {held} saved` else "")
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

-- Kepemilikan dibaca dari atribut yang diisi server. requiredKey = pass yang harus dimiliki lebih dulu.
local function createPass(key: string, passId: number, name: string, text: string, requiredKey: string?): Item
	local function isOwned(passKey: string): boolean
		return localPlayer:GetAttribute(Constants.PassAttributes[passKey]) == true
	end
	return {
		Key = key,
		Id = passId,
		InfoType = Enum.InfoType.GamePass,
		Name = name,
		Text = text,
		GetBlock = function(_profile: State.Profile): string?
			if isOwned(key) then
				return "Owned"
			end
			return if requiredKey and not isOwned(requiredKey) then "Locked" else nil
		end,
	}
end

local function createItems(): { Item }
	local items: { Item } = {}
	local totalPlots = Constants.BaseUnlockedPlots
	for index, expansion in Constants.PlotExpansions do
		totalPlots += expansion.AddedPlots
		local text = `+{expansion.AddedPlots} garden plots ({totalPlots} in total)`
		local previous = Constants.PlotExpansions[index - 1]
		table.insert(
			items,
			createPass(expansion.PassKey, expansion.PassId, expansion.DisplayName, text, if previous then previous.PassKey else nil)
		)
	end
	table.insert(
		items,
		createPass(
			"SwiftGrowPass",
			Constants.SwiftGrowPassId,
			"Swift Grow Pass",
			"Newly planted seeds grow 1.4x faster, forever (except Astral Crown)"
		)
	)
	table.insert(
		items,
		createPass(
			"RoyalKeeperPass",
			Constants.RoyalKeeperPassId,
			"Royal Keeper Pass",
			`+{math.round(Constants.RoyalKeeperSpeedBonus * 100)}% walk speed\n`
				.. "Auto-Replant: buys and plants the same seed again after each harvest (except Astral Crown)\n"
				.. "Quick Menu: open Seeds, Fuse and Gacha with one tap"
		)
	)
	local shards = Constants.TopupProducts.ShardPack
	if shards and shards.Enabled and shards.Reward.Shards then
		local text = `{Catalog.Number(shards.Reward.Shards)} Shards`
		table.insert(
			items,
			createPack("ShardPack", "Shard Pack", text, "Shards", Constants.WeeklyShardPackCap, function(profile)
				return profile.WeeklyShardPacksBought
			end)
		)
	end
	local coins = Constants.TopupProducts.CoinPack
	if coins and coins.Enabled and coins.Reward.Coins then
		local text = `{Catalog.Number(coins.Reward.Coins)} Coins`
		table.insert(
			items,
			createPack("CoinPack", "Coin Pack", text, "Coins", Constants.WeeklyCoinPackCap, function(profile)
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
		for _, row in rows do
			task.spawn(loadPrice, row)
		end
	end)

	local list = Kit.Scroll({ Parent = window.Body, Size = UDim2.fromScale(1, 1) }, { Kit.List(8), Kit.Padding(2, 2) })
	for index, item in createItems() do
		local left = if item.Currency then 56 else 12
		local button = Kit.Button("Buy", Theme.Gold, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.fromOffset(104, 44),
			TextSize = 15,
		}, function()
			Api.Call(Remotes.Functions.PromptPurchase, item.Key)
		end)
		local text = Kit.Label({
			AutomaticSize = Enum.AutomaticSize.Y, -- kartu ikut meninggi jika keterangannya panjang
			LayoutOrder = 2,
			Size = UDim2.new(1, 0, 0, 45),
			Text = item.Text,
			TextColor3 = Theme.TextMuted,
			TextSize = 14,
			TextYAlignment = Enum.TextYAlignment.Top,
		}, { Kit.Create("UIPadding", { PaddingBottom = UDim.new(0, 8) }) })
		local card = Kit.Create("Frame", {
			Name = item.Key,
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = Theme.Card,
			BorderSizePixel = 0,
			LayoutOrder = index,
			Parent = list,
			Size = UDim2.new(1, -10, 0, 74),
		}, {
			Kit.Corner(12),
			Kit.Stroke(Theme.Wood, 1.5),
			Kit.Create("Frame", {
				Name = "Info",
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(left, 8),
				Size = UDim2.new(1, -left - 124, 0, 0),
			}, {
				Kit.List(1),
				Kit.Label({
					AutomaticSize = Enum.AutomaticSize.Y, -- nama panjang menjadi dua baris di ponsel tegak
					FontFace = Theme.Bold,
					LayoutOrder = 1,
					Size = UDim2.new(1, 0, 0, 20),
					Text = item.Name,
				}),
				text,
			}),
			button.Instance,
		})
		if item.Currency then
			CurrencyIcon.Create(item.Currency, {
				AnchorPoint = Vector2.new(0, 0.5),
				Parent = card,
				Position = UDim2.new(0, 10, 0.5, 0),
				Size = UDim2.fromOffset(38, 38),
			})
		end
		table.insert(rows, { Item = item, Button = button, Text = text })
	end

	-- Paket yang dititipkan, diganti, atau titipan yang baru diserahkan.
	Remotes.Events.PurchaseNotice.OnClientEvent:Connect(function(data: any)
		if data.Status == "Held" then
			Toast.Show("Your pack is saved. It arrives automatically once your weekly limit or region check allows.")
		elseif data.Status == "Substituted" then
			Toast.Show(`This pack isn't available in your region. You got {Catalog.PetName(data.Pet)} instead.`)
		elseif data.Coins then
			Toast.Show(`Your saved pack arrived: +{Catalog.Number(data.Coins)} Coins`)
		elseif data.Shards then
			Toast.Show(`Your saved pack arrived: +{Catalog.Number(data.Shards)} Shards`)
		end
	end)
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, _productId, isPurchased)
		if userId == localPlayer.UserId and isPurchased then
			Toast.Show("Thank you! Your items are on the way.")
		end
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, wasPurchased)
		if player ~= localPlayer or not wasPurchased then
			return
		end
		for _, row in rows do
			if row.Item.InfoType == Enum.InfoType.GamePass and row.Item.Id == passId then
				Toast.Show(`Thank you! {row.Item.Name} is now active.`)
			end
		end
	end)
	State.OnChanged(refresh)
	for _, attribute in Constants.PassAttributes do
		localPlayer:GetAttributeChangedSignal(attribute):Connect(refresh)
	end
	localPlayer:GetAttributeChangedSignal(PolicyAttributes.GachaRestricted):Connect(refresh)
	localPlayer:GetAttributeChangedSignal(PolicyAttributes.CurrencyAllowed):Connect(refresh)
	return window
end

return table.freeze(ShopPanel)
