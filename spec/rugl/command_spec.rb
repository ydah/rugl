# frozen_string_literal: true

RSpec.describe Rugl::Command do
  let(:gl) { build_fake_gl }
  let(:context) { Rugl::Context.new(gl: gl, auto_init: false) }

  let(:vertex_shader) do
    <<~GLSL
      #version 410 core
      layout(location = 0) in vec2 position;
      void main() {
        gl_Position = vec4(position, 0.0, 1.0);
      }
    GLSL
  end

  let(:fragment_shader) do
    <<~GLSL
      #version 410 core
      uniform vec4 color;
      out vec4 fragColor;
      void main() {
        fragColor = color;
      }
    GLSL
  end

  after do
    context.destroy
  end

  it "compiles and executes a one-shot command" do
    position_buffer = context.buffer([[-1, -1], [1, -1], [1, 1]])
    command = context.command(
      vert: vertex_shader,
      frag: fragment_shader,
      attributes: {
        position: position_buffer
      },
      uniforms: {
        color: Rugl.prop(:color)
      },
      count: 3
    )

    command.call(color: [1.0, 0.0, 0.0, 1.0])

    call_names = gl.calls.map(&:first)
    expect(call_names).to include(:UseProgram, :Uniform4f, :DrawArrays)
    command.destroy
    position_buffer.destroy
  end

  it "executes batch draws with shared state" do
    position_buffer = context.buffer([[-1, -1], [1, -1], [1, 1]])
    command = context.command(
      vert: vertex_shader,
      frag: fragment_shader,
      attributes: {
        position: position_buffer
      },
      uniforms: {
        color: Rugl.prop(:color)
      },
      count: 3
    )

    command.call([
      { color: [1.0, 0.0, 0.0, 1.0] },
      { color: [0.0, 1.0, 0.0, 1.0] }
    ])

    draw_calls = gl.calls.count { |name, _args| name == :DrawArrays }
    expect(draw_calls).to eq(2)
    command.destroy
    position_buffer.destroy
  end

  it "executes indexed draws and dynamic counts" do
    position_buffer = context.buffer([[-1, -1], [1, -1], [1, 1]])
    index_buffer = context.elements(data: [0, 1, 2], type: :uint16)
    command = context.command(
      vert: vertex_shader,
      frag: fragment_shader,
      attributes: {
        position: position_buffer
      },
      elements: index_buffer,
      uniforms: {
        color: Rugl.prop(:color)
      },
      count: Rugl.prop(:count)
    )

    command.call(color: [0.0, 0.0, 1.0, 1.0], count: 3)

    expect(gl.calls.map(&:first)).to include(:DrawElements)
    command.destroy
    index_buffer.destroy
    position_buffer.destroy
  end

  it "supports scoped execution with inherited props" do
    position_buffer = context.buffer([[-1, -1], [1, -1], [1, 1]])
    child = context.command(
      vert: vertex_shader,
      frag: fragment_shader,
      attributes: {
        position: position_buffer
      },
      uniforms: {
        color: Rugl.prop(:color)
      },
      count: 3
    )

    parent = context.command(
      vert: vertex_shader,
      frag: fragment_shader,
      uniforms: {
        color: Rugl.prop(:color)
      },
      count: 0,
      depth: { enable: true }
    )

    parent.call(color: [0.2, 0.3, 0.4, 1.0]) do
      child.call
    end

    expect(gl.calls.map(&:first)).to include(:DrawArrays)
    child.destroy
    parent.destroy
    position_buffer.destroy
  end
end

RSpec.describe Rugl::CommandCompiler do
  let(:gl) { build_fake_gl }
  let(:context) { Rugl::Context.new(gl: gl, auto_init: false) }

  after do
    context.destroy
  end

  it "caches programs for identical shader pairs" do
    compiler = described_class.new(context)
    options = {
      vert: "void main(){gl_Position=vec4(0.0);}",
      frag: "out vec4 c; void main(){c=vec4(1.0);}"
    }

    command_a = compiler.compile(options.merge(count: 0))
    command_b = compiler.compile(options.merge(count: 0))

    expect(command_a).to be_a(Rugl::Command)
    expect(command_b).to be_a(Rugl::Command)
    expect(context.shader_cache.length).to eq(1)
    command_a.destroy
    command_b.destroy
  end

  it "raises errors for invalid command definitions" do
    compiler = described_class.new(context)

    expect { compiler.compile({}) }.to raise_error(Rugl::CommandError, /requires :vert/)
  end
end
