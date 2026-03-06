# frozen_string_literal: true

RSpec.describe Rugl::Context do
  let(:fake_gl) do
    Class.new.tap do |klass|
      klass.const_set(:COLOR_BUFFER_BIT, 0x4000)
      klass.const_set(:DEPTH_BUFFER_BIT, 0x0100)
      klass.const_set(:STENCIL_BUFFER_BIT, 0x0400)
      klass.const_set(:RGBA, 0x1908)
      klass.const_set(:UNSIGNED_BYTE, 0x1401)
      klass.const_set(:NO_ERROR, 0)

      class << klass
        attr_reader :calls
      end

      klass.instance_variable_set(:@calls, [])

      klass.define_singleton_method(:record) do |name, *args|
        @calls << [name, args]
      end

      klass.define_singleton_method(:ClearColor) do |*args|
        record(:ClearColor, *args)
      end

      klass.define_singleton_method(:ClearDepth) do |*args|
        record(:ClearDepth, *args)
      end

      klass.define_singleton_method(:ClearStencil) do |*args|
        record(:ClearStencil, *args)
      end

      klass.define_singleton_method(:Clear) do |*args|
        record(:Clear, *args)
      end

      klass.define_singleton_method(:ReadPixels) do |*args|
        record(:ReadPixels, *args)
      end

      klass.define_singleton_method(:GetError) do
        0
      end
    end
  end

  let(:fake_glfw) do
    Class.new.tap do |klass|
      klass.const_set(:CONTEXT_VERSION_MAJOR, 0)
      klass.const_set(:CONTEXT_VERSION_MINOR, 1)
      klass.const_set(:OPENGL_FORWARD_COMPAT, 2)
      klass.const_set(:OPENGL_PROFILE, 3)
      klass.const_set(:OPENGL_CORE_PROFILE, 4)
      klass.const_set(:SAMPLES, 5)

      class << klass
        attr_reader :calls
      end

      klass.instance_variable_set(:@calls, [])

      klass.define_singleton_method(:record) do |name, *args|
        @calls << [name, args]
      end

      klass.define_singleton_method(:Init) do
        record(:Init)
        true
      end

      klass.define_singleton_method(:WindowHint) do |*args|
        record(:WindowHint, *args)
      end

      klass.define_singleton_method(:CreateWindow) do |width, height, title, _monitor, _share|
        record(:CreateWindow, width, height, title)
        Object.new
      end

      klass.define_singleton_method(:MakeContextCurrent) do |window|
        record(:MakeContextCurrent, window)
      end

      klass.define_singleton_method(:PollEvents) do
        record(:PollEvents)
      end

      klass.define_singleton_method(:SwapBuffers) do |window|
        record(:SwapBuffers, window)
      end

      klass.define_singleton_method(:WindowShouldClose) do |_window|
        false
      end

      klass.define_singleton_method(:GetWindowSize) do |_window|
        [320, 240]
      end

      klass.define_singleton_method(:GetFramebufferSize) do |_window|
        [640, 480]
      end

      klass.define_singleton_method(:DestroyWindow) do |window|
        record(:DestroyWindow, window)
      end

      klass.define_singleton_method(:Terminate) do
        record(:Terminate)
      end
    end
  end

  it "runs a frame loop and yields context data" do
    ctx = described_class.new(gl: fake_gl, glfw: fake_glfw, auto_init: true, width: 320, height: 240)
    ticks = []

    cancel = ctx.frame(max_frames: 2) do |frame_context|
      ticks << frame_context[:tick]
    end

    expect(ticks).to eq([1, 2])
    expect(cancel).to respond_to(:call)
  ensure
    ctx&.destroy
  end

  it "clears color/depth/stencil and reads pixels" do
    ctx = described_class.new(gl: fake_gl, auto_init: false, width: 2, height: 2)

    ctx.clear(color: [0.1, 0.2, 0.3, 1.0], depth: 1.0, stencil: 0)
    pixels = ctx.read(width: 2, height: 2)

    clear_call = fake_gl.calls.find { |entry| entry.first == :Clear }
    expect(clear_call).not_to be_nil
    expect(pixels.bytesize).to eq(16)
  ensure
    ctx&.destroy
  end

  it "tracks and destroys leaked resources" do
    resource = Struct.new(:destroyed) do
      def destroyed?
        destroyed
      end

      def destroy
        self.destroyed = true
      end
    end.new(false)

    ctx = described_class.new(auto_init: false)
    ctx.register_resource(resource)

    expect { ctx.destroy }.to output(/Resource leak detected/).to_stderr
    expect(resource.destroyed?).to be(true)
  end
end
