# frozen_string_literal: true

RSpec.describe Rugl::Util do
  describe ".flatten_array" do
    it "flattens nested values into floats" do
      expect(described_class.flatten_array([[1, 2], [3]])).to eq([1.0, 2.0, 3.0])
    end
  end

  describe ".pack_float" do
    it "packs float values" do
      packed = described_class.pack_float([1, 2, 3])

      expect(packed.bytesize).to eq(12)
      expect(packed.unpack("f*")).to eq([1.0, 2.0, 3.0])
    end
  end

  describe ".to_gl_primitive" do
    it "maps symbols to OpenGL constants" do
      expect(described_class.to_gl_primitive(:triangles)).to eq(described_class::FALLBACK_GL_CONST[:TRIANGLES])
    end

    it "accepts integer constants" do
      expect(described_class.to_gl_primitive(123)).to eq(123)
    end

    it "raises for unsupported symbols" do
      expect do
        described_class.to_gl_primitive(:unknown)
      end.to raise_error(ArgumentError, /Unsupported enum/)
    end
  end

  describe ".check_gl_error!" do
    it "does nothing for NO_ERROR" do
      gl = Class.new.tap do |klass|
        klass.const_set(:NO_ERROR, 0)
        klass.define_singleton_method(:GetError) { 0 }
      end

      expect { described_class.check_gl_error!(gl: gl, debug: true) }.not_to raise_error
    end

    it "raises Rugl::Error for non-zero error code" do
      gl = Class.new.tap do |klass|
        klass.const_set(:NO_ERROR, 0)
        klass.define_singleton_method(:GetError) { 1282 }
      end

      expect do
        described_class.check_gl_error!(gl: gl, debug: true, message: "draw")
      end.to raise_error(Rugl::Error, /draw: OpenGL error code=1282/)
    end
  end
end
