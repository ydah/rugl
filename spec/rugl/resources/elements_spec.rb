# frozen_string_literal: true

RSpec.describe Rugl::Resources::Elements do
  let(:gl) { build_fake_gl }
  let(:context) { Rugl::Context.new(gl: gl, auto_init: false) }

  after do
    context.destroy
  end

  it "builds element buffers with primitive metadata" do
    elements = described_class.new(
      context,
      data: [[0, 1, 2], [2, 1, 3]],
      type: :uint16,
      primitive: :triangles
    )

    expect(elements.count).to eq(6)
    expect(elements.primitive).to eq(:triangles)

    elements.subdata([0, 2, 3], offset: 0)
    elements.destroy

    expect(gl.calls.map(&:first)).to include(:GenBuffers, :BufferData, :BufferSubData, :DeleteBuffers)
  end
end
