--!strict
-- PlotWatering: cara menyiram petak langsung di map (prompt, klik, atau tap) beserta efek cipratannya.
-- Hanya muncul di petak yang butuh air. Server yang memutuskan hasilnya (WaterCrop di PlotService).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("RemotesBootstrap"))
local UI = script.Parent.Parent:WaitForChild("UI")
local Api = require(UI.Api)

local PROMPT_DISTANCE = 12 -- stud dari tengah petak; menjangkau sudutnya
local CLICK_DISTANCE = 32
local SPLASH_COUNT = 22
local SPLASH_COLOR = Color3.fromRGB(150, 214, 240)
local SPLASH_SOUND = "rbxasset://sounds/impact_water.mp3" -- bawaan Roblox

export type Watering = {
	SetNeedsWater: (needsWater: boolean, seedName: string) -> (),
	Splash: () -> (),
	Destroy: () -> (),
}

-- Satu pemutar untuk semua petak: kebun hanya milik satu pemain.
local audio = Instance.new("Folder")
audio.Name = "GardenAudio"
local player = Instance.new("AudioPlayer")
player.Asset = SPLASH_SOUND
player.Volume = 0.25
player.Parent = audio
local output = Instance.new("AudioDeviceOutput")
output.Parent = audio
local wire = Instance.new("Wire")
wire.SourceInstance = player
wire.TargetInstance = output
wire.Parent = audio
audio.Parent = workspace

local PlotWatering = {}

function PlotWatering.Attach(part: BasePart, index: number): Watering
	local attachment = Instance.new("Attachment")
	attachment.Name = "WaterPoint"
	attachment.Position = Vector3.new(0, part.Size.Y / 2 + 1.5, 0)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Water"
	prompt.MaxActivationDistance = PROMPT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = attachment

	local splash = Instance.new("ParticleEmitter")
	splash.Enabled = false -- hanya lewat Emit
	splash.Color = ColorSequence.new(SPLASH_COLOR)
	splash.Lifetime = NumberRange.new(0.4, 0.7)
	splash.Size = NumberSequence.new(1, 0.3)
	splash.Speed = NumberRange.new(7, 11)
	splash.SpreadAngle = Vector2.new(50, 50)
	splash.Acceleration = Vector3.new(0, -40, 0)
	splash.Parent = attachment
	attachment.Parent = part

	local click = Instance.new("ClickDetector")
	click.MaxActivationDistance = CLICK_DISTANCE

	local pending = false -- satu permintaan per petak
	local function water()
		if pending or not prompt.Enabled then
			return
		end
		pending = true
		Api.Call(Remotes.Functions.WaterCrop, index)
		pending = false
	end
	prompt.Triggered:Connect(water)
	click.MouseClick:Connect(water)

	return {
		SetNeedsWater = function(needsWater, seedName)
			prompt.Enabled = needsWater
			prompt.ObjectText = seedName
			click.Parent = if needsWater then part else nil
		end,
		Splash = function()
			splash:Emit(SPLASH_COUNT)
			player.TimePosition = 0
			player:Play()
		end,
		Destroy = function()
			attachment:Destroy()
			click:Destroy()
		end,
	}
end

return table.freeze(PlotWatering)
