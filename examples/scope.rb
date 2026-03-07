# frozen_string_literal: true

require_relative "example_helper"

rugl = Rugl.create(width: 800, height: 600, title: "Rugl Scope")

draw_triangle = rugl.command(
  vert: <<~GLSL,
    #version 410 core
    layout(location = 0) in vec2 position;
    uniform vec2 offset;
    void main() {
      gl_Position = vec4(position + offset, 0.0, 1.0);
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
    position: rugl.buffer([[-0.2, -0.2], [0.2, -0.2], [0.0, 0.2]])
  },
  uniforms: {
    offset: Rugl.prop(:offset),
    color: Rugl.prop(:color)
  },
  count: 3
)

scope = rugl.command(
  vert: <<~GLSL,
    #version 410 core
    void main() {
      gl_Position = vec4(0.0);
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
  uniforms: {
    color: Rugl.prop(:color)
  },
  count: 0,
  viewport: { x: 0, y: 0, width: Rugl.context(:viewport_width), height: Rugl.context(:viewport_height) },
  depth: { enable: false }
)

rugl.frame do |ctx|
  rugl.clear(color: [0.08, 0.08, 0.1, 1.0], depth: 1.0)
  t = ctx[:time]

  scope.call(color: [0.95, 0.6, 0.2, 1.0]) do
    draw_triangle.call(offset: [Math.cos(t) * 0.35, 0.0], color: [0.9, 0.2, 0.3, 1.0])
    draw_triangle.call(offset: [0.0, Math.sin(t * 1.3) * 0.35], color: [0.2, 0.8, 0.9, 1.0])
  end
end
