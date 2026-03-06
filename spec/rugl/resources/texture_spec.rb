# frozen_string_literal: true

RSpec.describe Rugl::Resources::Texture do
  let(:gl) { build_fake_gl }
  let(:context) { Rugl::Context.new(gl: gl, auto_init: false) }

  after do
    context.destroy
  end

  it "creates, updates, resizes, and destroys textures" do
    texture = described_class.new(
      context,
      width: 2,
      height: 2,
      min_filter: :nearest,
      mag_filter: :linear,
      wrap_s: :repeat,
      wrap_t: :clamp_to_edge,
      mipmap: true
    )

    texture.update(data: Array.new(16, 255))
    texture.subimage(data: Array.new(4, 128), x: 0, y: 0, width: 1, height: 1)
    texture.resize(4, 4)
    texture.destroy

    expect(texture.destroyed?).to be(true)
    expect(gl.calls.map(&:first)).to include(:GenTextures, :TexImage2D, :TexSubImage2D, :GenerateMipmap, :DeleteTextures)
  end
end
