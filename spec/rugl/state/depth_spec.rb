# frozen_string_literal: true

RSpec.describe Rugl::State::Depth do
  let(:gl) { build_fake_gl }

  it "applies depth test options" do
    described_class.apply(
      gl: gl,
      params: {
        enable: true,
        mask: false,
        func: :lequal,
        range: [0.1, 0.9]
      }
    )

    expect(gl.calls.map(&:first)).to include(:Enable, :DepthMask, :DepthFunc, :DepthRange)
  end
end
