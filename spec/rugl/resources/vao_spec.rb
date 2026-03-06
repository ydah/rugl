# frozen_string_literal: true

RSpec.describe Rugl::Resources::Vao do
  let(:gl) { build_fake_gl }
  let(:context) { Rugl::Context.new(gl: gl, auto_init: false) }

  after do
    context.destroy
  end

  it "creates VAO and configures vertex attributes" do
    vao = described_class.new(context)
    buffer = Rugl::Resources::Buffer.new(context, [0.0, 1.0, 2.0, 3.0])

    vao.setup_attribute(location: 0, buffer: buffer, size: 2, type: :float)
    vao.destroy
    buffer.destroy

    expect(gl.calls.map(&:first)).to include(:GenVertexArrays, :VertexAttribPointer, :EnableVertexAttribArray, :DeleteVertexArrays)
  end
end
