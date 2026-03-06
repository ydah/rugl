# frozen_string_literal: true

RSpec.describe Rugl::Resources::Renderbuffer do
  let(:gl) { build_fake_gl }
  let(:context) { Rugl::Context.new(gl: gl, auto_init: false) }

  after do
    context.destroy
  end

  it "creates, resizes, and destroys renderbuffers" do
    renderbuffer = described_class.new(context, width: 64, height: 64, format: :depth_component24)

    renderbuffer.resize(128, 128)
    renderbuffer.destroy

    expect(gl.calls.map(&:first)).to include(:GenRenderbuffers, :RenderbufferStorage, :DeleteRenderbuffers)
    expect(renderbuffer.destroyed?).to be(true)
  end
end
