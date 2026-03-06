# frozen_string_literal: true

RSpec.describe Rugl::State::Blend do
  let(:gl) { build_fake_gl }

  it "enables blend and applies blend parameters" do
    described_class.apply(
      gl: gl,
      params: {
        enable: true,
        func: { src: :src_alpha, dst: :one_minus_src_alpha },
        equation: :add,
        color: [0.1, 0.2, 0.3, 1.0]
      }
    )

    call_names = gl.calls.map(&:first)
    expect(call_names).to include(:Enable, :BlendFuncSeparate, :BlendEquationSeparate, :BlendColor)
  end

  it "disables blend when not enabled" do
    described_class.apply(gl: gl, params: { enable: false })

    expect(gl.calls.map(&:first)).to include(:Disable)
  end
end
