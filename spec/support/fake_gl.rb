# frozen_string_literal: true

module RuglSpec
  module FakeGLFactory
    def build_fake_gl
      Class.new.tap do |klass|
        Rugl::Util::FALLBACK_GL_CONST.each do |name, value|
          klass.const_set(name, value)
        end

        class << klass
          attr_reader :calls
        end

        klass.instance_variable_set(:@calls, [])
        klass.instance_variable_set(:@next_resource_id, 1)
        klass.instance_variable_set(:@next_shader_id, 1000)
        klass.instance_variable_set(:@next_program_id, 2000)
        klass.instance_variable_set(:@shader_status, {})
        klass.instance_variable_set(:@program_status, {})
        klass.instance_variable_set(:@uniform_locations, {})
        klass.instance_variable_set(:@attribute_locations, {})
        klass.instance_variable_set(:@error_code, 0)
        klass.instance_variable_set(:@force_shader_fail, false)
        klass.instance_variable_set(:@force_program_fail, false)

        klass.define_singleton_method(:record) do |name, *args|
          @calls << [name, args]
        end

        klass.define_singleton_method(:allocate_ids) do |count|
          Array.new(count) do
            id = @next_resource_id
            @next_resource_id += 1
            id
          end
        end

        %i[GenBuffers GenTextures GenRenderbuffers GenFramebuffers GenVertexArrays].each do |generator|
          klass.define_singleton_method(generator) do |count, storage = nil|
            record(generator, count, storage)
            ids = allocate_ids(count.to_i)
            if storage.is_a?(Array)
              storage.replace(ids)
            elsif count.to_i == 1
              ids.first
            else
              ids
            end
          end
        end

        %i[
          BindBuffer BufferData BufferSubData NamedBufferData NamedBufferSubData
          DeleteBuffers BindTexture TexParameteri TexImage2D TexSubImage2D GenerateMipmap DeleteTextures
          BindRenderbuffer RenderbufferStorage DeleteRenderbuffers BindFramebuffer
          FramebufferTexture2D FramebufferRenderbuffer DeleteFramebuffers BindVertexArray
          EnableVertexAttribArray VertexAttribPointer VertexAttribDivisor DeleteVertexArrays
          Enable Disable BlendFuncSeparate BlendEquationSeparate BlendColor DepthMask DepthFunc DepthRange
          StencilMask StencilFuncSeparate StencilOpSeparate Scissor CullFace PolygonOffset ColorMask
          FrontFace LineWidth Viewport SampleCoverage
          AttachShader LinkProgram UseProgram DeleteProgram DetachShader DeleteShader
          ActiveTexture Uniform1f Uniform2f Uniform3f Uniform4f Uniform1i UniformMatrix2fv
          UniformMatrix3fv UniformMatrix4fv DrawElementsInstanced DrawElements DrawArraysInstanced DrawArrays
          ClearColor ClearDepth ClearDepthf ClearStencil Clear ReadPixels
        ].each do |name|
          klass.define_singleton_method(name) do |*args|
            record(name, *args)
            nil
          end
        end

        klass.define_singleton_method(:CheckFramebufferStatus) do |_target|
          record(:CheckFramebufferStatus, _target)
          @framebuffer_status || const_get(:FRAMEBUFFER_COMPLETE)
        end

        klass.define_singleton_method(:CreateShader) do |shader_type|
          id = @next_shader_id
          @next_shader_id += 1
          @shader_status[id] = @force_shader_fail ? 0 : 1
          @force_shader_fail = false
          record(:CreateShader, shader_type)
          id
        end

        klass.define_singleton_method(:ShaderSource) do |shader_id, source|
          record(:ShaderSource, shader_id, source)
        end

        klass.define_singleton_method(:CompileShader) do |shader_id|
          record(:CompileShader, shader_id)
        end

        klass.define_singleton_method(:GetShaderiv) do |shader_id, pname, out|
          record(:GetShaderiv, shader_id, pname, out)
          case pname
          when const_get(:COMPILE_STATUS)
            out[0] = @shader_status.fetch(shader_id, 1)
          when const_get(:INFO_LOG_LENGTH)
            out[0] = 32
          else
            out[0] = 0
          end
        end

        klass.define_singleton_method(:GetShaderInfoLog) do |shader_id|
          record(:GetShaderInfoLog, shader_id)
          "shader compilation failed"
        end

        klass.define_singleton_method(:CreateProgram) do
          id = @next_program_id
          @next_program_id += 1
          @program_status[id] = @force_program_fail ? 0 : 1
          @force_program_fail = false
          record(:CreateProgram)
          id
        end

        klass.define_singleton_method(:GetProgramiv) do |program_id, pname, out|
          record(:GetProgramiv, program_id, pname, out)
          if pname == const_get(:LINK_STATUS)
            out[0] = @program_status.fetch(program_id, 1)
          else
            out[0] = 0
          end
        end

        klass.define_singleton_method(:GetProgramInfoLog) do |program_id|
          record(:GetProgramInfoLog, program_id)
          "program link failed"
        end

        klass.define_singleton_method(:GetUniformLocation) do |program_id, name|
          key = [program_id, name]
          @uniform_locations[key] ||= @uniform_locations.length
        end

        klass.define_singleton_method(:GetAttribLocation) do |program_id, name|
          key = [program_id, name]
          @attribute_locations[key] ||= @attribute_locations.length
        end

        klass.define_singleton_method(:GetIntegerv) do |pname, out|
          record(:GetIntegerv, pname, out)
          case pname
          when const_get(:MAX_TEXTURE_SIZE)
            out[0] = 4096
          when const_get(:MAX_VERTEX_ATTRIBS)
            out[0] = 16
          when const_get(:MAX_VIEWPORT_DIMS)
            out[0] = 8192
            out[1] = 8192 if out.length > 1
          when const_get(:NUM_EXTENSIONS)
            out[0] = 1
          else
            out[0] = 0
          end
        end

        klass.define_singleton_method(:GetString) do |pname|
          record(:GetString, pname)
          if pname == const_get(:VERSION)
            "4.1 fake"
          elsif pname == const_get(:EXTENSIONS)
            "GL_ARB_sample"
          else
            ""
          end
        end

        klass.define_singleton_method(:GetStringi) do |_pname, index|
          record(:GetStringi, _pname, index)
          index.zero? ? "GL_ARB_sample" : nil
        end

        klass.define_singleton_method(:GetError) do
          @error_code || 0
        end

        klass.define_singleton_method(:set_error) do |code|
          @error_code = code
        end

        klass.define_singleton_method(:fail_next_shader_compile!) do
          @force_shader_fail = true
        end

        klass.define_singleton_method(:fail_next_program_link!) do
          @force_program_fail = true
        end

        klass.define_singleton_method(:set_framebuffer_status) do |status|
          @framebuffer_status = status
        end
      end
    end
  end
end
