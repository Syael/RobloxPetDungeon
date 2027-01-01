--!strict
-- Kit: komponen dasar UI dengan gaya yang sama (label, tombol, panel, kartu pet, progress bar).

local Catalog = require(script.Parent.Catalog)
local Theme = require(script.Parent.Theme)

type Props = { [string]: any }

export type Button = {
	Instance: TextButton,
	SetEnabled: (enabled: boolean) -> (),
	SetText: (text: string) -> (),
	SetColor: (color: Color3) -> (),
}

export type PetCard = {
	Instance: TextButton,
	SetSelected: (selected: boolean) -> (),
}

export type Bar = {
	Instance: Frame,
	Set: (fraction: number) -> (),
}

-- Gambar unggahan berukuran 1024 x 1024 dengan margin kosong di sekelilingnya. X, Y, dan Size (piksel) adalah kotak
-- yang ditampilkan, supaya semua ikon tampak sama besar.
export type IconImage = { Id: number, X: number, Y: number, Size: number }

local Kit = {}

-- Parent dipasang terakhir, setelah semua properti dan anak siap.
function Kit.Create(className: string, props: Props, children: { Instance }?): any
	local instance = Instance.new(className :: any) :: any
	for key, value in props do
		if key ~= "Parent" then
			instance[key] = value
		end
	end
	for _, child in children or {} do
		child.Parent = instance
	end
	instance.Parent = props.Parent
	return instance
end

function Kit.Corner(radius: number): UICorner
	return Kit.Create("UICorner", { CornerRadius = UDim.new(0, radius) })
end

function Kit.Stroke(color: Color3, thickness: number): UIStroke
	return Kit.Create("UIStroke", {
		Color = color,
		Thickness = thickness,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

function Kit.Padding(vertical: number, horizontal: number): UIPadding
	return Kit.Create("UIPadding", {
		PaddingTop = UDim.new(0, vertical),
		PaddingBottom = UDim.new(0, vertical),
		PaddingLeft = UDim.new(0, horizontal),
		PaddingRight = UDim.new(0, horizontal),
	})
end

function Kit.List(padding: number, props: Props?): UIListLayout
	local list = Kit.Create("UIListLayout", {
		Padding = UDim.new(0, padding),
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
	for key, value in props or {} do
		list[key] = value
	end
	return list
end

-- Gradien halus dari atas ke bawah, dikalikan dengan warna latar.
function Kit.Shade(): UIGradient
	return Kit.Create("UIGradient", {
		Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(240, 234, 226)),
		Rotation = 90,
	})
end

local function luminance(color: Color3): number
	local function linear(channel: number): number
		return if channel <= 0.04045 then channel / 12.92 else ((channel + 0.055) / 1.055) ^ 2.4
	end
	return 0.2126 * linear(color.R) + 0.7152 * linear(color.G) + 0.0722 * linear(color.B)
end

-- Teks gelap atau putih, mana yang lebih kontras di atas warna latar.
function Kit.TextOn(background: Color3): Color3
	local level = luminance(background) + 0.05
	local onDark = 1.05 / level
	local onLight = level / (luminance(Theme.Text) + 0.05)
	return if onLight >= onDark then Theme.Text else Color3.new(1, 1, 1)
end

function Kit.Label(props: Props, children: { Instance }?): TextLabel
	local merged: Props = {
		BackgroundTransparency = 1,
		FontFace = Theme.Body,
		TextColor3 = Theme.Text,
		TextSize = 16,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
	}
	for key, value in props do
		merged[key] = value
	end
	return Kit.Create("TextLabel", merged, children)
end

-- image nil = gambar belum diunggah; lingkaran berwarna yang tampil.
function Kit.SetIcon(icon: ImageLabel, image: IconImage?, dotColor: Color3)
	icon.Image = if image then `rbxassetid://{image.Id}` else ""
	icon.ImageRectOffset = if image then Vector2.new(image.X, image.Y) else Vector2.zero
	icon.ImageRectSize = if image then Vector2.new(image.Size, image.Size) else Vector2.zero
	local dot = icon:FindFirstChild("Dot") :: Frame
	dot.BackgroundColor3 = dotColor
	dot.Visible = image == nil
end

-- Ikon bergambar dengan rasio 1:1 dan warna asli.
function Kit.Icon(image: IconImage?, dotColor: Color3, props: Props): ImageLabel
	local merged: Props = {
		BackgroundTransparency = 1,
		ImageColor3 = Color3.new(1, 1, 1), -- putih = warna asli gambar
		ScaleType = Enum.ScaleType.Fit,
	}
	for key, value in props do
		merged[key] = value
	end
	local icon: ImageLabel = Kit.Create("ImageLabel", merged, {
		Kit.Create("UIAspectRatioConstraint", { AspectRatio = 1 }),
		Kit.Create("Frame", {
			Name = "Dot",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BorderSizePixel = 0,
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.8, 0.8),
		}, {
			Kit.Create("UICorner", { CornerRadius = UDim.new(1, 0) }),
			Kit.Stroke(Theme.WoodDark, 1),
		}),
	})
	Kit.SetIcon(icon, image, dotColor)
	return icon
end

-- Klik berikutnya diabaikan selama onClick masih berjalan, jadi satu aksi tidak terkirim dua kali.
function Kit.Button(text: string, color: Color3, props: Props, onClick: () -> ()): Button
	local enabled, running = true, false
	local baseColor = color
	local merged: Props = {
		AutoButtonColor = true,
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		FontFace = Theme.Bold,
		Text = text,
		TextColor3 = Kit.TextOn(color),
		TextSize = 16,
		TextWrapped = true,
	}
	for key, value in props do
		merged[key] = value
	end
	local instance: TextButton =
		Kit.Create("TextButton", merged, { Kit.Corner(10), Kit.Stroke(Theme.WoodDark, 1.5), Kit.Shade() })

	local function render()
		instance.Active = enabled
		instance.AutoButtonColor = enabled
		instance.BackgroundColor3 = if enabled then baseColor else Theme.Disabled
		instance.TextColor3 = if enabled then Kit.TextOn(baseColor) else Theme.TextMuted
	end

	instance.Activated:Connect(function()
		if not enabled or running then
			return
		end
		running = true
		local ok, err = pcall(onClick)
		running = false
		if not ok then
			warn(`[UI] {err}`)
		end
	end)

	return {
		Instance = instance,
		SetEnabled = function(value: boolean)
			enabled = value
			render()
		end,
		SetText = function(value: string)
			instance.Text = value
		end,
		SetColor = function(value: Color3)
			baseColor = value
			render()
		end,
	}
end

function Kit.Bar(color: Color3, props: Props): Bar
	local fill: Frame = Kit.Create("Frame", {
		Name = "Fill",
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0, 1),
	}, { Kit.Corner(6) })
	local merged: Props = { BackgroundColor3 = Theme.Track, BorderSizePixel = 0, ClipsDescendants = true }
	for key, value in props do
		merged[key] = value
	end
	return {
		Instance = Kit.Create("Frame", merged, { Kit.Corner(6), fill }),
		Set = function(fraction: number)
			fill.Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
		end,
	}
end

-- Area gulir yang tingginya mengikuti isi.
function Kit.Scroll(props: Props, children: { Instance }): ScrollingFrame
	local merged: Props = {
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		ScrollBarImageColor3 = Theme.Wood,
		ScrollBarThickness = 6,
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}
	for key, value in props do
		merged[key] = value
	end
	return Kit.Create("ScrollingFrame", merged, children)
end

function Kit.Grid(cell: Vector2): UIGridLayout
	return Kit.Create("UIGridLayout", {
		CellPadding = UDim2.fromOffset(8, 8),
		CellSize = UDim2.fromOffset(cell.X, cell.Y),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
end

function Kit.TierChip(tierId: string, props: Props): TextLabel
	local tier = Catalog.Tiers[tierId]
	local color = if tier then tier.Color else Theme.Track
	local merged: Props = {
		BackgroundColor3 = color,
		BackgroundTransparency = 0,
		FontFace = Theme.Bold,
		Text = Catalog.TierName(tierId),
		TextColor3 = Kit.TextOn(color),
		TextSize = 14,
		TextWrapped = false,
		TextXAlignment = Enum.TextXAlignment.Center,
	}
	for key, value in props do
		merged[key] = value
	end
	local chip = Kit.Label(merged)
	Kit.Corner(8).Parent = chip
	return chip
end

-- Lingkaran berwarna tier dengan huruf depan nama spesies, pengganti gambar pet.
function Kit.PetOrb(speciesName: string, tierId: string?, props: Props): TextLabel
	local tier = if tierId then Catalog.Tiers[tierId] else nil
	local color = if tier then tier.Color else Theme.Track
	local merged: Props = {
		BackgroundColor3 = color,
		BackgroundTransparency = 0,
		FontFace = Theme.Title,
		Text = string.upper(string.sub(speciesName, 1, 1)),
		TextColor3 = Kit.TextOn(color),
		TextSize = 24,
		TextXAlignment = Enum.TextXAlignment.Center,
	}
	for key, value in props do
		merged[key] = value
	end
	local orb = Kit.Label(merged)
	Kit.Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = orb })
	local stroke = Kit.Stroke(color:Lerp(Theme.Text, 0.35), 2)
	stroke.Parent = orb
	return orb
end

Kit.PetCardSize = Vector2.new(102, 128)

-- note menggantikan teks tier. speciesName wajib diisi jika name memuat ukuran atau mutasi.
function Kit.PetCard(
	name: string,
	tierId: string?,
	note: string?,
	onClick: (() -> ())?,
	speciesName: string?
): PetCard
	local stroke = Kit.Stroke(Theme.Wood, 1.5)
	local instance: TextButton = Kit.Create("TextButton", {
		Active = onClick ~= nil,
		AutoButtonColor = onClick ~= nil,
		BackgroundColor3 = Theme.Card,
		BorderSizePixel = 0,
		Selectable = onClick ~= nil,
		Text = "",
	}, {
		Kit.Corner(12),
		stroke,
		Kit.PetOrb(speciesName or name, tierId, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 10),
			Size = UDim2.fromOffset(48, 48),
		}),
		Kit.Label({
			FontFace = Theme.Bold,
			Position = UDim2.fromOffset(4, 62),
			Size = UDim2.new(1, -8, 0, 34),
			Text = name,
			TextScaled = true, -- nama dengan ukuran dan mutasi bisa panjang
			TextXAlignment = Enum.TextXAlignment.Center,
		}, { Kit.Create("UITextSizeConstraint", { MaxTextSize = 14, MinTextSize = 9 }) }),
	})
	if tierId then
		Kit.TierChip(tierId, {
			AnchorPoint = Vector2.new(0.5, 1),
			Parent = instance,
			Position = UDim2.new(0.5, 0, 1, -8),
			Size = UDim2.new(1, -12, 0, 20),
			Text = note or Catalog.TierName(tierId),
			TextSize = 13,
		})
	end
	if onClick then
		instance.Activated:Connect(function()
			onClick()
		end)
	end
	return {
		Instance = instance,
		SetSelected = function(selected: boolean)
			stroke.Color = if selected then Theme.WoodDark else Theme.Wood
			stroke.Thickness = if selected then 3 else 1.5
			instance.BackgroundColor3 = if selected then Theme.Sage else Theme.Card
		end,
	}
end

return table.freeze(Kit)
