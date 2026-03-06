# frozen_string_literal: true

RSpec.describe Rugl do
  it "has a version number" do
    expect(Rugl::VERSION).not_to be_nil
  end

  it "builds a context through .create" do
    context = Rugl.create(auto_init: false)

    expect(context).to be_a(Rugl::Context)
    expect(context.destroyed?).to be(false)
  ensure
    context&.destroy
  end

  it "creates dynamic markers" do
    expect(Rugl.prop(:color)).to be_a(Rugl::Dynamic::Prop)
    expect(Rugl.context(:tick)).to be_a(Rugl::Dynamic::ContextVar)
    expect(Rugl.this(:matrix)).to be_a(Rugl::Dynamic::ThisVar)
  end

  it "defines domain-specific error classes" do
    expect(Rugl::ShaderCompileError.new).to be_a(Rugl::Error)
    expect(Rugl::ProgramLinkError.new).to be_a(Rugl::Error)
    expect(Rugl::CommandError.new).to be_a(Rugl::Error)
    expect(Rugl::ResourceError.new).to be_a(Rugl::Error)
    expect(Rugl::ContextError.new).to be_a(Rugl::Error)
  end
end
