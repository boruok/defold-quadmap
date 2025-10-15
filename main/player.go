components {
  id: "actor"
  component: "/main/player.script"
}
embedded_components {
  id: "body"
  type: "sprite"
  data: "default_animation: \"idle\"\n"
  "material: \"/materials/sprite_pixel.material\"\n"
  "textures {\n"
  "  sampler: \"texture_sampler\"\n"
  "  texture: \"/main/player.tilesource\"\n"
  "}\n"
  ""
  position {
    y: 16.0
  }
}
