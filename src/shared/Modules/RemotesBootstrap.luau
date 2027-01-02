--!strict
-- RemotesBootstrap: satu-satunya tempat mendefinisikan RemoteEvent dan RemoteFunction.
-- Server membuat remote saat modul pertama kali di-require, client menunggu sampai tersedia.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Bentuk balasan standar untuk semua RemoteFunction.
export type Result = {
	Ok: boolean,
	Error: string?,
	Data: any?,
}

local FOLDER_NAME = "Remotes"
local isServer = RunService:IsServer()

local folder: Instance
if isServer then
	folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
else
	folder = ReplicatedStorage:WaitForChild(FOLDER_NAME)
end

local function getEvent(name: string): RemoteEvent
	if not isServer then
		return folder:WaitForChild(name) :: RemoteEvent
	end
	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = folder
	return remote
end

local function getFunction(name: string): RemoteFunction
	if not isServer then
		return folder:WaitForChild(name) :: RemoteFunction
	end
	local remote = Instance.new("RemoteFunction")
	remote.Name = name
	remote.Parent = folder
	return remote
end

local Remotes = {
	-- Server -> client
	Events = {
		ProfileUpdated = getEvent("ProfileUpdated"),
		DungeonStateChanged = getEvent("DungeonStateChanged"),
		TradeStateChanged = getEvent("TradeStateChanged"),
		PurchaseNotice = getEvent("PurchaseNotice"),
	},
	-- Client -> server, selalu membalas Result
	Functions = {
		GetProfile = getFunction("GetProfile"),
		SetPreference = getFunction("SetPreference"),
		RollGacha = getFunction("RollGacha"),
		FusePets = getFunction("FusePets"),
		ConvertPet = getFunction("ConvertPet"),
		SellPet = getFunction("SellPet"),
		PlantCrop = getFunction("PlantCrop"),
		HarvestCrop = getFunction("HarvestCrop"),
		UseSpeedup = getFunction("UseSpeedup"),
		WaterCrop = getFunction("WaterCrop"),
		GetPlotState = getFunction("GetPlotState"),
		EnterDungeon = getFunction("EnterDungeon"),
		ClearFloor = getFunction("ClearFloor"),
		LeaveDungeon = getFunction("LeaveDungeon"),
		GetDungeonState = getFunction("GetDungeonState"),
		PetAttackTick = getFunction("PetAttackTick"),
		SetParty = getFunction("SetParty"),
		RequestTrade = getFunction("RequestTrade"),
		RespondTrade = getFunction("RespondTrade"),
		SetTradeOffer = getFunction("SetTradeOffer"),
		ConfirmTrade = getFunction("ConfirmTrade"),
		CancelTrade = getFunction("CancelTrade"),
		PromptPurchase = getFunction("PromptPurchase"),
		AcceptQuest = getFunction("AcceptQuest"),
		ClaimQuest = getFunction("ClaimQuest"),
		TurnInPets = getFunction("TurnInPets"),
		ClaimLogin = getFunction("ClaimLogin"),
		BuyPotion = getFunction("BuyPotion"),
		TravelToArea = getFunction("TravelToArea"),
		BuyHomeTier = getFunction("BuyHomeTier"),
		SetHomeStyle = getFunction("SetHomeStyle"),
	},
}

-- Dipasang terakhir supaya client tidak melihat folder yang belum lengkap.
if isServer then
	folder.Parent = ReplicatedStorage
end

return Remotes
