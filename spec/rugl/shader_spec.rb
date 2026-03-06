# frozen_string_literal: true

RSpec.describe Rugl::Shader do
  let(:gl) { build_fake_gl }

  describe ".compile" do
    it "compiles shader when backend reports success" do
      shader_id = described_class.compile(gl: gl, type: :vertex, source: "void main(){}")

      expect(shader_id).to be_a(Integer)
      expect(gl.calls.map(&:first)).to include(:CreateShader, :ShaderSource, :CompileShader)
    end

    it "raises ShaderCompileError when compilation fails" do
      gl.fail_next_shader_compile!

      expect do
        described_class.compile(gl: gl, type: :fragment, source: "broken")
      end.to raise_error(Rugl::ShaderCompileError, /compilation failed/)
    end
  end
end

RSpec.describe Rugl::Program do
  let(:gl) { build_fake_gl }

  describe ".extract_uniforms" do
    it "parses uniform declarations from GLSL source" do
      uniforms = described_class.extract_uniforms(<<~GLSL)
        uniform mat4 projection;
        uniform vec4 color;
        uniform sampler2D albedo;
      GLSL

      expect(uniforms).to eq(
        projection: :mat4,
        color: :vec4,
        albedo: :sampler2D
      )
    end
  end

  it "links program and caches locations" do
    program = described_class.new(
      gl: gl,
      vert_source: "#version 410 core\nvoid main(){gl_Position=vec4(0.0);}",
      frag_source: "#version 410 core\nout vec4 c; void main(){c=vec4(1.0);}"
    )

    first = program.uniform_location(:u_color)
    second = program.uniform_location(:u_color)

    expect(first).to eq(second)
    expect(program.attribute_location(:position)).to be_a(Integer)

    program.use
    program.destroy

    expect(gl.calls.map(&:first)).to include(:LinkProgram, :UseProgram, :DeleteProgram)
  end

  it "raises ProgramLinkError when link fails" do
    gl.fail_next_program_link!

    expect do
      described_class.new(
        gl: gl,
        vert_source: "void main(){}",
        frag_source: "void main(){}"
      )
    end.to raise_error(Rugl::ProgramLinkError, /link failed/)
  end
end
