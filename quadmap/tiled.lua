local Tiled = {}

---@param path string
function Tiled:new(path)
    local tiled = {
		_data = {},
		_path = path,
	}

	---@return table
	function tiled:load_json(path)
		local data, err = sys.load_resource(path)
		if data then
			return json.decode(data) or {}
		end
		print(string.format("failed to load json: %s", err))
		return {}
	end

	---@return string
	function tiled:get_type()
		return self._data.type
	end

	---@return string
	function tiled:get_version()
		return self._data.version
	end

	tiled._data = tiled:load_json(path)
    return setmetatable(tiled, { __index = self })
end

---@param path string
function Tiled:new_map(path)
    local map = Tiled:new(path)
	setmetatable(map, {__index = self})

	---@return integer
	function map:get_compression()
		return self._data.compressionlevel
	end

	---@return integer, integer
	function map:get_size()
		return self._data.width, self._data.height
	end

	---@return integer, integer
	function map:get_tile_size()
		return self._data.tilewidth, self._data.tileheight
	end

	---@return table
	function map:get_layers()
		return self._data.layers
	end

	---@return string
	function map:get_orientation()
		return self._data.orientation
	end

	---@return string
	function map:get_render_order()
		return self._data.renderorder
	end

	---@return table
	function map:get_tilesets()
		return self._data.tilesets
	end

	---@return boolean
	function map:is_infinite()
		return self._data.inifite
	end

	return map
end

---@param path string
function Tiled:new_tileset(path)
	local tileset = Tiled:new(path)
	setmetatable(tileset, {__index = self})

	---@return integer
	function tileset:get_colums()
		return self._data.colums
	end

	---@return table
	function tileset:get_grid()
		return self._data.grid
	end

	---@return string
	function tileset:get_image()
		return self._data.image
	end

	---@return integer, integer
	function tileset:get_image_size()
		return self._data.imagewidth, self._data.imageheight
	end

	---@return integer
	function tileset:get_margin()
		return self._data.margin
	end

	---@return integer
	function tileset:get_spacing()
		return self._data.spacing
	end

	---@return integer, integer
	function tileset:get_tilesize()
		return self._data.tilewidth, self._data.tileheight
	end

	---@return integer
	function tileset:get_tilecount()
		return self._data.tilecount
	end

	---@return integer, integer
	function tileset:get_size()
		return self._data.colums, self._data.tilecount / self._data.colums
	end

	return tileset
end

return Tiled
