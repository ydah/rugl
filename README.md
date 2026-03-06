# Rugl

Functional OpenGL for Ruby, inspired by the design of [`regl`](https://github.com/regl-project/regl).

Rugl lets you declare draw commands as immutable hashes and execute them with dynamic runtime props. It focuses on:

- command-based rendering (`rugl.command(...)`)
- explicit GPU resource lifecycle (`buffer`, `texture`, `framebuffer`, ...)
- state diffing (`depth`, `blend`, `cull`, ...) to minimize redundant GL calls

## Installation

### System dependencies

`rugl` itself depends on OpenGL bindings.  
If you want to create a default window/context via GLFW, install GLFW + OpenGL development libraries.

```bash
# Ubuntu / Debian
sudo apt-get install libglfw3-dev libgl1-mesa-dev

# macOS
brew install glfw
```

### Gem install

```bash
gem install rugl
```

Or in your `Gemfile`:

```ruby
gem "rugl", git: "https://github.com/ydah/rugl"
# Optional: default window/context backend
gem "glfw"
```

## Quick Start

```ruby
require "rugl"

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
  draw_triangle.call(
    color: [Math.cos(t), Math.sin(t * 0.8), Math.cos(t * 0.3), 1.0]
  )
end
```

## Core API

### Command

```ruby
command = rugl.command(
  vert: "...",
  frag: "...",
  attributes: { position: rugl.buffer([...]) },
  uniforms: { color: Rugl.prop(:color) },
  count: 3,
  depth: { enable: true },
  blend: { enable: true }
)

command.call(color: [1, 0, 0, 1])
command.call([{ color: [1, 0, 0, 1] }, { color: [0, 1, 0, 1] }])
```

### Dynamic values

```ruby
Rugl.prop(:name)      # runtime props
Rugl.context(:tick)   # frame context
Rugl.this(:model)     # scoped props
```

### Resources

```ruby
buffer = rugl.buffer(data: [[0, 0], [1, 0], [0, 1]], usage: :dynamic)
index = rugl.elements(data: [0, 1, 2], type: :uint16)
texture = rugl.texture(width: 256, height: 256, mipmap: true)
fbo = rugl.framebuffer(width: 512, height: 512)
```

## Examples

- `examples/triangle.rb`: minimal animated triangle
- `examples/batch.rb`: batch rendering with varying props
- `examples/framebuffer.rb`: offscreen render target usage
- `examples/scope.rb`: scoped state/props inheritance

## regl Mapping

| regl | Rugl |
|---|---|
| `require('regl')()` | `Rugl.create` |
| `regl({...})` | `rugl.command({...})` |
| `regl.prop('x')` | `Rugl.prop(:x)` |
| `regl.frame(cb)` | `rugl.frame { |ctx| ... }` |
| `framebuffer.use(cb)` | `fbo.use { ... }` |

## Development

```bash
bundle install
bundle exec rake      # unit-focused suite (`--tag ~gl`)
bundle exec rake spec # full suite
```

Set `RUGL_SKIP_GL=1` to skip OpenGL-tagged specs where needed.

## License

MIT License.
