--!strict
-- PlotInteraction: cara memakai petak langsung di map (prompt, klik, atau tap) beserta efek cipratan airnya.
-- Satu prompt per petak; aksinya mengikuti isi petak. Server yang memutuskan hasil dan memeriksa jarak (PlotService).

local UI = script.Parent.Parent:WaitForChild("UI")
local Toast = require(UI.Toast)

local PROMPT_DISTANCE = 12 -- stud dari tengah petak; menjangkau sudutnya
local CLICK_DISTANCE = 18 -- harus tetap dalam Constants.PlotRange dari tepi petak
local SPLASH_COUNT = 22
local SPLASH_COLOR = Color3.fromRGB(150, 214, 240)
local SPLASH_SOUND = "rbxasset://sounds/impact_water.mp3" -- bawaan Roblox

export type Action = "Locked" | "Choose" | "Plant" | "Water" | "Harvest" | "Details"
export type View = {
	Action: Action,
	Text: string, -- baris kecil di prompt: nama bibit dan sisa waktu
	HoldSec: number?, -- untuk bibit yang mahal, supaya tidak tertanam karena salah tekan
}
-- Diisi GardenPanel. Semua fungsi menerima nomor petak.
export type Controls = {
	IsBusy: () -> boolean, -- panel Garden sedang terbuka
	Choose: (index: number) -> (),
	Plant: (index: number) -> (),
	Water: (index: number) -> (),
	Harvest: (index: number) -> (),
	Details: (index: number) -> (),
}
export type Interaction = {
	SetView: (view: View) -> (),
	Splash: () -> (),
	Destroy: () -> (),
}

local ACTION_TEXTS: { [Action]: string } = {
	Locked = "",
	Choose = "Choose Seed",
	Plant = "Plant",
	Water = "Water",
	Harvest = "Harvest",
	Details = "Check",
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

local PlotInteraction = {}

function PlotInteraction.Attach(part: BasePart, index: number, controls: Controls): Interaction
	local attachment = Instance.new("Attachment")
	attachment.Name = "PlotPoint"
	attachment.Position = Vector3.new(0, part.Size.Y / 2 + 2, 0)

	local prompt = Instance.new("ProximityPrompt")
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
	click.Parent = part

	local action: Action = "Locked"
	local pending = false -- satu permintaan per petak
	local function run(wanted: Action)
		if pending or controls.IsBusy() then
			return
		elseif wanted == "Locked" then
			Toast.Error("This plot is locked. Get more plots in the Shop.")
			return
		end
		pending = true
		local ok, err = pcall((controls :: any)[wanted], index)
		pending = false
		if not ok then
			warn(`[PlotInteraction] {wanted} di petak {index} gagal: {err}`)
		end
	end
	prompt.Triggered:Connect(function()
		run(action)
	end)
	-- Klik di petak kosong selalu membuka daftar bibit, jadi bibit terpilih bisa diganti di tempat.
	click.MouseClick:Connect(function()
		run(if action == "Plant" then "Choose" else action)
	end)

	return {
		SetView = function(view)
			action = view.Action
			prompt.Enabled = action ~= "Locked"
			prompt.ActionText = ACTION_TEXTS[action]
			prompt.ObjectText = view.Text
			prompt.HoldDuration = view.HoldSec or 0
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

return table.freeze(PlotInteraction)
