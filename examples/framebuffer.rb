# frozen_string_literal: true

require_relative "example_helper"

rugl = Rugl.create(width: 800, height: 600, title: "Rugl Framebuffer")
offscreen = rugl.framebuffer(width: 512, height: 512)

draw_scene = rugl.command(
  vert: <<~GLSL,
    #version 410 core
    layout(location = 0) in vec2 position;
    uniform float time;
    void main() {
      float a = time;
      mat2 r = mat2(cos(a), -sin(a), sin(a), cos(a));
      vec2 p = r * position;
      gl_Position = vec4(p, 0.0, 1.0);
    }
  GLSL
  frag: <<~GLSL,
    #version 410 core
    out vec4 fragColor;
    void main() {
      fragColor = vec4(0.2, 0.8, 0.5, 1.0);
    }
  GLSL
  attributes: {
    position: rugl.buffer([[-0.7, -0.6], [0.7, -0.6], [0.0, 0.8]])
  },
  uniforms: {
    time: Rugl.context(:time)
  },
  count: 3,
  framebuffer: offscreen
)

draw_quad = rugl.command(
  vert: <<~GLSL,
    #version 410 core
    layout(location = 0) in vec2 position;
    layout(location = 1) in vec2 uv;
    out vec2 vUv;
    void main() {
      vUv = uv;
      gl_Position = vec4(position, 0.0, 1.0);
    }
  GLSL
  frag: <<~GLSL,
    #version 410 core
    in vec2 vUv;
    uniform sampler2D tex;
    out vec4 fragColor;
    void main() {
      fragColor = texture(tex, vUv);
    }
  GLSL
  attributes: {
    position: rugl.buffer([[-1, -1], [1, -1], [1, 1], [-1, 1]]),
    uv: rugl.buffer([[0, 0], [1, 0], [1, 1], [0, 1]])
  },
  uniforms: {
    tex: offscreen.color_attachment
  },
  primitive: :triangle_fan,
  count: 4
)

rugl.frame do
  offscreen.use do
    rugl.clear(color: [0.0, 0.0, 0.0, 1.0], depth: 1.0)
    draw_scene.call
  end

  rugl.clear(color: [0.03, 0.03, 0.05, 1.0], depth: 1.0)
  draw_quad.call
end
