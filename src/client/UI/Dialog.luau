--!strict
-- Dialog: jendela konfirmasi dan hasil pet di tengah layar.

local Catalog = require(script.Parent.Catalog)
local Kit = require(script.Parent.Kit)
local Theme = require(script.Parent.Theme)

export type Options = {
	Title: string,
	Text: string,
	ConfirmText: string,
	ConfirmColor: Color3?,
	CancelText: string?, -- nil = hanya satu tombol
	SpeciesId: string?, -- menampilkan pet di atas teks
}

local root: Instance? = nil
local closeCurrent: ((result: boolean) -> ())? = nil

local Dialog = {}

function Dialog.Mount(parent: Instance)
	root = parent
end

-- Yield sampai pemain memilih. true jika tombol konfirmasi ditekan.
function Dialog.Ask(options: Options): boolean
	if closeCurrent then
		closeCurrent(false)
	end
	local thread = coroutine.running()
	local overlay: TextButton
	local closed = false
	local function close(result: boolean)
		if closed then
			return
		end
		closed = true
		if closeCurrent == close then
			closeCurrent = nil
		end
		overlay:Destroy()
		task.spawn(thread, result)
	end

	local species = if options.SpeciesId then Catalog.Species[options.SpeciesId] else nil
	local buttons: Frame = Kit.Create("Frame", {
		BackgroundTransparency = 1,
		LayoutOrder = 5,
		Size = UDim2.new(1, 0, 0, 44),
	}, {
		Kit.List(12, {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
		}),
	})
	if options.CancelText then
		Kit.Button(options.CancelText, Theme.Card, {
			LayoutOrder = 1,
			Parent = buttons,
			Size = UDim2.new(0.5, -6, 1, 0),
		}, function()
			task.defer(close, false)
		end)
	end
	Kit.Button(options.ConfirmText, options.ConfirmColor or Theme.Sage, {
		LayoutOrder = 2,
		Parent = buttons,
		Size = UDim2.new(0.5, -6, 1, 0),
	}, function()
		task.defer(close, true)
	end)

	local box: Frame = Kit.Create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.Panel,
		BorderSizePixel = 0,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0.9, 0, 0, 0),
	}, {
		Kit.Corner(16),
		Kit.Stroke(Theme.WoodDark, 2),
		Kit.Padding(18, 18),
		Kit.Create("UISizeConstraint", { MaxSize = Vector2.new(380, math.huge) }),
		Kit.List(12, { HorizontalAlignment = Enum.HorizontalAlignment.Center }),
		Kit.Label({
			AutomaticSize = Enum.AutomaticSize.Y,
			FontFace = Theme.Title,
			LayoutOrder = 1,
			Size = UDim2.new(1, 0, 0, 0),
			Text = options.Title,
			TextSize = 22,
			TextXAlignment = Enum.TextXAlignment.Center,
		}),
		Kit.Label({
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = 4,
			Size = UDim2.new(1, 0, 0, 0),
			Text = options.Text,
			TextXAlignment = Enum.TextXAlignment.Center,
		}),
		buttons,
	})
	if species then
		Kit.PetOrb(species.DisplayName, species.TierId, {
			LayoutOrder = 2,
			Parent = box,
			Size = UDim2.fromOffset(72, 72),
			TextSize = 34,
		})
		Kit.TierChip(species.TierId, { LayoutOrder = 3, Parent = box, Size = UDim2.fromOffset(120, 24) })
	end

	overlay = Kit.Create("TextButton", {
		Name = "Dialog",
		AutoButtonColor = false,
		BackgroundColor3 = Theme.Text,
		BackgroundTransparency = 0.5,
		BorderSizePixel = 0,
		Modal = true,
		Parent = root,
		Selectable = false,
		Size = UDim2.fromScale(1, 1),
		Text = "",
	}, { box })
	closeCurrent = close
	return coroutine.yield()
end

return table.freeze(Dialog)
