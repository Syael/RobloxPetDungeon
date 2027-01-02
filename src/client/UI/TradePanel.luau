--!strict
-- TradePanel: ajakan trade, daftar pemain, dan sesi trade yang sedang berjalan.
-- Isi tawaran yang ditampilkan selalu berasal dari server (TradeStateChanged).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("Constants"))
local Remotes = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("RemotesBootstrap"))
local Api = require(script.Parent.Api)
local Catalog = require(script.Parent.Catalog)
local Kit = require(script.Parent.Kit)
local PetGrid = require(script.Parent.PetGrid)
local State = require(script.Parent.State)
local Theme = require(script.Parent.Theme)
local Toast = require(script.Parent.Toast)
local Window = require(script.Parent.Window)

local OFFER_INTERVAL = 0.35 -- sedikit di atas batas SetTradeOffer di TradeService
local FOOTER_HEIGHT = 56
local TAB_HEIGHT = 38

type Session = {
	PartnerUserId: number,
	Version: number,
	ConfirmLockSec: number, -- sisa kunci Confirm saat state dikirim
	YourOffer: { State.Pet },
	PartnerOffer: { State.Pet },
	YouConfirmed: boolean,
	PartnerConfirmed: boolean,
}

type OfferColumn = {
	Instance: Frame,
	Set: (title: string, confirmed: boolean, pets: { State.Pet }) -> (),
}

local localPlayer = Players.LocalPlayer
local TRADE_RESTRICTED = Constants.PolicyAttributes.TradeRestricted

local function getName(userId: number): string
	local player = Players:GetPlayerByUserId(userId)
	return if player then player.DisplayName else "Player"
end

local function createOfferColumn(layoutOrder: number): OfferColumn
	local title = Kit.Label({
		FontFace = Theme.Bold,
		Position = UDim2.fromOffset(10, 6),
		Size = UDim2.new(1, -20, 0, 20),
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextWrapped = false,
	})
	local status = Kit.Label({
		Position = UDim2.fromOffset(10, 26),
		Size = UDim2.new(1, -20, 0, 18),
		TextSize = 14,
	})
	local rows: Frame = Kit.Create("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(10, 50),
		Size = UDim2.new(1, -20, 1, -56),
	}, { Kit.List(4) })
	local stroke = Kit.Stroke(Theme.Wood, 1.5)
	local items: { Instance } = {}
	local instance: Frame = Kit.Create("Frame", {
		BackgroundColor3 = Theme.Card,
		BorderSizePixel = 0,
		LayoutOrder = layoutOrder,
		Size = UDim2.new(0.5, -5, 1, 0),
	}, { Kit.Corner(12), stroke, title, status, rows })
	return {
		Instance = instance,
		Set = function(titleText, confirmed, pets)
			title.Text = titleText
			status.Text = if confirmed then "Confirmed" else "Choosing..."
			status.TextColor3 = if confirmed then Theme.Text else Theme.TextMuted
			stroke.Thickness = if confirmed then 3 else 1.5
			instance.BackgroundColor3 = if confirmed then Theme.Sage else Theme.Card
			for _, item in items do
				item:Destroy()
			end
			table.clear(items)
			for index, pet in pets do
				-- Warna tier dan nama tier selalu ikut ditampilkan, supaya pet tidak tertukar.
				table.insert(
					items,
					Kit.TierChip(pet.TierId, {
						LayoutOrder = index,
						Parent = rows,
						Size = UDim2.new(1, 0, 0, 36),
						Text = `{Catalog.PetName(pet)}\n{Catalog.TierName(pet.TierId)}`,
						TextWrapped = true,
					})
				)
			end
			if #pets == 0 then
				table.insert(
					items,
					Kit.Label({
						Parent = rows,
						Size = UDim2.new(1, 0, 0, 24),
						Text = "No pets yet",
						TextColor3 = Theme.TextMuted,
						TextSize = 14,
					})
				)
			end
		end,
	}
end

-- Semua syarat trade yang belum dipenuhi, atau nil jika sudah boleh. Server memeriksanya lagi.
local function getLockText(): string?
	if localPlayer:GetAttribute(TRADE_RESTRICTED) == true then
		return "Trading is not available in your region."
	end
	local reasons: { string } = {}
	local profile = State.Get()
	if profile and profile.HighestFloor < Constants.TradeMinFloor then
		table.insert(reasons, `Reach Dungeon Floor {Constants.TradeMinFloor} to unlock trading.`)
	end
	if localPlayer.AccountAge < Constants.TradeMinAccountAge then
		table.insert(reasons, `Your Roblox account must be at least {Constants.TradeMinAccountAge} days old to trade.`)
	end
	return if #reasons > 0 then table.concat(reasons, "\n") else nil
end

local TradePanel = {}

-- onRequestCount dipanggil saat jumlah ajakan masuk berubah.
function TradePanel.Create(parent: Instance, onRequestCount: (count: number) -> ()): Window.Window
	local window: Window.Window
	local refresh: () -> ()

	local session: Session? = nil
	local incoming: { [number]: number } = {} -- UserId pengirim -> os.clock() saat ajakan kedaluwarsa
	local outgoing: { UserId: number }? = nil
	local activeTab = "Offers"

	-- Pet yang dipilih pemain. Dikirim bertahap karena server membatasi frekuensinya.
	local picked: { string } = {}
	local isDirty, isSending = false, false
	local confirmableAt = 0 -- os.clock(); Confirm terkunci sebentar setiap kali tawaran berubah
	local shownLockText: string? = nil

	window = Window.Create(parent, "Trade", function()
		refresh()
	end)

	local function setIncoming(userId: number, expiresAt: number?)
		incoming[userId] = expiresAt :: any
		local count = 0
		for _ in incoming do
			count += 1
		end
		onRequestCount(count)
		refresh()
	end

	local function usePetsFromServer()
		picked = {}
		if session then
			for _, pet in session.YourOffer do
				table.insert(picked, pet.Id)
			end
		end
	end

	local function sendOffer()
		isDirty = true
		if isSending then
			return
		end
		isSending = true
		while isDirty and session do
			isDirty = false
			local ok = Api.Call(Remotes.Functions.SetTradeOffer, table.clone(picked))
			task.wait(OFFER_INTERVAL)
			if not ok and not isDirty then
				usePetsFromServer()
			end
		end
		isDirty = false
		isSending = false
		refresh()
	end

	-- Lobi: ajakan masuk lalu pemain lain di server
	local lobbyPage = Kit.Scroll({ Parent = window.Body, Size = UDim2.fromScale(1, 1) }, { Kit.List(8), Kit.Padding(2, 2) })
	local lobbyRows: { Instance } = {}

	local function addLobbyRow(layoutOrder: number, title: string, note: string, buttons: { Kit.Button })
		local row = Kit.Create("Frame", {
			BackgroundColor3 = Theme.Card,
			BorderSizePixel = 0,
			LayoutOrder = layoutOrder,
			Parent = lobbyPage,
			Size = UDim2.new(1, -10, 0, 58),
		}, {
			Kit.Corner(12),
			Kit.Stroke(Theme.Wood, 1.5),
			Kit.Label({
				FontFace = Theme.Bold,
				Position = UDim2.fromOffset(12, 8),
				Size = UDim2.new(1, -24 - #buttons * 88, 0, 20),
				Text = title,
				TextTruncate = Enum.TextTruncate.AtEnd,
				TextWrapped = false,
			}),
			Kit.Label({
				Position = UDim2.fromOffset(12, 30),
				Size = UDim2.new(1, -24 - #buttons * 88, 0, 18),
				Text = note,
				TextColor3 = Theme.TextMuted,
				TextSize = 14,
				TextTruncate = Enum.TextTruncate.AtEnd,
				TextWrapped = false,
			}),
		})
		for index, button in buttons do
			button.Instance.AnchorPoint = Vector2.new(1, 0.5)
			button.Instance.Position = UDim2.new(1, -10 - (#buttons - index) * 88, 0.5, 0)
			button.Instance.Size = UDim2.fromOffset(80, 38)
			button.Instance.Parent = row
		end
		table.insert(lobbyRows, row)
	end

	local function respond(userId: number, accepted: boolean)
		if Api.Call(Remotes.Functions.RespondTrade, userId, accepted) then
			setIncoming(userId, nil)
		end
	end

	local function sendRequest(userId: number)
		local request = { UserId = userId }
		outgoing = request
		refresh()
		if not Api.Call(Remotes.Functions.RequestTrade, userId) then
			if outgoing == request then
				outgoing = nil
			end
			refresh()
			return
		end
		task.delay(Constants.TradeRequestTimeoutSec, function()
			if outgoing == request then
				outgoing = nil
				Toast.Show(`{getName(userId)} didn't answer your trade request.`, Theme.Card)
				refresh()
			end
		end)
	end

	local function cancelRequest()
		Api.Call(Remotes.Functions.CancelTrade)
		if not session then
			outgoing = nil
		end
		refresh()
	end

	local function refreshLobby()
		for _, row in lobbyRows do
			row:Destroy()
		end
		table.clear(lobbyRows)
		for userId in incoming do
			addLobbyRow(1, getName(userId), "Wants to trade", {
				Kit.Button("Decline", Theme.Clay, {}, function()
					respond(userId, false)
				end),
				Kit.Button("Accept", Theme.Sage, {}, function()
					respond(userId, true)
				end),
			})
		end
		local waitingId = if outgoing then outgoing.UserId else nil
		local lockText = getLockText()
		shownLockText = lockText
		local players = if lockText then {} else Players:GetPlayers()
		table.sort(players, function(a: Player, b: Player): boolean
			return string.lower(a.DisplayName) < string.lower(b.DisplayName)
		end)
		for index, player in players do
			if player == localPlayer or incoming[player.UserId] then
				continue
			end
			if waitingId == player.UserId then
				addLobbyRow(1 + index, player.DisplayName, "Waiting for an answer...", {
					Kit.Button("Cancel", Theme.Clay, {}, cancelRequest),
				})
			else
				local ask = Kit.Button("Ask", Theme.Sage, {}, function()
					sendRequest(player.UserId)
				end)
				ask.SetEnabled(waitingId == nil)
				addLobbyRow(1 + index, player.DisplayName, `@{player.Name}`, { ask })
			end
		end
		if #lobbyRows == 0 then
			table.insert(
				lobbyRows,
				Kit.Label({
					Parent = lobbyPage,
					Size = UDim2.new(1, -10, 0, 80),
					Text = lockText or "No one else is here to trade with yet.",
					TextColor3 = Theme.TextMuted,
					TextXAlignment = Enum.TextXAlignment.Center,
				})
			)
		end
	end

	-- Sesi trade
	local sessionPage: Frame = Kit.Create("Frame", {
		Name = "Session",
		BackgroundTransparency = 1,
		Parent = window.Body,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
	})
	local tabRow = Kit.Create("Frame", {
		BackgroundTransparency = 1,
		Parent = sessionPage,
		Size = UDim2.new(1, 0, 0, TAB_HEIGHT),
	}, { Kit.List(8, { FillDirection = Enum.FillDirection.Horizontal }) })
	local function createTab(name: string, layoutOrder: number): Kit.Button
		return Kit.Button(name, Theme.Card, {
			LayoutOrder = layoutOrder,
			Parent = tabRow,
			Size = UDim2.new(0.5, -4, 1, 0),
		}, function()
			activeTab = name
			refresh()
		end)
	end
	local offersTab, petsTab = createTab("Offers", 1), createTab("Pets", 2)

	local pageProps = {
		Position = UDim2.fromOffset(0, TAB_HEIGHT + 8),
		Size = UDim2.new(1, 0, 1, -TAB_HEIGHT - 8 - FOOTER_HEIGHT),
	}
	local yours, theirs = createOfferColumn(1), createOfferColumn(2)
	local offersPage = Kit.Scroll({
		Parent = sessionPage,
		Position = pageProps.Position,
		Size = pageProps.Size,
	}, {
		Kit.Padding(2, 2),
		Kit.Create("Frame", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, -10, 0, 56 + Constants.MAX_TRADE_PETS * 40),
		}, {
			Kit.List(10, { FillDirection = Enum.FillDirection.Horizontal }),
			yours.Instance,
			theirs.Instance,
		}),
	})
	local petsPage: Frame = Kit.Create("Frame", {
		BackgroundTransparency = 1,
		Parent = sessionPage,
		Position = pageProps.Position,
		Size = pageProps.Size,
	})
	local grid = PetGrid.Create(petsPage, "You have no pets that can be traded.", {
		Size = UDim2.fromScale(1, 1),
	}, function(petId)
		local index = table.find(picked, petId)
		if index then
			table.remove(picked, index)
		elseif #picked < Constants.MAX_TRADE_PETS then
			table.insert(picked, petId)
		else
			Toast.Error(`You can offer up to {Constants.MAX_TRADE_PETS} pets.`)
			return
		end
		refresh()
		sendOffer()
	end)

	Kit.Button("Cancel Trade", Theme.Clay, {
		AnchorPoint = Vector2.new(0, 1),
		Parent = sessionPage,
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(0.5, -5, 0, FOOTER_HEIGHT - 10),
	}, function()
		Api.Call(Remotes.Functions.CancelTrade)
	end)
	local isConfirming = false
	local confirm = Kit.Button("Confirm", Theme.Sage, {
		AnchorPoint = Vector2.new(1, 1),
		Parent = sessionPage,
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.new(0.5, -5, 0, FOOTER_HEIGHT - 10),
	}, function()
		if not session then
			return
		end
		local version = session.Version
		isConfirming = true
		refresh()
		Api.Call(Remotes.Functions.ConfirmTrade, version)
		isConfirming = false
		refresh()
	end)

	local function refreshSession(current: Session)
		local isOffers = activeTab == "Offers"
		offersPage.Visible = isOffers
		petsPage.Visible = not isOffers
		offersTab.SetColor(if isOffers then Theme.Gold else Theme.Card)
		petsTab.SetColor(if isOffers then Theme.Card else Theme.Gold)
		petsTab.SetText(`My Pets ({#picked}/{Constants.MAX_TRADE_PETS})`)

		yours.Set("You", current.YouConfirmed, current.YourOffer)
		theirs.Set(getName(current.PartnerUserId), current.PartnerConfirmed, current.PartnerOffer)
		local profile = State.Get()
		if profile and not isOffers then
			local selected: { [string]: boolean } = {}
			for _, petId in picked do
				selected[petId] = true
			end
			grid.Refresh(profile, function(pet)
				return Constants.TradableTiers[pet.TierId] == true and not pet.Untradable
			end, selected)
		end

		local isEmpty = #current.YourOffer + #current.PartnerOffer == 0
		local lockLeft = math.ceil(confirmableAt - os.clock())
		-- Tidak bisa konfirmasi selama tawaran yang terlihat belum sama dengan yang ada di server.
		confirm.SetEnabled(not (current.YouConfirmed or isConfirming or isEmpty or isDirty or isSending or lockLeft > 0))
		confirm.SetText(
			if isConfirming
				then "Confirming..."
				elseif current.YouConfirmed then "Waiting for partner"
				elseif isDirty or isSending then "Updating..."
				elseif lockLeft > 0 and not isEmpty then `Confirm ({lockLeft})`
				else "Confirm"
		)
	end

	refresh = function()
		if not window.IsOpen() then
			return
		end
		lobbyPage.Visible = session == nil
		sessionPage.Visible = session ~= nil
		if session then
			refreshSession(session)
		else
			refreshLobby()
		end
	end

	-- Memperbarui hitung mundur di tombol Confirm sampai kuncinya terbuka atau tawaran berubah lagi.
	local function runConfirmCountdown(unlockAt: number)
		while session and confirmableAt == unlockAt and os.clock() < unlockAt do
			local left = unlockAt - os.clock()
			task.wait(left - math.ceil(left) + 1)
			refresh()
		end
	end

	local function endSession(text: string, isError: boolean)
		session = nil
		picked = {}
		isDirty = false
		if isError then
			Toast.Error(text)
		else
			Toast.Show(text)
		end
		refresh()
	end

	Remotes.Events.TradeStateChanged.OnClientEvent:Connect(function(state: any)
		local partnerId: number = state.PartnerUserId
		local partnerName = getName(partnerId)
		if state.Status == "Requested" then
			local expiresAt = os.clock() + state.TimeoutSec
			setIncoming(partnerId, expiresAt)
			Toast.Show(`{partnerName} wants to trade with you!`, Theme.Gold)
			task.delay(state.TimeoutSec, function()
				if incoming[partnerId] == expiresAt then
					setIncoming(partnerId, nil)
				end
			end)
		elseif state.Status == "Active" then
			local isNew = session == nil
			session = state
			if isNew or state.ConfirmLockSec > 0 then
				confirmableAt = os.clock() + state.ConfirmLockSec
				task.spawn(runConfirmCountdown, confirmableAt)
			end
			if isNew then
				outgoing = nil
				activeTab = "Offers"
				setIncoming(partnerId, nil)
			end
			if not isDirty and not isSending then
				usePetsFromServer()
			end
			if isNew then
				window.Open()
			else
				refresh()
			end
		elseif state.Status == "Declined" then
			outgoing = nil
			Toast.Show(`{partnerName} declined your trade request.`, Theme.Card)
			refresh()
		elseif state.Status == "Completed" then
			endSession("Trade complete!", false)
		elseif state.Status == "Failed" then
			endSession("The trade couldn't be saved. All pets were returned.", true)
		elseif state.Status == "Pending" then
			endSession("The trade is still being saved. Your pets will arrive soon.", true)
		elseif session and session.PartnerUserId == partnerId then
			endSession("The trade was cancelled.", true)
		else
			setIncoming(partnerId, nil) -- pengirim menarik ajakannya
		end
	end)

	localPlayer:GetAttributeChangedSignal(TRADE_RESTRICTED):Connect(function()
		refresh()
	end)
	Players.PlayerAdded:Connect(function()
		refresh()
	end)
	Players.PlayerRemoving:Connect(function(player)
		if outgoing and outgoing.UserId == player.UserId then
			outgoing = nil
		end
		-- Ditunda supaya pemain yang keluar sudah tidak ada di GetPlayers.
		task.defer(setIncoming, player.UserId, nil)
	end)
	State.OnChanged(function()
		if session or shownLockText ~= getLockText() then
			refresh()
		end
	end)
	return window
end

return table.freeze(TradePanel)
