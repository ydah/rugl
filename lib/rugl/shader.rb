# frozen_string_literal: true

module Rugl
  class Shader
    TYPE_MAP = {
      vertex: :VERTEX_SHADER,
      fragment: :FRAGMENT_SHADER
    }.freeze

    class << self
      def compile(gl:, type:, source:, debug: true)
        shader_type = TYPE_MAP.fetch(type.to_sym) do
          raise ShaderCompileError, "Unsupported shader type: #{type.inspect}"
        end

        shader_id = Util.gl_call(gl, :CreateShader, Util.gl_const(shader_type, gl: gl))
        Util.gl_call(gl, :ShaderSource, shader_id, source.to_s)
        Util.gl_call(gl, :CompileShader, shader_id)

        return shader_id unless debug
        return shader_id if shader_compiled?(gl, shader_id)

        log = shader_info_log(gl, shader_id)
        raise ShaderCompileError, "#{type} shader compilation failed: #{log}"
      end

      def shader_compiled?(gl, shader_id)
        status = [0]
        Util.gl_call(gl, :GetShaderiv, shader_id, Util.gl_const(:COMPILE_STATUS, gl: gl), status)
        status.first == 1
      rescue StandardError
        true
      end

      def shader_info_log(gl, shader_id)
        return "(shader info log unavailable)" unless gl.respond_to?(:GetShaderInfoLog) || gl.respond_to?(:get_shader_info_log)

        Util.gl_call(gl, :GetShaderInfoLog, shader_id).to_s
      rescue StandardError
        "(shader info log unavailable)"
      end
    end
  end

  class Program
    GLSL_UNIFORM_TYPE_MAP = {
      "float" => :float,
      "vec2" => :vec2,
      "vec3" => :vec3,
      "vec4" => :vec4,
      "int" => :int,
      "bool" => :bool,
      "mat2" => :mat2,
      "mat3" => :mat3,
      "mat4" => :mat4,
      "sampler2D" => :sampler2D
    }.freeze

    attr_reader :id, :uniform_types

    def initialize(gl:, vert_source:, frag_source:, debug: true)
      @gl = gl
      @debug = debug
      @id = Util.gl_call(@gl, :CreateProgram)
      @uniform_locations = {}
      @attribute_locations = {}

      vertex_shader = Shader.compile(gl: @gl, type: :vertex, source: vert_source, debug: @debug)
      fragment_shader = Shader.compile(gl: @gl, type: :fragment, source: frag_source, debug: @debug)

      Util.gl_call(@gl, :AttachShader, @id, vertex_shader)
      Util.gl_call(@gl, :AttachShader, @id, fragment_shader)
      Util.gl_call(@gl, :LinkProgram, @id)

      validate_link!

      detach_and_delete_shader(vertex_shader)
      detach_and_delete_shader(fragment_shader)

      @uniform_types = self.class.extract_uniforms(vert_source.to_s + "\n" + frag_source.to_s)
    end

    def use
      Util.gl_call(@gl, :UseProgram, @id)
      self
    end

    def uniform_location(name)
      key = name.to_s
      @uniform_locations[key] ||= begin
        Util.gl_call(@gl, :GetUniformLocation, @id, key)
      rescue StandardError
        -1
      end
    end

    def attribute_location(name)
      key = name.to_s
      @attribute_locations[key] ||= begin
        Util.gl_call(@gl, :GetAttribLocation, @id, key)
      rescue StandardError
        -1
      end
    end

    def destroy
      return if @id.nil?

      Util.gl_call(@gl, :DeleteProgram, @id)
      @id = nil
      nil
    end

    def self.extract_uniforms(source)
      source.scan(/uniform\s+([A-Za-z0-9_]+)\s+([A-Za-z0-9_]+)\s*;/).each_with_object({}) do |(type_name, var_name), memo|
        mapped_type = GLSL_UNIFORM_TYPE_MAP.fetch(type_name, type_name.to_sym)
        memo[var_name.to_sym] = mapped_type
      end
    end

    private

    def validate_link!
      return unless @debug

      status = [0]
      Util.gl_call(@gl, :GetProgramiv, @id, Util.gl_const(:LINK_STATUS, gl: @gl), status)
      return if status.first == 1

      log = if @gl.respond_to?(:GetProgramInfoLog) || @gl.respond_to?(:get_program_info_log)
              Util.gl_call(@gl, :GetProgramInfoLog, @id).to_s
            else
              "(program info log unavailable)"
            end

      raise ProgramLinkError, "Program link failed: #{log}"
    rescue StandardError => e
      raise ProgramLinkError, e.message
    end

    def detach_and_delete_shader(shader_id)
      Util.gl_call(@gl, :DetachShader, @id, shader_id) if @gl.respond_to?(:DetachShader) || @gl.respond_to?(:detach_shader)
      Util.gl_call(@gl, :DeleteShader, shader_id) if @gl.respond_to?(:DeleteShader) || @gl.respond_to?(:delete_shader)
    end
  end
end
