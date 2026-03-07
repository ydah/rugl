# frozen_string_literal: true

require_relative "example_helper"

rugl = Rugl.create(width: 960, height: 640, title: "Rugl Batch")

draw_triangle = rugl.command(
  vert: <<~GLSL,
    #version 410 core
    layout(location = 0) in vec2 position;
    uniform vec2 offset;
    void main() {
      gl_Position = vec4(position * 0.08 + offset, 0.0, 1.0);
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
    position: rugl.buffer([[-1, -1], [1, -1], [0, 1]])
  },
  uniforms: {
    color: Rugl.prop(:color),
    offset: Rugl.prop(:offset)
  },
  count: 3,
  blend: {
    enable: true,
    func: { src: :src_alpha, dst: :one_minus_src_alpha }
  }
)

grid_size = 10
cells = grid_size * grid_size

rugl.frame do |ctx|
  rugl.clear(color: [0.06, 0.08, 0.12, 1.0], depth: 1.0)
  t = ctx[:time]

  props = Array.new(cells) do |i|
    x = i % grid_size
    y = i / grid_size
    nx = (x.to_f / (grid_size - 1)) * 2.0 - 1.0
    ny = (y.to_f / (grid_size - 1)) * 2.0 - 1.0

    {
      offset: [nx, ny],
      color: [
        0.5 + 0.5 * Math.cos(t + x * 0.4),
        0.5 + 0.5 * Math.sin(t * 0.8 + y * 0.5),
        0.5 + 0.5 * Math.cos(t * 0.6 + i * 0.1),
        0.85
      ]
    }
  end

  draw_triangle.call(props)
end
