--!strict
-- Toast: notifikasi singkat di bagian atas layar.

local Kit = require(script.Parent.Kit)
local Theme = require(script.Parent.Theme)

local DURATION = 3.5
local MAX_VISIBLE = 2

local container: Frame? = nil
local visible: { Instance } = {}
local order = 0

local Toast = {}

function Toast.Mount(parent: Instance)
	container = Kit.Create("Frame", {
		Name = "Toasts",
		AutomaticSize = Enum.AutomaticSize.Y, -- dengan tinggi 0, teks panjang tidak turun baris
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Parent = parent,
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.new(0.9, 0, 0, 0),
	}, {
		Kit.Create("UISizeConstraint", { MaxSize = Vector2.new(380, math.huge) }),
		Kit.List(6),
	})
end

local function remove(toast: Instance)
	local index = table.find(visible, toast)
	if index then
		table.remove(visible, index)
		toast:Destroy()
	end
end

-- color menjadi warna latar; default hijau sage.
function Toast.Show(text: string, color: Color3?)
	local background = color or Theme.Sage
	order += 1
	local toast = Kit.Label({
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = background,
		BackgroundTransparency = 0,
		FontFace = Theme.Bold,
		LayoutOrder = order,
		Parent = container,
		Size = UDim2.new(1, 0, 0, 0),
		Text = text,
		TextColor3 = Kit.TextOn(background),
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	Kit.Corner(10).Parent = toast
	Kit.Stroke(Theme.WoodDark, 1.5).Parent = toast
	Kit.Padding(8, 12).Parent = toast
	table.insert(visible, toast)
	if #visible > MAX_VISIBLE then
		remove(visible[1])
	end
	task.delay(DURATION, remove, toast)
end

function Toast.Error(text: string)
	Toast.Show(text, Theme.Clay)
end

return table.freeze(Toast)
