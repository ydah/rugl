# frozen_string_literal: true

RSpec.describe Rugl::StateManager do
  let(:gl) { build_fake_gl }
  let(:manager) { described_class.new(gl: gl) }

  it "applies only changed state and restores previous values" do
    previous = manager.apply(
      {
        depth: { enable: true, func: :lequal },
        front_face: :cw,
        viewport: { x: 0, y: 0, width: 100, height: 50 }
      },
      context: { viewport_width: 100, viewport_height: 50 },
      props: {}
    )

    expect(previous.keys).to include(:depth, :front_face, :viewport)
    expect(gl.calls.map(&:first)).to include(:Enable, :DepthFunc, :FrontFace, :Viewport)

    manager.restore(previous)

    expect(gl.calls.map(&:first)).to include(:Disable)
  end

  it "resolves dynamic state values" do
    manager.apply(
      {
        line_width: Rugl.prop(:line_width),
        dither: Rugl.context(:use_dither)
      },
      context: { use_dither: true },
      props: { line_width: 2.5 }
    )

    expect(gl.calls.map(&:first)).to include(:LineWidth, :Enable)
  end
end
