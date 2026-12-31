--!strict
-- Window: panel dengan judul dan tombol tutup. Hanya satu panel yang terbuka dalam satu waktu.

local Kit = require(script.Parent.Kit)
local Theme = require(script.Parent.Theme)

export type Window = {
	Body: Frame,
	IsOpen: () -> boolean,
	Open: () -> (),
	Close: () -> (),
	Toggle: () -> (),
}

local HEADER_HEIGHT = 48
local TOP_SPACE = 58 -- ruang untuk saldo di Hud, supaya tetap terlihat saat panel terbuka

local current: Window? = nil

local Window = {}

-- onOpen dipanggil setiap kali panel dibuka.
function Window.Create(parent: Instance, title: string, onOpen: () -> ()): Window
	local body: Frame = Kit.Create("Frame", {
		Name = "Body",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(14, HEADER_HEIGHT + 8),
		Size = UDim2.new(1, -28, 1, -HEADER_HEIGHT - 20),
	})
	local window: Window
	local close = Kit.Button("X", Theme.Clay, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(34, 34),
	}, function()
		window.Close()
	end)
	local area = Kit.Create("Frame", {
		Name = `{title} Area`,
		BackgroundTransparency = 1,
		Parent = parent,
		Position = UDim2.fromOffset(0, TOP_SPACE),
		Size = UDim2.new(1, 0, 1, -TOP_SPACE - 8),
	})
	local frame: Frame = Kit.Create("Frame", {
		Name = title,
		Active = true, -- klik di panel tidak tembus ke dunia game
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		Parent = area,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.94, 1),
		Visible = false,
	}, {
		Kit.Corner(16),
		Kit.Stroke(Theme.WoodDark, 2),
		Kit.Create("UIGradient", { Color = ColorSequence.new(Theme.Panel, Theme.PanelLow), Rotation = 90 }),
		Kit.Create("UISizeConstraint", { MaxSize = Vector2.new(720, 540) }),
		Kit.Create("Frame", {
			Name = "Header",
			BackgroundColor3 = Theme.Wood,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, HEADER_HEIGHT),
		}, {
			Kit.Corner(16),
			Kit.Shade(),
			Kit.Label({
				FontFace = Theme.Title,
				Position = UDim2.fromOffset(16, 0),
				Size = UDim2.new(1, -70, 1, 0),
				Text = title,
				TextSize = 22,
			}),
			close.Instance,
		}),
		body,
	})

	window = {
		Body = body,
		IsOpen = function()
			return frame.Visible
		end,
		Open = function()
			if current and current ~= window then
				current.Close()
			end
			current = window
			frame.Visible = true
			onOpen()
		end,
		Close = function()
			frame.Visible = false
			if current == window then
				current = nil
			end
		end,
		Toggle = function()
			if frame.Visible then
				window.Close()
			else
				window.Open()
			end
		end,
	}
	return window
end

return table.freeze(Window)
