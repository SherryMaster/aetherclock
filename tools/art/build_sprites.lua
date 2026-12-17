-- Aetherclock engine sprites — authored and rendered through Aseprite in batch mode.
-- Run from the project root:
--   aseprite -b --script tools/art/build_sprites.lua
-- Produces assets/sprites/engines.aseprite (10 tagged frames, 2 layers),
-- assets/sprites/engines.png (horizontal 640x64 sheet) and engines.json.

local OUT = "assets/sprites/"
local W, H = 64, 64

local function rgba(r, g, b, a) return app.pixelColor.rgba(r, g, b, a or 255) end

local C = {
	ink = rgba(6, 9, 18), navy = rgba(16, 24, 42), navy2 = rgba(26, 38, 62), navy3 = rgba(42, 60, 92),
	navyHi = rgba(70, 94, 134),
	brassD = rgba(104, 70, 32), brass = rgba(190, 138, 64), brassL = rgba(236, 186, 106),
	brassHi = rgba(253, 228, 168),
	tealD = rgba(18, 78, 86), teal = rgba(58, 162, 164), tealL = rgba(120, 222, 212),
	tealHi = rgba(208, 255, 246),
	violD = rgba(56, 40, 112), viol = rgba(128, 108, 232), violL = rgba(188, 174, 255),
	violHi = rgba(234, 228, 255),
	roseD = rgba(118, 34, 62), rose = rgba(226, 102, 138), roseL = rgba(255, 164, 188),
	roseHi = rgba(255, 226, 234),
	emberD = rgba(120, 52, 20), ember = rgba(226, 122, 44), emberL = rgba(255, 180, 84),
	emberHi = rgba(255, 236, 180),
	cream = rgba(240, 230, 208), white = rgba(255, 252, 240),
	grey = rgba(96, 108, 130), greyD = rgba(50, 62, 86),
	clear = rgba(0, 0, 0, 0),
}

local function put(img, x, y, col)
	x = math.floor(x + 0.5); y = math.floor(y + 0.5)
	if x >= 0 and x < W and y >= 0 and y < H then img:drawPixel(x, y, col) end
end

local function glow(img, cx, cy, r, rr, gg, bb, max_a)
	for y = 0, H - 1 do
		for x = 0, W - 1 do
			local dx, dy = x + 0.5 - cx, y + 0.5 - cy
			local d = math.sqrt(dx * dx + dy * dy)
			if d < r then
				local t = 1 - d / r
				local al = math.floor(255 * max_a * t * t + 0.5)
				if al > 0 then img:drawPixel(x, y, rgba(rr, gg, bb, al)) end
			end
		end
	end
end

local function disc(img, cx, cy, r, col)
	for y = 0, H - 1 do
		for x = 0, W - 1 do
			local dx, dy = x + 0.5 - cx, y + 0.5 - cy
			if dx * dx + dy * dy <= r * r then img:drawPixel(x, y, col) end
		end
	end
end

local function ellipse(img, cx, cy, rx, ry, col)
	for y = 0, H - 1 do
		for x = 0, W - 1 do
			local dx, dy = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
			if dx * dx + dy * dy <= 1 then img:drawPixel(x, y, col) end
		end
	end
end

local function ellipse_ring(img, cx, cy, rx, ry, th, col, light, dark, rot)
	local cs, sn = 1, 0
	if rot then cs, sn = math.cos(rot), math.sin(rot) end
	for y = 0, H - 1 do
		for x = 0, W - 1 do
			local dx, dy = x + 0.5 - cx, y + 0.5 - cy
			local ux, uy = dx * cs + dy * sn, -dx * sn + dy * cs
			local q = math.sqrt((ux / rx) ^ 2 + (uy / ry) ^ 2)
			local outer = math.sqrt((ux / (rx + th * 0.5)) ^ 2 + (uy / (ry + th * 0.5)) ^ 2)
			local inner = math.sqrt((ux / (rx - th * 0.5)) ^ 2 + (uy / (ry - th * 0.5)) ^ 2)
			if outer <= 1 and inner >= 1 then
				local c = col
				if light and (dx + dy) < -rx * 0.45 then c = light
				elseif dark and (dx + dy) > rx * 0.45 then c = dark end
				img:drawPixel(x, y, c)
			end
		end
	end
end

local function metal_disc(img, cx, cy, r, base, light, dark, rim)
	for y = 0, H - 1 do
		for x = 0, W - 1 do
			local dx, dy = x + 0.5 - cx, y + 0.5 - cy
			local d = math.sqrt(dx * dx + dy * dy)
			if d <= r then
				local nx, ny = dx / r, dy / r
				local c = base
				if rim and d > r - 1.1 then c = rim
				elseif nx + ny < -0.55 then c = light
				elseif nx + ny > 0.5 then c = dark
				elseif nx + ny < -0.25 then c = light end
				img:drawPixel(x, y, c)
			end
		end
	end
end

local function rrect(img, x0, y0, x1, y1, col)
	for y = y0, y1 do
		for x = x0, x1 do put(img, x, y, col) end
	end
end

local function line(img, x0, y0, x1, y1, col, th)
	th = th or 1
	local steps = math.max(math.abs(x1 - x0), math.abs(y1 - y0), 1)
	for i = 0, steps do
		local t = i / steps
		local px = x0 + (x1 - x0) * t
		local py = y0 + (y1 - y0) * t
		if th <= 1 then put(img, px, py, col)
		else
			for oy = -math.floor(th / 2), math.floor(th / 2) do
				for ox = -math.floor(th / 2), math.floor(th / 2) do put(img, px + ox, py + oy, col) end
			end
		end
	end
end

-- Filled polygon via scanline, points are {x0,y0,x1,y1,...}
local function poly(img, pts, col)
	local n = #pts / 2
	local miny, maxy = H, -1
	for i = 0, n - 1 do
		local y = pts[i * 2 + 2]
		if y < miny then miny = y end
		if y > maxy then maxy = y end
	end
	for y = math.floor(miny), math.ceil(maxy) do
		local xs = {}
		local sy = y + 0.5
		for i = 0, n - 1 do
			local j = (i + 1) % n
			local x1, y1 = pts[i * 2 + 1], pts[i * 2 + 2]
			local x2, y2 = pts[j * 2 + 1], pts[j * 2 + 2]
			if (y1 <= sy and y2 > sy) or (y2 <= sy and y1 > sy) then
				local t = (sy - y1) / (y2 - y1)
				table.insert(xs, x1 + t * (x2 - x1))
			end
		end
		table.sort(xs)
		for k = 1, #xs - 1, 2 do
			local xa = math.ceil(xs[k] - 0.5)
			local xb = math.floor(xs[k + 1] - 0.5)
			for x = xa, xb do put(img, x, y, col) end
		end
	end
end

local function star4(img, cx, cy, size, col, core)
	for y = 0, H - 1 do
		for x = 0, W - 1 do
			local dx, dy = math.abs(x + 0.5 - cx), math.abs(y + 0.5 - cy)
			if (dx <= 0.6 and dy <= size) or (dy <= 0.6 and dx <= size) or (dx + dy <= size * 0.55) then
				img:drawPixel(x, y, col)
			end
		end
	end
	if core then put(img, cx, cy, core) end
end

local function pixels(img, list, col)
	for i = 1, #list, 2 do put(img, list[i], list[i + 1], col) end
end

-- Shared ground: soft shadow, brass plinth.
local function ground(a, wide)
	local hw = wide and 24 or 20
	ellipse(a, 32, 58, hw, 4.2, C.ink)
	ellipse(a, 32, 57, hw - 4, 2.8, C.navy)
	rrect(a, 32 - 9, 53, 32 + 9, 57, C.brassD)
	rrect(a, 32 - 8, 53, 32 + 7, 55, C.brass)
	rrect(a, 32 - 6, 53, 32 + 4, 53, C.brassL)
	rrect(a, 32 - 10, 57, 32 + 10, 58, C.brassD)
end

local function gear(img, cx, cy, ro, ri, teeth, phase, base, light, dark)
	for y = 0, H - 1 do
		for x = 0, W - 1 do
			local dx, dy = x + 0.5 - cx, y + 0.5 - cy
			local d = math.sqrt(dx * dx + dy * dy)
			local inside = false
			if d <= ri then
				inside = true
			elseif d <= ro then
				local ang = math.atan(dy, dx) - phase
				local step = 2 * math.pi / teeth
				local f = (ang % step) / step
				if f > 0.14 and f < 0.62 then inside = true end
			end
			if inside then
				local c = base
				if d > ro - 1.2 then c = dark end
				if (dx + dy) < -ri * 0.35 then c = light end
				if (dx + dy) > ri * 0.55 then c = dark end
				img:drawPixel(x, y, c)
			end
		end
	end
end

-- ===========================================================================
--  1. Aether Well — low brass cistern under an arch, teal droplet suspended.
-- ===========================================================================
local function draw_well(g, a)
	glow(g, 32, 32, 30, 95, 214, 200, 0.38)
	ground(a)
	-- arch
	rrect(a, 11, 22, 17, 44, C.brassD); rrect(a, 12, 22, 15, 42, C.brass); rrect(a, 12, 22, 13, 40, C.brassL)
	rrect(a, 47, 22, 53, 44, C.brassD); rrect(a, 48, 22, 51, 42, C.brass); rrect(a, 48, 22, 49, 40, C.brassL)
	rrect(a, 11, 13, 53, 19, C.brassD); rrect(a, 12, 14, 52, 17, C.brass); rrect(a, 14, 14, 50, 14, C.brassHi)
	rrect(a, 11, 19, 53, 20, C.brassD)
	rrect(a, 27, 10, 37, 19, C.brassD); rrect(a, 28, 11, 36, 17, C.brass); rrect(a, 29, 18, 35, 19, C.brassD)
	disc(a, 32, 14, 2.4, C.teal); put(a, 31, 13, C.tealHi); pixel_star = nil
	-- basin
	ellipse(a, 32, 45, 22, 11, C.brassD)
	ellipse(a, 31, 43, 21, 10, C.brass)
	ellipse(a, 31, 42, 18, 7.5, C.navy)
	ellipse(a, 31, 42, 21, 10, C.clear) -- no-op guard for shape clarity (overdrawn below)
	ellipse(a, 31, 43, 21, 10, C.brass)
	ellipse(a, 31, 42, 18, 7.5, C.ink)
	ellipse(a, 31, 43, 15, 5, C.tealD)
	ellipse(a, 31, 44, 13.5, 4, C.teal)
	ellipse(a, 30, 44, 8.5, 2, C.tealL)
	rrect(a, 27, 43, 34, 44, C.tealHi)
	-- rim highlights
	for i = 0, 19 do
		local x = 12 + i
		local yy = 38 - math.floor(3 * math.sin((i / 20) * math.pi))
		put(a, x, yy, C.brassHi)
	end
	put(a, 17, 48, C.brassL); put(a, 18, 49, C.brassL); put(a, 46, 48, C.brassD)
	-- droplet crystal
	poly(a, {32, 22, 38, 30, 32, 38, 26, 30}, C.tealD)
	poly(a, {32, 23, 37, 30, 32, 37, 27, 30}, C.teal)
	poly(a, {32, 24, 35, 29, 32, 34, 29, 29}, C.tealL)
	poly(a, {31, 25, 33, 28, 32, 31, 30, 29}, C.tealHi)
	put(a, 32, 23, C.white); put(a, 26, 17, C.tealL); put(a, 39, 21, C.tealL)
end

-- ===========================================================================
--  2. Gearmill — great brass gear turning a small teal pinion.
-- ===========================================================================
local function draw_gearmill(g, a)
	glow(g, 30, 32, 30, 236, 180, 96, 0.34)
	glow(g, 48, 47, 16, 95, 214, 200, 0.34)
	ground(a, true)
	-- spokes behind hub
	for k = 0, 3 do
		local ang = math.pi / 4 + k * math.pi / 2
		line(a, 30, 31, 30 + math.cos(ang) * 15, 31 + math.sin(ang) * 15, C.brassD, 3)
		line(a, 30, 31, 30 + math.cos(ang) * 15, 31 + math.sin(ang) * 15, C.brass, 1)
	end
	gear(a, 30, 31, 22.5, 17.5, 10, 0.2, C.brass, C.brassL, C.brassD)
	-- inner ring bevel
	disc(a, 30, 31, 14.5, C.brassD)
	disc(a, 29.5, 30.5, 13.2, C.brass)
	disc(a, 29.5, 30.5, 11, C.navy)
	-- light arc on ring
	for i = 0, 34 do
		local ang = math.rad(195 + i * 4)
		put(a, 30 + math.cos(ang) * 16, 31 + math.sin(ang) * 16, C.brassHi)
		put(a, 30 + math.cos(ang) * 15, 31 + math.sin(ang) * 15, C.brassHi)
	end
	-- rivets
	for k = 0, 3 do
		local ang = 0.6 + k * math.pi / 2
		disc(a, 30 + math.cos(ang) * 12.4, 31 + math.sin(ang) * 12.4, 1.2, C.brassD)
		put(a, 30 + math.cos(ang) * 12.4, 31 + math.sin(ang) * 12.4, C.cream)
	end
	-- hub
	metal_disc(a, 30, 31, 7.2, C.brassD, C.brass, C.brassD, C.ink)
	metal_disc(a, 30, 31, 5.4, C.tealD, C.teal, C.tealD, C.ink)
	disc(a, 30, 31, 3.2, C.tealL)
	disc(a, 29, 30, 1.6, C.tealHi)
	put(a, 28, 29, C.white)
	-- small pinion lower right
	gear(a, 49, 48, 10.5, 7.2, 8, 0.35, C.teal, C.tealL, C.tealD)
	metal_disc(a, 49, 48, 4.6, C.brassD, C.brass, C.brassD, C.ink)
	disc(a, 49, 48, 2.2, C.ink); put(a, 48, 47, C.brassL)
	-- spark motes
	pixels(a, {9, 22, 10, 21, 8, 21}, C.brassHi)
	pixels(a, {50, 18, 51, 19}, C.cream)
	pixels(a, {40, 8, 41, 8}, C.brassL)
end

-- ===========================================================================
--  3. Astral Lens — violet glass in a brass magnifier, stars in the glass.
-- ===========================================================================
local function draw_lens(g, a)
	glow(g, 28, 29, 31, 160, 140, 255, 0.42)
	ground(a)
	-- cradle
	rrect(a, 20, 48, 34, 53, C.brassD); rrect(a, 21, 48, 34, 50, C.brass); rrect(a, 22, 48, 30, 48, C.brassL)
	line(a, 20, 52, 16, 47, C.brassD, 3); line(a, 20, 51, 17, 47, C.brass, 1)
	-- handle
	line(a, 43, 44, 54, 56, C.ink, 7)
	line(a, 43, 44, 54, 56, C.brassD, 5)
	line(a, 42, 44, 53, 56, C.brass, 3)
	line(a, 42, 43, 49, 51, C.brassL, 1)
	line(a, 47, 49, 50, 52, C.teal, 4)
	line(a, 47, 48, 49, 50, C.tealL, 1)
	-- outer brass ring with cut glass
	metal_disc(a, 28, 29, 22.5, C.brass, C.brassL, C.brassD, C.ink)
	metal_disc(a, 28, 29, 20.5, C.brass, C.brassL, C.brassD)
	disc(a, 28, 29, 16.4, C.ink)
	disc(a, 28, 29, 15.6, C.violD)
	disc(a, 27.5, 28.5, 14.6, C.viol)
	-- glass shading: lighter upper-left, deep lower-right
	for y = 0, H - 1 do
		for x = 0, W - 1 do
			local dx, dy = x + 0.5 - 27.5, y + 0.5 - 28.5
			local d = math.sqrt(dx * dx + dy * dy)
			if d < 14.4 then
				local d2 = math.sqrt((x + 0.5 - 23) ^ 2 + (y + 0.5 - 22) ^ 2)
				if d2 < 9 then a:drawPixel(x, y, C.violL)
				elseif d2 < 12 then a:drawPixel(x, y, rgba(150, 132, 244, 255)) end
				if d2 < 5 then a:drawPixel(x, y, C.violHi) end
				if (dx + dy) > 12 then a:drawPixel(x, y, C.violD) end
			end
		end
	end
	-- bright specular arc upper-left
	for i = 0, 26 do
		local ang = math.rad(190 + i * 3.6)
		put(a, 28 + math.cos(ang) * 18.6, 29 + math.sin(ang) * 18.6, C.brassHi)
	end
	-- stars inside glass
	star4(a, 29, 29, 7, C.cream, C.white)
	pixels(a, {33, 24, 34, 24, 33, 25, 22, 34, 23, 35, 24, 35, 36, 36, 37, 35, 21, 25}, C.violHi)
	star4(a, 37, 22, 2.6, C.tealHi, C.white)
	-- brass screws on ring
	disc(a, 28, 9, 1.6, C.brassD); put(a, 28, 9, C.brassHi)
	disc(a, 46, 39, 1.6, C.brassD); put(a, 46, 39, C.brassHi)
	disc(a, 9, 24, 1.6, C.brassD); put(a, 9, 24, C.brassHi)
	-- ambient sparkles
	star4(a, 53, 14, 3.6, C.violL, C.white)
	star4(a, 10, 13, 2.6, C.tealL, C.white)
	put(a, 52, 30, C.cream); put(a, 12, 37, C.violHi)
end

-- ===========================================================================
--  4. Brass Armillary — nested rings around a golden heart.
-- ===========================================================================
local function draw_armillary(g, a)
	glow(g, 32, 30, 31, 236, 180, 96, 0.36)
	glow(g, 32, 30, 18, 255, 224, 150, 0.32)
	ground(a)
	-- pedestal column
	rrect(a, 28, 44, 36, 54, C.brassD); rrect(a, 29, 44, 34, 53, C.brass); rrect(a, 29, 45, 30, 52, C.brassL)
	rrect(a, 25, 51, 39, 54, C.brassD); rrect(a, 26, 51, 38, 52, C.brass)
	-- top finial
	line(a, 32, 4, 32, 12, C.brassD, 3); line(a, 32, 4, 32, 12, C.brassL, 1)
	poly(a, {32, 2, 36, 6, 32, 10, 28, 6}, C.teal); poly(a, {32, 3, 34, 6, 32, 8, 30, 6}, C.tealHi)
	-- horizontal teal ellipse ring
	ellipse_ring(a, 32, 30, 23, 7.5, 3.2, C.tealD, C.tealL, C.tealD, 0)
	ellipse_ring(a, 32, 30, 23, 7.5, 1.6, C.teal, C.tealHi, nil, 0)
	-- tilted violet ring
	ellipse_ring(a, 32, 30, 22, 7, 3.2, C.violD, C.violL, C.violD, -1.0)
	ellipse_ring(a, 32, 30, 21.6, 6.4, 1.6, C.viol, C.violHi, nil, -1.0)
	-- outer brass ring (front-most layer)
	metal_disc(a, 32, 30, 23.5, C.brass, C.brassL, C.brassD, C.ink)
	disc(a, 32, 30, 19.6, C.clear)
	-- (disc cut removed the inner rings, so redraw inner rings after clearing the hole)
	ellipse_ring(a, 32, 30, 21, 6.4, 2.6, C.tealD, C.tealL, C.tealD, 0)
	ellipse_ring(a, 32, 30, 21, 6.4, 1.2, C.teal, C.tealHi, nil, 0)
	ellipse_ring(a, 32, 30, 20.6, 6.2, 2.6, C.violD, C.violL, C.violD, -1.0)
	ellipse_ring(a, 32, 30, 20.6, 6.2, 1.2, C.viol, C.violHi, nil, -1.0)
	-- inner brass ring
	metal_disc(a, 32, 30, 14, C.brass, C.brassL, C.brassD, C.ink)
	disc(a, 32, 30, 11.4, C.clear)
	-- golden heart
	metal_disc(a, 32, 30, 8.2, C.emberD, C.ember, C.emberD, C.ink)
	disc(a, 32, 30, 6.6, C.ember)
	disc(a, 31, 29, 5, C.emberL)
	disc(a, 30.5, 28.5, 3, C.emberHi)
	disc(a, 30, 28, 1.4, C.white)
	-- little planets
	metal_disc(a, 54, 30, 3.2, C.tealD, C.teal, C.tealD, C.ink); put(a, 53, 29, C.tealHi)
	metal_disc(a, 11, 24, 2.6, C.violD, C.viol, C.violD, C.ink); put(a, 10, 23, C.violHi)
	metal_disc(a, 41, 13, 2.4, C.roseD, C.rose, C.roseD, C.ink); put(a, 40, 12, C.roseHi)
	star4(a, 50, 12, 2.8, C.cream, C.white)
	put(a, 14, 42, C.tealL); put(a, 15, 43, C.tealL); put(a, 48, 46, C.cream)
end

-- ===========================================================================
--  5. Tidal Regulator — crescent moon over rolling teal waves.
-- ===========================================================================
local function draw_tidal(g, a)
	glow(g, 34, 37, 31, 95, 214, 200, 0.40)
	glow(g, 49, 15, 16, 255, 230, 170, 0.30)
	ground(a, true)
	-- crescent moon (big disc minus offset disc)
	for y = 0, H - 1 do
		for x = 0, W - 1 do
			local dx, dy = x + 0.5 - 48, y + 0.5 - 15
			local ex, ey = x + 0.5 - 53, y + 0.5 - 11.5
			if dx * dx + dy * dy <= 9.2 * 9.2 and ex * ex + ey * ey > 8.2 * 8.2 then
				local c = C.emberHi
				if dx + dy > 5 then c = C.brass end
				if dx + dy < -6 then c = C.white end
				a:drawPixel(x, y, c)
			end
		end
	end
	star4(a, 57, 23, 2.4, C.cream, C.white)
	put(a, 41, 8, C.cream); put(a, 55, 32, C.tealHi); put(a, 7, 20, C.tealL)
	-- small brass siphon wheel left
	gear(a, 15, 32, 10, 7, 8, 0.3, C.brass, C.brassL, C.brassD)
	metal_disc(a, 15, 32, 4, C.brassD, C.brass, C.brassD, C.ink)
	disc(a, 15, 32, 1.8, C.teal); put(a, 14, 31, C.tealHi)
	-- waves: three layered bands
	local function wave(ybase, amp, freq, phase, x0, x1, ctop, cmid, clow, ybottom)
		for x = x0, x1 do
			local top = ybase + amp * math.sin(freq * x + phase)
			for y = 0, ybottom do
				if y >= top - 0.5 then
					local depth = y - top
					local c = clow
					if depth < 1.6 then c = ctop
					elseif depth < 4.5 then c = cmid end
					put(a, x, y, c)
				end
			end
		end
	end
	wave(42, 4.2, 0.20, 2.4, 6, 58, C.teal, C.teal, C.tealD, 53)
	wave(46, 4.0, 0.22, 0.3, 6, 58, C.tealL, C.teal, C.tealD, 53)
	wave(50, 3.0, 0.24, 2.0, 6, 58, C.tealHi, C.tealL, C.teal, 53)
	-- foam crests
	for x = 8, 56 do
		local t1 = 44 + 4.2 * math.sin(0.20 * x + 2.4)
		local t2 = 48 + 4.0 * math.sin(0.22 * (x - 2) + 0.3)
		if t2 < 48.5 then put(a, x, t2 - 1, C.tealHi); if x % 3 == 0 then put(a, x, t2 - 2, C.white) end end
		if t1 < 42 then put(a, x + 1, t1, C.tealL) end
	end
	-- brass channel lip at bottom
	rrect(a, 8, 54, 56, 57, C.brassD)
	rrect(a, 9, 54, 55, 55, C.brass)
	rrect(a, 12, 54, 44, 54, C.brassL)
	put(a, 52, 56, C.ember); put(a, 8, 56, C.ember)
end

-- ===========================================================================
--  6. Star Kiln — domed furnace glowing ember-orange.
-- ===========================================================================
local function draw_kiln(g, a)
	glow(g, 32, 40, 31, 255, 130, 60, 0.40)
	glow(g, 32, 20, 18, 255, 180, 90, 0.25)
	ground(a, true)
	-- dome: half circle
	for y = 0, H - 1 do
		for x = 0, W - 1 do
			local dx, dy = x + 0.5 - 32, y + 0.5 - 27
			if dx * dx + dy * dy <= 18.5 * 18.5 and y <= 27 then
				local c = C.navy3
				if dx > 5 then c = C.navy2
				elseif dx < -9 then c = C.greyD end
				a:drawPixel(x, y, c)
			end
		end
	end
	-- body trapezoid
	poly(a, {13, 27, 51, 27, 54, 55, 10, 55}, C.navy3)
	poly(a, {38, 27, 51, 27, 54, 55, 43, 55}, C.navy2)
	poly(a, {13, 27, 20, 27, 17, 50, 11, 55}, C.greyD)
	-- brick courses
	for row = 0, 4 do
		local yy = 33 + row * 4
		line(a, 13 - row * 0.6, yy, 51 + row * 0.6, yy, C.ink, 1)
		local off = (row % 2) * 5
		for x = 16 + off, 50, 10 do put(a, x, yy - 2, C.ink); put(a, x, yy - 1, C.ink) end
	end
	-- brass collar
	rrect(a, 12, 25, 52, 30, C.brassD)
	rrect(a, 13, 25, 51, 27, C.brass)
	rrect(a, 15, 25, 46, 25, C.brassHi)
	rrect(a, 12, 30, 52, 31, C.ink)
	put(a, 17, 28, C.cream); put(a, 32, 28, C.cream); put(a, 47, 28, C.cream)
	-- mouth arch and fire
	rrect(a, 24, 40, 40, 55, C.brassD)
	rrect(a, 25, 39, 39, 55, C.ink)
	disc(a, 32, 42, 9, C.brassD)
	disc(a, 32, 42, 7.6, C.ink)
	disc(a, 32, 44, 6.6, C.emberD)
	disc(a, 32, 45, 5.2, C.ember)
	-- flame tongues
	poly(a, {27, 55, 29, 45, 31, 49, 32, 40, 34, 48, 36, 44, 37, 55}, C.ember)
	poly(a, {29, 55, 30, 48, 32, 51, 33, 44, 35, 50, 36, 55}, C.emberL)
	poly(a, {31, 55, 32, 48, 33, 53, 34, 55}, C.emberHi)
	star4(a, 32, 45, 4.2, C.emberHi, C.white)
	-- lintel rivets and star plaque
	rrect(a, 28, 18, 36, 24, C.brassD); rrect(a, 29, 19, 35, 23, C.navy); star4(a, 32, 21, 3.2, C.brassHi, C.white)
	-- embers rising from the dome
	pixels(a, {29, 6, 30, 6, 29, 7, 35, 4, 36, 4, 35, 5, 25, 10, 26, 10, 39, 11, 30, 12}, C.emberL)
	pixels(a, {29, 6, 35, 4, 39, 11}, C.emberHi)
	pixels(a, {24, 14, 41, 16, 45, 10}, C.ember)
	-- side pipes
	rrect(a, 49, 36, 53, 52, C.brassD); rrect(a, 50, 36, 51, 52, C.brass); rrect(a, 48, 40, 54, 42, C.brass)
	put(a, 50, 35, C.brassL)
end

-- ===========================================================================
--  7. Comet Loom — brass frame, woven threads, comet shuttle.
-- ===========================================================================
local function draw_loom(g, a)
	glow(g, 32, 30, 30, 160, 140, 255, 0.36)
	ground(a, true)
	-- back beam shadow
	rrect(a, 9, 10, 55, 15, C.brassD)
	-- warp threads
	local wcols = { C.violL, C.cream, C.tealL, C.violL, C.cream, C.tealL, C.violL, C.cream }
	for i = 0, 7 do
		local x = 17 + i * 4
		line(a, x, 15, x, 50, wcols[i + 1], 1)
		line(a, x + 1, 17, x + 1, 48, rgba(120, 108, 190, 255), 1)
	end
	-- woven band: checker weft
	for y = 27, 36 do
		for x = 16, 47 do
			local fade = 1.0 - math.abs(y - 31.5) / 6.0
			if (x + y) % 2 == 0 then
				put(a, x, y, fade > 0.72 and C.violL or (fade > 0.5 and C.viol or C.violD))
			elseif (y == 28 or y == 35) then
				put(a, x, y, C.violD)
			end
		end
	end
	-- tiny woven stars
	pixels(a, {21, 31, 22, 31, 21, 32, 28, 30, 29, 30, 35, 33, 36, 33, 42, 30, 43, 30, 43, 31}, C.cream)
	-- shuttle comet flying across the band
	poly(a, {20, 32, 33, 24, 46, 32, 33, 40}, C.ink)
	poly(a, {21, 32, 33, 25, 45, 32, 33, 39}, C.tealD)
	poly(a, {23, 32, 33, 26, 43, 32, 33, 37}, C.teal)
	poly(a, {25, 31, 33, 27, 40, 31, 33, 34}, C.tealL)
	poly(a, {27, 31, 33, 28, 37, 31}, C.tealHi)
	put(a, 33, 32, C.emberHi); put(a, 34, 31, C.emberL); put(a, 32, 32, C.white)
	-- comet tail trailing right/up
	pixels(a, {46, 29, 47, 28, 48, 27, 49, 26, 47, 30, 49, 27, 50, 24, 51, 23, 48, 25, 50, 22}, C.emberL)
	pixels(a, {51, 22, 52, 20, 53, 19}, C.cream)
	star4(a, 52, 15, 3.0, C.violL, C.white)
	-- front posts
	for _, px in ipairs({ 10, 51 }) do
		rrect(a, px - 1, 8, px + 5, 55, C.brassD)
		rrect(a, px, 8, px + 3, 54, C.brass)
		rrect(a, px, 8, px + 1, 52, C.brassL)
		put(a, px, 12, C.brassHi); put(a, px, 22, C.brassHi); put(a, px, 32, C.brassHi); put(a, px, 42, C.brassHi)
		rrect(a, px - 2, 53, px + 6, 55, C.brassD)
		rrect(a, px - 1, 53, px + 5, 53, C.brass)
	end
	-- top beam with finials
	rrect(a, 7, 8, 57, 14, C.brassD)
	rrect(a, 8, 8, 56, 12, C.brass)
	rrect(a, 10, 8, 52, 8, C.brassHi)
	rrect(a, 8, 14, 56, 15, C.ink)
	disc(a, 8, 11, 2.4, C.brassD); put(a, 7, 10, C.brassHi)
	disc(a, 56, 11, 2.4, C.brassD); put(a, 55, 10, C.brassHi)
	star4(a, 32, 11, 2.8, C.tealL, C.white)
	-- hanging threads with beads at the bottom
	for i = 0, 3 do
		local x = 20 + i * 8
		line(a, x, 50, x, 53, C.brassD, 1)
		disc(a, x, 54, 1.4, C.teal); put(a, x - 0.5, 53.5, C.tealHi)
	end
end

-- ===========================================================================
--  8. Chrono Bellows — brass-and-teal bellows squeezing a breath of time.
-- ===========================================================================
local function draw_bellows(g, a)
	glow(g, 38, 36, 28, 95, 214, 200, 0.36)
	ground(a, true)
	-- puffs of wind from nozzle (left)
	local function puff(cx, cy, r, col)
		disc(a, cx, cy, r, col)
		disc(a, cx - 1, cy - 1, r - 1.4, C.clear)
	end
	puff(9, 33, 4.5, C.tealL)
	puff(6, 27, 3.2, C.teal)
	puff(10, 22, 2.2, C.tealHi)
	pixels(a, {2, 34, 2, 35, 3, 35, 4, 24, 5, 23, 12, 18, 13, 18}, C.tealHi)
	-- accordion body (x 15..53), top plate slopes up to the right
	local function top_y(x) return 33 - (x - 15) * 0.30 end
	local function bot_y(x) return 43 + (x - 15) * 0.08 end
	for x = 15, 53 do
		local ty, by = top_y(x), bot_y(x)
		local band = math.floor((x - 15) / 5) % 2
		for y = math.floor(ty), math.ceil(by) do
			local c = band == 0 and C.teal or C.tealD
			local depth = (y - ty) / (by - ty)
			if depth < 0.2 then c = band == 0 and C.tealL or C.teal
			elseif depth > 0.8 then c = band == 0 and C.tealD or C.violD end
			put(a, x, y, c)
		end
		-- fold ribs
		if (x - 15) % 5 == 0 then
			line(a, x, ty + 1, x, by - 1, C.ink, 1)
			if x > 16 then line(a, x + 1, ty + 2, x + 1, by - 2, C.tealHi, 1) end
		end
	end
	-- top and bottom plates (brass)
	poly(a, {13, 31, 55, 18, 57, 23, 16, 36}, C.brassD)
	poly(a, {14, 31, 54, 19, 55, 22, 16, 34}, C.brass)
	line(a, 16, 31.5, 54, 20, C.brassHi, 1)
	line(a, 57, 24, 18, 37, C.ink, 1)
	-- bottom plate
	poly(a, {14, 42, 56, 46, 56, 51, 12, 46}, C.brassD)
	poly(a, {15, 42, 55, 46, 55, 48, 14, 45}, C.brass)
	line(a, 16, 42.5, 53, 46, C.brassL, 1)
	line(a, 12, 47, 56, 52, C.ink, 1)
	-- hinge at right
	metal_disc(a, 55, 36, 5.4, C.brassD, C.brass, C.brassD, C.ink)
	disc(a, 55, 36, 2.4, C.ink); disc(a, 54.5, 35.5, 1.2, C.brassL)
	-- nozzle (left)
	rrect(a, 4, 31, 16, 37, C.ink)
	rrect(a, 5, 31, 15, 36, C.brassD)
	rrect(a, 6, 31, 15, 33, C.brass)
	rrect(a, 5, 31, 12, 31, C.brassHi)
	rrect(a, 8, 30, 10, 37, C.teal)
	put(a, 9, 31, C.tealHi)
	-- time dial on the body
	metal_disc(a, 36, 37, 6, C.brassD, C.brass, C.brassD, C.ink)
	disc(a, 36, 37, 4.4, C.navy)
	line(a, 36, 37, 36, 34, C.tealHi, 1); line(a, 36, 37, 39, 38, C.cream, 1)
	put(a, 36, 37, C.emberL)
	-- little star charm
	star4(a, 46, 13, 3.2, C.cream, C.white)
	pixels(a, {26, 44, 27, 44, 30, 45}, C.tealL)
end

-- ===========================================================================
--  9. Singularity Press — a heavy brass press squeezing a rose star-core.
-- ===========================================================================
local function draw_press(g, a)
	glow(g, 32, 37, 30, 240, 100, 140, 0.40)
	ground(a, true)
	-- base block
	rrect(a, 7, 49, 57, 57, C.ink)
	rrect(a, 8, 49, 56, 56, C.navy2)
	rrect(a, 9, 49, 55, 51, C.navy3)
	rrect(a, 9, 52, 55, 53, C.brassD)
	rrect(a, 10, 52, 50, 52, C.brass)
	put(a, 12, 55, C.cream); put(a, 32, 55, C.cream); put(a, 52, 55, C.cream)
	-- columns
	for _, px in ipairs({ 11, 47 }) do
		rrect(a, px, 15, px + 6, 50, C.ink)
		rrect(a, px + 1, 15, px + 5, 50, C.brassD)
		rrect(a, px + 1, 15, px + 3, 49, C.brass)
		rrect(a, px + 1, 15, px + 2, 44, C.brassL)
		for yy = 22, 46, 8 do rrect(a, px + 1, yy, px + 5, yy, C.brassD); put(a, px + 2, yy, C.brassHi) end
	end
	-- top beam
	rrect(a, 7, 7, 57, 17, C.ink)
	rrect(a, 8, 8, 56, 16, C.brassD)
	rrect(a, 9, 8, 55, 12, C.brass)
	rrect(a, 11, 8, 50, 9, C.brassHi)
	rrect(a, 9, 15, 55, 16, C.brassD)
	disc(a, 32, 12, 3.2, C.ink); poly(a, {32, 9, 35, 12, 32, 15, 29, 12}, C.rose); put(a, 31, 11, C.roseHi)
	-- ram
	rrect(a, 25, 17, 39, 27, C.ink)
	rrect(a, 26, 17, 38, 26, C.brassD)
	rrect(a, 27, 17, 36, 24, C.brass)
	rrect(a, 27, 17, 28, 24, C.brassL)
	-- upper plate
	rrect(a, 19, 26, 45, 31, C.ink)
	rrect(a, 20, 26, 44, 30, C.brassD)
	rrect(a, 21, 26, 43, 28, C.brass)
	rrect(a, 22, 26, 38, 26, C.brassHi)
	-- lower anvil
	rrect(a, 19, 44, 45, 49, C.ink)
	rrect(a, 20, 44, 44, 48, C.brassD)
	rrect(a, 21, 44, 43, 46, C.brass)
	rrect(a, 22, 44, 38, 44, C.brassHi)
	-- squeezed core star (slightly flattened on top/bottom)
	poly(a, {32, 31, 43, 37.5, 32, 44, 21, 37.5}, C.ink)
	poly(a, {32, 32, 41.5, 37.5, 32, 43, 22.5, 37.5}, C.roseD)
	poly(a, {32, 33, 39.5, 37.5, 32, 42, 24.5, 37.5}, C.rose)
	poly(a, {32, 34.5, 37, 37.5, 32, 40.5, 27, 37.5}, C.roseL)
	star4(a, 32, 37.5, 7.5, C.roseL, nil)
	disc(a, 32, 37.5, 2.6, C.roseHi); put(a, 31.5, 37, C.white)
	-- rays leaking out
	pixels(a, {16, 33, 17, 34, 15, 36, 48, 41, 47, 42, 49, 39, 19, 39, 18, 38}, C.roseHi)
	pixels(a, {14, 38, 15, 39, 50, 36, 51, 37, 46, 34, 17, 31}, C.rose)
	star4(a, 12, 22, 2.4, C.roseL, C.white)
	star4(a, 52, 22, 2.0, C.roseL, C.white)
	put(a, 50, 30, C.cream); put(a, 15, 30, C.cream)
end

-- ===========================================================================
-- 10. Eternal Orrery — a crowned golden ring with planets around a sun.
-- ===========================================================================
local function draw_eternal(g, a)
	glow(g, 32, 30, 32, 255, 205, 120, 0.46)
	ground(a, true)
	-- pedestal claws
	line(a, 22, 42, 32, 54, C.brassD, 4); line(a, 22, 42, 32, 54, C.brass, 2)
	line(a, 42, 42, 32, 54, C.brassD, 4); line(a, 42, 42, 32, 54, C.brass, 2)
	metal_disc(a, 32, 53, 4.6, C.brassD, C.brass, C.brassD, C.ink)
	disc(a, 32, 53, 2.4, C.teal); put(a, 31, 52, C.tealHi)
	-- great ring
	metal_disc(a, 32, 29, 24.5, C.brass, C.brassL, C.brassD, C.ink)
	disc(a, 32, 29, 20.2, C.clear)
	-- inner dashed teal ring
	for i = 0, 23 do
		if i % 2 == 0 then
			local ang = i * 15 * math.pi / 180
			disc(a, 32 + math.cos(ang) * 17, 29 + math.sin(ang) * 17, 1.0, C.tealL)
		end
	end
	-- engraved ticks
	for i = 0, 11 do
		local ang = i * 30 * math.pi / 180
		local x1, y1 = 32 + math.cos(ang) * 21.4, 29 + math.sin(ang) * 21.4
		local x2, y2 = 32 + math.cos(ang) * 23.2, 29 + math.sin(ang) * 23.2
		line(a, x1, y1, x2, y2, C.ink, 1)
	end
	-- crown: three finial spikes at top
	poly(a, {32, 1, 35, 6, 29, 6}, C.brass); put(a, 32, 3, C.brassHi)
	poly(a, {25, 4, 28, 8, 23, 9}, C.brass); put(a, 25, 6, C.brassL)
	poly(a, {39, 4, 36, 8, 41, 9}, C.brass); put(a, 39, 6, C.brassL)
	disc(a, 32, 7, 2.2, C.teal); put(a, 31, 6, C.tealHi)
	-- sun heart
	metal_disc(a, 32, 29, 9.4, C.emberD, C.ember, C.emberD, C.ink)
	disc(a, 32, 29, 7.8, C.ember)
	disc(a, 31.5, 28.5, 6.4, C.emberL)
	disc(a, 31, 28, 4.0, C.emberHi)
	disc(a, 30.4, 27.4, 1.8, C.white)
	-- rays
	for i = 0, 7 do
		local ang = i * 45 * math.pi / 180 + 0.2
		line(a, 32 + math.cos(ang) * 11, 29 + math.sin(ang) * 11, 32 + math.cos(ang) * 14.4, 29 + math.sin(ang) * 14.4, C.emberHi, 1)
	end
	-- orbiting planets
	metal_disc(a, 32, 7.5, 3.4, C.tealD, C.teal, C.tealD, C.ink); put(a, 31, 6, C.tealHi)
	metal_disc(a, 55, 30, 2.8, C.violD, C.viol, C.violD, C.ink); put(a, 54, 29, C.violHi)
	metal_disc(a, 10, 23, 2.6, C.roseD, C.rose, C.roseD, C.ink); put(a, 9, 22, C.roseHi)
	-- specular arc on the ring
	for i = 0, 44 do
		local ang = math.rad(195 + i * 2.6)
		put(a, 32 + math.cos(ang) * 22.6, 29 + math.sin(ang) * 22.6, C.brassHi)
	end
	-- field of tiny stars
	star4(a, 8, 11, 3.0, C.cream, C.white)
	star4(a, 57, 46, 2.6, C.cream, C.white)
	pixels(a, {50, 12, 51, 12, 51, 13, 13, 43, 14, 43, 15, 44, 48, 48}, C.emberHi)
	pixels(a, {4, 34, 5, 34, 58, 18, 59, 18}, C.cream)
end

-- ===========================================================================
--  Build the sprite and export.
-- ===========================================================================
local engines = {
	{ id = "well", draw = draw_well },
	{ id = "gearmill", draw = draw_gearmill },
	{ id = "lens", draw = draw_lens },
	{ id = "armillary", draw = draw_armillary },
	{ id = "tidal", draw = draw_tidal },
	{ id = "kiln", draw = draw_kiln },
	{ id = "loom", draw = draw_loom },
	{ id = "bellows", draw = draw_bellows },
	{ id = "press", draw = draw_press },
	{ id = "eternal", draw = draw_eternal },
}

local spr = Sprite(W, H, ColorMode.RGB)
local glowLayer = spr.layers[1]
glowLayer.name = "Glow"
local artLayer = spr:newLayer()
artLayer.name = "Engine"

for i, eng in ipairs(engines) do
	if i > 1 then spr:newEmptyFrame() end
	local frame = spr.frames[i]
	frame.duration = 1.0
	local gcel = spr:newCel(glowLayer, frame)
	local acel = spr:newCel(artLayer, frame)
	local gimg = gcel.image
	local aimg = acel.image
	-- newCel may have created a default-sized cel; make sure it is empty.
	for y = 0, H - 1 do for x = 0, W - 1 do
		gimg:drawPixel(x, y, C.clear)
		aimg:drawPixel(x, y, C.clear)
	end end
	eng.draw(gimg, aimg)
	local tag = spr:newTag(i, i)
	tag.name = eng.id
end

spr:saveAs(OUT .. "engines.aseprite")
app.command.ExportSpriteSheet {
	ui = false,
	type = SpriteSheetType.HORIZONTAL,
	textureFilename = OUT .. "engines.png",
	dataFilename = OUT .. "engines.json",
	dataFormat = SpriteSheetDataFormat.JSON_ARRAY,
	listTags = true,
	listLayers = false,
	listSlices = false,
	borderPadding = 0,
	shapePadding = 0,
}
print("Engines sprite sheet exported: " .. tostring(#spr.frames) .. " frames x " .. tostring(W) .. "x" .. tostring(H))
