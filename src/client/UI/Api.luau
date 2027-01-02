--!strict
-- Api: memanggil RemoteFunction dan menampilkan pesan gagal yang mudah dibaca.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("RemotesBootstrap"))
local Toast = require(script.Parent.Toast)

local MESSAGES: { [string]: string } = {
	RateLimited = "Too fast! Try again in a moment.",
	ProfileNotLoaded = "Your data is still loading.",
	InDungeon = "You can't do that inside a dungeon.",
	InsufficientCoins = "Not enough Coins.",
	InsufficientShards = "Not enough Shards.",
	InsufficientEssence = "Not enough Essence.",
	InsufficientMaterials = "Not enough Essence or Shards.",
	PetNotOwned = "That pet is no longer available.",
	PlotOccupied = "Something is already growing there.",
	PlotEmpty = "This plot is empty.",
	NotReady = "Not ready to harvest yet.",
	RitualActive = "You can only grow one ritual at a time.",
	SeedLocked = "This seed is only for new players or when you have no pets.",
	TierNotSellable = "That tier can't be sold.",
	PetNotSellable = "This pet can't be sold.",
	WeeklyEssenceLimit = "You reached this week's Essence limit. Convert this pet after the reset.",
	InventoryFull = "Your pet inventory is full. Sell, convert or fuse some pets first.",
	PetInTeam = "Remove this pet from your team first.",
	LastPets = "You need to keep at least 3 pets.",
	DailyCoinLimit = "Today's full-rate Coins are almost used up. Sell this pet after the reset.",
	RitualNotReady = "This ritual still needs more weather.",
	AlreadyReady = "This plant is already ready.",
	AlreadyWet = "This plot is already watered.",
	SeedFloorLocked = "Reach a higher Dungeon floor to plant this seed.",
	WeeklySeedLimit = "Weekly limit reached for this seed.",
	RitualSeed = "A ritual plant can't be sped up.",
	ChronoLimitReached = "No Chrono Dew uses left on this plant.",
	GachaRestricted = "Gacha is not available in your region.",
	TooFarFromGarden = "You're too far from your garden. Use the Map to get there.",
	TooFarAway = "Move closer first.",
	-- Quest, login, dan Alchemy
	LoginAlreadyClaimed = "You already claimed today's gift.",
	QuestNotAvailable = "You already have this quest.",
	WrongPetTier = "One of these pets doesn't fit this quest.",
	MarketClosed = "The market isn't open yet.",
	MarketHold = "You bought this pet recently, so you can't sell it on the market yet.",
	PriceChanged = "The market price just changed. Check it and try again.",
	WeeklySellLimit = "You reached this week's market sales limit for this tier.",
	WeeklyProceedsLimit = "This sale would pass your weekly market earnings limit.",
	WeeklyBuyLimit = "You reached this week's market purchase limit for this tier.",
	QuestNotComplete = "This quest isn't finished yet.",
	BuffLimit = "You can't stack this potion any longer.",
	-- Rumah
	HomeClosed = "Home upgrades aren't open yet.",
	HomeUnavailable = "This home isn't ready yet.",
	HomeTierLocked = "Get the previous home first.",
	-- Teleport antar area
	TravelCooldown = "Wait a moment before traveling again.",
	NeedMorePets = "You need more pets to enter.",
	AreaUnavailable = "This area isn't open yet.",
	AlreadyThere = "You're already there.",
	NotInHub = "Return to the Hub first.",
	TravelFailed = "Couldn't travel there. Try again.",
	NotAlive = "Wait until you respawn.",
	-- Trade
	TradeRestricted = "Trading is not available in your region.",
	InvalidTarget = "That player is not here anymore.",
	InTrade = "Finish your current trade first.",
	PartnerUnavailable = "That player can't trade right now.",
	RequestPending = "You already sent a trade request.",
	RequestCooldown = "Wait a moment before asking that player again.",
	TradeCooldown = "Wait a moment before your next trade.",
	TradeFloorLocked = "Reach Dungeon Floor 5 to unlock trading.",
	TradeAccountTooNew = "Your Roblox account must be at least 7 days old to trade.",
	MythicTradeLimit = "You can't receive that many Mythic pets this week.",
	PartnerMythicTradeLimit = "That player can't receive that many Mythic pets this week.",
	PartnerInventoryFull = "That player's pet inventory is full.",
	ConfirmLocked = "The offer just changed. Check it before you confirm.",
	RequestNotFound = "That trade request has expired.",
	NotInTrade = "That trade is already over.",
	OfferChanged = "The offer changed. Check it and confirm again.",
	TradeExecuting = "The trade is being completed.",
	EmptyOffer = "Add at least one pet to the trade.",
	TierNotTradable = "That tier can't be traded.",
	PetUntradable = "This pet can't be traded.",
	-- Dungeon
	TooFarFromGate = "Move closer to the Dungeon Gate first.",
	NotInDungeon = "You're not in a dungeon.",
	InvalidRun = "This run has ended. Leave and enter again.",
	ReentryCooldown = "Wait a moment before entering again.",
	EnemiesRemaining = "Defeat every wave first.",
	NoFighters = "You need at least one pet that can fight.",
	PetCannotFight = "That pet can't fight.",
	TooFast = "This floor can't be cleared yet.",
	Busy = "Still working on your last request.",
	-- Topup
	ProductUnavailable = "This item isn't for sale yet.",
	PurchaseInProgress = "Finish your current purchase first.",
	PlotTierLocked = "Buy the previous plot expansion first.",
	PlotTierOwned = "You already have this expansion.",
	WeeklyPackLimit = "You reached this week's limit for this pack.",
	PurchaseRestricted = "This pack is not available in your region.",
	PolicyUnknown = "Couldn't check availability yet. Try again in a moment.",
	AlreadyOwned = "You already own this.",
	PromptFailed = "Couldn't open the purchase window. Try again.",
	ConnectionFailed = "Couldn't reach the server. Try again.",
}

-- Gagal yang pesannya sudah ditampilkan lewat event TradeStateChanged.
local SILENT: { [string]: boolean } = { SaveFailed = true, TradePending = true }

local Api = {}

local function request(remote: RemoteFunction, ...: any): Remotes.Result
	local ok, response = pcall(remote.InvokeServer, remote, ...)
	return if ok and type(response) == "table" then response :: any else { Ok = false, Error = "ConnectionFailed" }
end

-- Yield. Seperti Call, tetapi tanpa pesan gagal. Untuk aksi otomatis yang sering dikirim.
function Api.CallQuietly(remote: RemoteFunction, ...: any): any?
	local result = request(remote, ...)
	return if result.Ok then result.Data else nil
end

-- Yield. Mengembalikan Data jika berhasil, atau true jika server tidak mengirim Data. Jika gagal, menampilkan pesan dan mengembalikan nil.
function Api.Call(remote: RemoteFunction, ...: any): any?
	local result = request(remote, ...)
	if result.Ok then
		return if result.Data == nil then true else result.Data
	end
	local reason = result.Error or ""
	if not SILENT[reason] then
		Toast.Error(MESSAGES[reason] or "Something went wrong. Try again.")
	end
	return nil
end

return table.freeze(Api)
