# frozen_string_literal: true

require_relative "example_helper"

rugl = Rugl.create(width: 800, height: 600, title: "Rugl Triangle")

draw_triangle = rugl.command(
  vert: <<~GLSL,
    #version 410 core
    layout(location = 0) in vec2 position;
    void main() {
      gl_Position = vec4(position, 0.0, 1.0);
    }
  GLSL
  frag: <<~GLSL,
    #version 410 core
    uniform vec4 color;
    out vec4 fragColor;
    void main() {
      fragColor = color;
    }
  GLSL
  attributes: {
    position: rugl.buffer([[-2, -2], [4, -2], [4, 4]])
  },
  uniforms: {
    color: Rugl.prop(:color)
  },
  count: 3
)

rugl.frame do |ctx|
  rugl.clear(color: [0.0, 0.0, 0.0, 1.0], depth: 1.0)
  t = ctx[:time]
  draw_triangle.call(color: [Math.cos(t), Math.sin(t * 0.8), Math.cos(t * 0.3), 1.0])
end
