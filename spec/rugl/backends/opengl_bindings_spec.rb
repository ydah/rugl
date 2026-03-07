# frozen_string_literal: true

RSpec.describe Rugl::Backends::OpenGLBindingsGL do
  let(:target) do
    calls = []

    Module.new.tap do |mod|
      mod.const_set(:GL_COLOR_BUFFER_BIT, 0x4000)
      mod.const_set(:GL_INFO_LOG_LENGTH, 0x8B84)

      mod.define_singleton_method(:calls) { calls }
      mod.define_singleton_method(:glClear) do |mask|
        calls << [:glClear, mask]
      end
      mod.define_singleton_method(:glShaderSource) do |shader_id, count, sources, lengths|
        calls << [:glShaderSource, shader_id, count, sources, lengths]
      end
      mod.define_singleton_method(:glGetShaderiv) do |shader_id, pname, buffer|
        calls << [:glGetShaderiv, shader_id, pname]
        buffer[0, Fiddle::SIZEOF_INT] = [5].pack("i!")
      end
      mod.define_singleton_method(:glGetShaderInfoLog) do |shader_id, buffer_size, length_buffer, log_buffer|
        calls << [:glGetShaderInfoLog, shader_id, buffer_size]
        message = "nope"
        length_buffer[0, Fiddle::SIZEOF_INT] = [message.bytesize].pack("i!")
        log_buffer[0, message.bytesize] = message
      end
      mod.define_singleton_method(:glGenBuffers) do |count, buffer|
        calls << [:glGenBuffers, count]
        buffer[0, Fiddle::SIZEOF_INT * count] = [42].pack("I!*")
      end
      mod.define_singleton_method(:glDeleteBuffers) do |count, buffer|
        calls << [:glDeleteBuffers, count, buffer.unpack("I!*").first(count)]
      end
    end
  end

  subject(:adapter) { described_class.new(target) }

  it "maps prefixed constants and method names" do
    expect(adapter.const_get(:COLOR_BUFFER_BIT)).to eq(0x4000)

    adapter.Clear(0x4000)

    expect(target.calls).to include([:glClear, 0x4000])
    expect(adapter).to respond_to(:clear)
  end

  it "adapts shader source and info log helpers" do
    storage = [0]

    adapter.GetShaderiv(7, 9, storage)

    expect(storage).to eq([5])
    expect(adapter.GetShaderInfoLog(7)).to eq("nope")

    adapter.ShaderSource(7, "void main() {}")

    shader_source_call = target.calls.find { |entry| entry.first == :glShaderSource }
    expect(shader_source_call[2]).to eq(1)
    expect(shader_source_call[4]).to be_nil
  end

  it "normalizes id generation and deletion" do
    expect(adapter.GenBuffers(1)).to eq(42)

    storage = [0]
    adapter.GenBuffers(1, storage)
    adapter.DeleteBuffers(1, [42])
    adapter.DeleteBuffers(42)

    expect(storage).to eq([42])
    expect(target.calls).to include([:glDeleteBuffers, 1, [42]])
  end
end

RSpec.describe Rugl::Backends::OpenGLBindingsGLFW do
  let(:window) { Object.new }

  let(:target) do
    calls = []
    current_window = window

    Module.new.tap do |mod|
      mod.const_set(:GLFW_CONTEXT_VERSION_MAJOR, 0x0002_2002)

      mod.define_singleton_method(:calls) { calls }
      mod.define_singleton_method(:glfwInit) do
        calls << [:glfwInit]
        1
      end
      mod.define_singleton_method(:glfwWindowHint) do |name, value|
        calls << [:glfwWindowHint, name, value]
      end
      mod.define_singleton_method(:glfwCreateWindow) do |width, height, title, monitor, share|
        calls << [:glfwCreateWindow, width, height, title, monitor, share]
        current_window
      end
      mod.define_singleton_method(:glfwWindowShouldClose) do |value|
        calls << [:glfwWindowShouldClose, value]
        1
      end
      mod.define_singleton_method(:glfwGetWindowSize) do |_value, width_buffer, height_buffer|
        width_buffer[0, Fiddle::SIZEOF_INT] = [800].pack("i!")
        height_buffer[0, Fiddle::SIZEOF_INT] = [600].pack("i!")
      end
      mod.define_singleton_method(:glfwGetFramebufferSize) do |_value, width_buffer, height_buffer|
        width_buffer[0, Fiddle::SIZEOF_INT] = [1600].pack("i!")
        height_buffer[0, Fiddle::SIZEOF_INT] = [1200].pack("i!")
      end
    end
  end

  subject(:adapter) { described_class.new(target) }

  it "maps constants, booleans, and out params" do
    expect(adapter.const_get(:CONTEXT_VERSION_MAJOR)).to eq(0x0002_2002)
    expect(adapter.Init).to be(true)
    expect(adapter.CreateWindow(640, 480, "demo", nil, nil)).to eq(window)
    expect(adapter.WindowShouldClose(window)).to be(true)
    expect(adapter.GetWindowSize(window)).to eq([800, 600])
    expect(adapter.GetFramebufferSize(window)).to eq([1600, 1200])

    adapter.WindowHint(1, 2)

    expect(target.calls).to include([:glfwWindowHint, 1, 2])
  end
end
