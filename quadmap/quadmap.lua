local POS_STREAM = "position"
local POS_VERT_COUNT = 18
local TEX_STREAM = "texcoord0"
local TEX_VERT_COUNT = 12
local tilesets = {}
local layers = {}
local M = {}
M.ORTHOGRAPHIC = 0
M.ISOMETRIC = 1
M.mode = M.ORTHOGRAPHIC
M.cell_size = {w  = 16, h = 16 }

---@param size integer
---@return userdata
local function create_new_buffer(size)
	return buffer.create(size, {
		{ name = hash(POS_STREAM), type = buffer.VALUE_TYPE_FLOAT32, count = 3 },
		{ name = hash(TEX_STREAM), type = buffer.VALUE_TYPE_FLOAT32, count = 2 }
	})
end

---@param tile_id integer
---@return number, boolean, boolean
local function get_tile_id(tile_id)
	local id = bit.band(0xFFFFFFF, tile_id)
	local flags = tile_id - id
	flags = bit.rshift(flags, 28)
	return id, bit.band(flags, 8) > 1, bit.band(flags, 4) > 1
end

---returns tile region inside tileset (all values range are 0 ~ 1)
---@param tile integer
---@param flip_h nil|boolean horizontal flip
---@param flip_v nil|boolean vertical flip
---@return number, number, number, number
local function get_tex_coord(tile, flip_h, flip_v)
	if tile == 0 then -- empty tile
		return 0, 0, 0, 0
	end
	local x, y = tileset[tile].tu, tileset[tile].tv
	local w, h = tileset[tile].tw, tileset[tile].th
	if flip_h then
		x = x + w
		w = -w
	end
	if flip_v then
		y = y + h
		h = -h
	end
	return x, y, w, h
end

---@param tile_id integer
---@return number, number, number
local function get_pos_coord(tile_id, z)
	if tile_id == 0 then -- empty tile
		return 0, 0, 0
	end
	return tileset[tile_id].cw, tileset[tile_id].ch, z
end

---sets tile region inside tileset (all values range are 0 ~ 1)
---@param stream userdata|table
---@param offset integer tile buffer offset
---@param x number tile x coord
---@param y number tile y coord
---@param w number tile width
---@param h number tile height
local function set_tex_vertices(stream, offset, x, y, w, h)
	stream[offset + 01], stream[offset + 02] = x,   y
	stream[offset + 03], stream[offset + 04] = x+w, y
	stream[offset + 05], stream[offset + 06] = x+w, y+h
	--
	stream[offset + 07], stream[offset + 08] = x,   y
	stream[offset + 09], stream[offset + 10] = x+w, y+h
	stream[offset + 11], stream[offset + 12] = x,   y+h
end

---sets tile region inside world
---@param stream userdata|table
---@param offset integer tile buffer offset
---@param x integer tile x coord
---@param y integer tile y coord
---@param w integer tile width
---@param h integer tile height
---@param z number tile z-index
local function set_pos_vertices(stream, offset, x, y, w, h, z)
	--[[
		       0-1-2  0-2-3
		3---2      2  3---2
		|2 /|     /|  |2 /
		|/ 1|    /1|  |/
		0---1  0---1  0
	--]]
	if M.mode == M.ISOMETRIC then
		local iso_x, iso_y = (x - y) * 0.5 - 0.5, (x + y) * 0.5
		z = M.y_sort(z, x, y)

		stream[offset + 01], stream[offset + 02], stream[offset + 03] = iso_x,   iso_y,   z
		stream[offset + 04], stream[offset + 05], stream[offset + 06] = iso_x+w, iso_y,   z
		stream[offset + 07], stream[offset + 08], stream[offset + 09] = iso_x+w, iso_y+h, z
		--
		stream[offset + 10], stream[offset + 11], stream[offset + 12] = iso_x,   iso_y,   z
		stream[offset + 13], stream[offset + 14], stream[offset + 15] = iso_x+w, iso_y+h, z
		stream[offset + 16], stream[offset + 17], stream[offset + 18] = iso_x,   iso_y+h, z
	else
		stream[offset + 01], stream[offset + 02], stream[offset + 03] = x,       y,       z
		stream[offset + 04], stream[offset + 05], stream[offset + 06] = x+w,     y,       z
		stream[offset + 07], stream[offset + 08], stream[offset + 09] = x+w,     y+h,     z
		--
		stream[offset + 10], stream[offset + 11], stream[offset + 12] = x,       y,       z
		stream[offset + 13], stream[offset + 14], stream[offset + 15] = x+w,     y+h,     z
		stream[offset + 16], stream[offset + 17], stream[offset + 18] = x,       y+h,     z
	end
end

---@param layer_id string|integer|hash
---@param pos vector3 xyz coordinate of layer
---@param width integer layer width
---@param height integer layer height
---@param visible boolean layer visibility
function M.add_layer(layer_id, pos, width, height, visible)
	if M.has_layer(layer_id) then
		print(string.format("failed to add layer: %s already exists", layer_id))
		return
	end

	local id = factory.create("/tilemap#factory", pos)
	msg.post(id, not visible and "disable" or "enable")
	local mesh = msg.url(nil, id, "mesh")
	local buffer_id = "/".. layer_id .. ".bufferc"
	local new_buffer = resource.create_buffer(buffer_id, { buffer = create_new_buffer(1) })
	go.set(mesh, "vertices", new_buffer)

	local layer = {
		id = id,
		tiles = {},
		size = {width, height},
		mesh = new_buffer,
		buffer = create_new_buffer(width * height * (POS_VERT_COUNT / 2)),
		visible = visible,
		z_index = pos.z,
	}

	-- fill streams with zeros
	local fill = function (stream, vertices)
		for k, _ in ipairs(vertices) do
			stream[k] = vertices[k] end
		end
	local stream = {}
	for i = 1, width * height * (POS_VERT_COUNT / 2) do	stream[i] = 0 end
	fill(buffer.get_stream(layer.buffer, POS_STREAM), stream)
	fill(buffer.get_stream(layer.buffer, TEX_STREAM), stream)

	-- finally, add to layers table
	layers[layer_id] = layer
end

---@param layer_id any
function M.clear_layer(layer_id)
	local layer = layers[layer_id]
	local stream = buffer.get_stream(layer.buffer, TEX_STREAM)
	for i = 1, layer.size.x * layer.size.y * TEX_VERT_COUNT do
		stream[i] = 0
	end
	resource.set_buffer(layer.mesh, layer.buffer)
end

---@param layer_id any
---@return boolean
function M.has_layer(layer_id)
	return layers[layer_id] ~= nil
end

---@param layer_id any
function M.remove_layer(layer_id)
	go.delete(layers[layer_id].id)
	layers[layer_id] = nil
end

---@return integer
function M.get_layer_count()
	local c = 0
	for _ in pairs(layers) do
		c = c + 1
	end
	return c
end

---@param layer_id any
---@param visible boolean
function M.set_layer_visible(layer_id, visible)
	layers[layer_id].visible = visible
	msg.post(layers[layer_id].id, not visible and "disable" or "enable")
end

---@param layer_id any
---@return boolean
function M.is_layer_visible(layer_id)
	return layers[layer_id].visible
end

---@param tile_layer table
function M.load_layer(tile_layer)
	local layer = layers[tile_layer.name]
	local tile_count = #tile_layer.data

	for y = 0, tile_layer.height-1 do
		for x = 0, tile_layer.width-1 do
			local idx = x + tile_layer.width * y
			local tile, hf, vf = tile_layer.data[tile_count - idx], false, false
			if tile > #tileset then
				tile, hf, vf  = get_tile_id(tile)
			end
			layer.tiles[1 + idx] = tile
			set_pos_vertices(buffer.get_stream(layer.buffer, POS_STREAM), idx * POS_VERT_COUNT, y, x, get_pos_coord(tile, layer.z_index))
			set_tex_vertices(buffer.get_stream(layer.buffer, TEX_STREAM), idx * TEX_VERT_COUNT, get_tex_coord(tile, hf, vf))
		end
	end

	resource.set_buffer(layer.mesh, layer.buffer)
end

---@param layer_id any
---@param x integer tile x coord
---@param y integer tile y coord
---@param tile integer tile id
---@param flip_h nil|boolean horizontal flip
---@param flip_v nil|boolean vertical flip
function M.set_tile(layer_id, x, y, tile, flip_h, flip_v)
	if not M.has_tile(layer_id, x, y) then
		print(string.format("failed to set_tile: %s %s doens't exists", x, y))
		return
	end

	local layer = layers[layer_id]
	local offset = x + layer.size.x * y
	local pos = buffer.get_stream(layer.buffer, POS_STREAM)
	local tex = buffer.get_stream(layer.buffer, TEX_STREAM)
	set_pos_vertices(pos, offset * POS_VERT_COUNT, y, x, get_pos_coord(tile, layer.z_index))
	set_tex_vertices(tex, offset * TEX_VERT_COUNT, get_tex_coord(tile, flip_h, flip_v))
	resource.set_buffer(layer.mesh, layer.buffer)
end

---@param layer_id any
---@param x integer tile x coord
---@param y integer tile y coord
---@return integer
function M.get_tile(layer_id, x, y)
	if not M.has_tile(layer_id, x, y) then
		return 0
	end

	local layer = layers[layer_id]
	return layer.tiles[x + layer.size.x * y]
end

---@param layer_id any
---@param x integer tile x coord
---@param y integer tile y coord
---@return table
function M.get_tile_info(layer_id, x, y)
	if not M.has_layer(layer_id) then
		print(string.format("layer not found: %s", layer_id))
		return {}
	end

	local r = {
		tile = 0,
		hf = false,
		vf = false,
	}
	local layer = layers[layer_id]
	local tile = layer.tiles[x + layer.size.x * y]
	if tile > #tileset then
		r.tile, r.hf, r.vf = get_tile_id(tile)
	end
	return r
end

---@param layer_id any
---@param z number
function M.set_layer_z(layer_id, z)
	local pos = go.get_position(layers[layer_id].id)
	pos.z = z
	go.set_position(pos, layers[layer_id].id)
end

---@param layer_id any
---@return number
function M.get_layer_z(layer_id)
	return go.get_position(layers[layer_id].id).z
end

---@param layer_id any
---@return table
function M.get_tiles(layer_id)
	if M.has_layer(layer_id) then
		print(string.format("layer not found: %s", layer_id))
		return {}
	end

	-- returns copy of original
	local r = {}
	for i, t in ipairs(layers[layer_id].tiles) do
		if t > #tileset then
			t = get_tile_id(t) -- fix rotation
		end
		r[i] = t
	end
	return r
end

---@param layer_id any
---@return integer, integer, integer, integer
function M.get_rect(layer_id)
	local layer = layers[layer_id]
	local pos = go.get_position(layer_id.id)
	return pos.x, pos.y, layer.size.x, layer.size.y
end

---@param x integer tile x coord
---@param y integer tile y coord
---@return number, number
function M.tile_to_world(x, y)
	if M.mode == M.ISOMETRIC then
		local hw, hh = M.cell_size[1] / 2, M.cell_size[2] / 2
		return (x - y) * hw, (x + y) * hh
	end
	return x * M.cell_size[1], y * M.cell_size[2]
end

---@param x number world x coord
---@param y number world y coord
---@return integer, integer
function M.world_to_tile(x, y)
	if M.mode == M.ISOMETRIC then
		local hw, hh = M.cell_size[1] / 2, M.cell_size[2] / 2
		local ix = (x / hw + y / hh) * 0.5
		local iy = -(x / hw - y / hh) * 0.5
		return math.floor(ix), math.floor(iy)
	end
	return math.floor(x / M.cell_size[1]), math.floor(y / M.cell_size[2])
end

---@param layer_id any
---@param x integer tile x coord
---@param y integer tile y coord
---@return boolean
function M.has_tile(layer_id, x, y)
	local size = layers[layer_id].size
	return x >= 0 and x <= (-1 + size.x) and y >= 0 and y <= (-1 + size.y)
end

---@param layer_z number
---@param x integer tile x coord
---@param y integer tile y coord
---@return number
function M.y_sort(layer_z, x, y)
	return layer_z - (x + y) * 0.0001
end

function M.new_tileset()
	local tiles = {}
	local add_tile = function (tile)
		tiles[#tiles+1] = tile
	end
	local has_tile = function (id)
		return tiles[id] ~= nil
	end
	local get_tile = function (id)
		return tiles[id]
	end
	local load_tiled = function (data)
		-- precalculate all tiles rects
		local w, h = data.meta.size.w, data.meta.size.h
		for _, rect in ipairs(data.meta.slices) do
			local bounds = rect.keys[1].bounds
			local tile = {
				u = bounds.x / w,               -- texture u
				v = bounds.y / h,               -- texture v
				w = bounds.w / w,               -- texture w
				h = bounds.h / h,               -- texture h
				cw = bounds.w / M.cell_size[1], -- cell width
				ch = bounds.h / M.cell_size[2], -- cell height
			}
			tile.v = 1 - (tile.v + tile.h) -- use topleft as 0,0 (invert coord)
			add_tile(tile)
		end
	end

	local ts = {
		size = {},
		texture = nil,
		tiles = tiles,
		add_tile = add_tile,
		get_tile = get_tile,
		has_tile = has_tile,
		load_tiled = load_tiled,
	}
	return ts
end

return M
