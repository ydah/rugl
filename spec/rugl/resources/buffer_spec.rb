# frozen_string_literal: true

RSpec.describe Rugl::Resources::Buffer do
  let(:gl) { build_fake_gl }
  let(:context) { Rugl::Context.new(gl: gl, auto_init: false) }

  after do
    context.destroy
  end

  it "creates, updates, and destroys GPU buffers" do
    buffer = described_class.new(context, [[1, 2], [3, 4]])

    expect(buffer.length).to eq(4)
    expect(buffer.byte_length).to eq(16)

    buffer.update(data: [5, 6])
    buffer.subdata([7], offset: 0)
    buffer.destroy

    expect(buffer.destroyed?).to be(true)
    expect(gl.calls.map(&:first)).to include(:GenBuffers, :BufferData, :BufferSubData, :DeleteBuffers)
  end

  it "rejects operations after destroy" do
    buffer = described_class.new(context, [1, 2, 3])
    buffer.destroy

    expect { buffer.bind }.to raise_error(Rugl::ResourceError, /destroyed buffer/)
  end
end
