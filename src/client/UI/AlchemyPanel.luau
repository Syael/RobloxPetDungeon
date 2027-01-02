--!strict
-- AlchemyPanel: ramuan Vespera dan sisa waktunya, serta jalan pintas ke tab Fuse.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PotionCatalog = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("PotionCatalog"))
local Remotes = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("RemotesBootstrap"))
local Api = require(script.Parent.Api)
local CardList = require(script.Parent.CardList)
local Catalog = require(script.Parent.Catalog)
local CurrencyIcon = require(script.Parent.CurrencyIcon)
local State = require(script.Parent.State)
local Toast = require(script.Parent.Toast)
local Window = require(script.Parent.Window)

local AlchemyPanel = {}

function AlchemyPanel.Create(parent: Instance, openFuse: () -> ()): Window.Window
	local window: Window.Window
	local cards: { [string]: CardList.Card } = {}
	local costIcons: { [string]: ImageLabel } = {}
	local isTicking = false -- pengulangan refresh sedang berjalan

	local function refresh()
		local profile = State.Get()
		if not profile or not window.IsOpen() then
			return
		end
		for _, potion in PotionCatalog.Potions do
			local card = cards[potion.Id]
			local remaining = PotionCatalog.GetRemaining(profile.Buffs, potion.Id, workspace:GetServerTimeNow())
			local isFull = remaining + potion.DurationSec > potion.MaxStackSec
			card.Text.Text = `{potion.Description}\nLasts {Catalog.Duration(potion.DurationSec)}`
				.. (if remaining > 0 then ` · Active: {Catalog.Duration(remaining)} left` else "")
			card.Button.SetText(if isFull then "Max Time" else `{Catalog.Number(potion.CostCoins)}\nCoins`)
			costIcons[potion.Id].Visible = not isFull
			card.Button.SetEnabled(not isFull and profile.Coins >= potion.CostCoins)
		end
	end

	window = Window.Create(parent, "Alchemy Shop", function()
		refresh()
		if isTicking then
			return -- dibuka lagi saat pengulangan sebelumnya masih berjalan
		end
		isTicking = true
		task.spawn(function()
			while window.IsOpen() do
				task.wait(1)
				refresh()
			end
			isTicking = false
		end)
	end)
	local list = CardList.Create(window.Body)
	for _, potion in PotionCatalog.Potions do
		local card = CardList.Add(list, potion.DisplayName, potion.Order, function()
			if Api.Call(Remotes.Functions.BuyPotion, potion.Id) then
				Toast.Show(`{potion.DisplayName} is active!`)
			end
		end)
		cards[potion.Id] = card
		costIcons[potion.Id] = CurrencyIcon.Create("Coins", {
			AnchorPoint = Vector2.new(0, 0.5),
			Parent = card.Button.Instance,
			Position = UDim2.new(0, 6, 0.5, 0),
			Size = UDim2.fromOffset(20, 20),
		})
	end
	local fuse = CardList.Add(list, "Pet Fusion", #PotionCatalog.Potions + 1, openFuse)
	fuse.Text.Text = "Combine your pets into a stronger one."
	fuse.Button.SetText("Open")

	State.OnChanged(refresh)
	return window
end

return table.freeze(AlchemyPanel)
