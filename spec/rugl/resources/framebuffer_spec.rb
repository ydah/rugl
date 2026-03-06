# frozen_string_literal: true

RSpec.describe Rugl::Resources::Framebuffer do
  let(:gl) { build_fake_gl }
  let(:context) { Rugl::Context.new(gl: gl, auto_init: false) }

  after do
    context.destroy
  end

  it "creates framebuffer with auto attachments and supports use/resize" do
    framebuffer = described_class.new(context, width: 32, height: 32)

    used = false
    framebuffer.use do
      used = true
    end
    framebuffer.resize(64, 64)
    framebuffer.destroy

    expect(used).to be(true)
    expect(gl.calls.map(&:first)).to include(:GenFramebuffers, :FramebufferTexture2D, :FramebufferRenderbuffer, :CheckFramebufferStatus, :DeleteFramebuffers)
  end

  it "raises when framebuffer is incomplete" do
    gl.set_framebuffer_status(0)

    expect do
      described_class.new(context, width: 16, height: 16)
    end.to raise_error(Rugl::ResourceError, /incomplete/)
  end
end
