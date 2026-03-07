# frozen_string_literal: true

require "fiddle"

module Rugl
  module Backends
    class PrefixedModuleAdapter
      def initialize(target:, method_prefix:, constant_prefix:)
        @target = target
        @method_prefix = method_prefix.to_s
        @constant_prefix = constant_prefix.to_s
      end

      def respond_to_missing?(name, include_private = false)
        !resolve_method_name(name, include_private: include_private).nil? || super
      end

      def method_missing(name, *args, &block)
        method_name = resolve_method_name(name, include_private: true)
        return @target.public_send(method_name, *args, &block) if method_name

        super
      end

      def const_defined?(name, inherit = true)
        !resolve_constant_name(name, inherit: inherit).nil?
      end

      def const_get(name, inherit = true)
        constant_name = resolve_constant_name(name, inherit: inherit)
        return @target.const_get(constant_name, inherit) if constant_name

        raise NameError, "uninitialized constant #{name}"
      end

      private

      attr_reader :target

      def resolve_method_name(name, include_private:)
        method_name_candidates(name).find do |candidate|
          @target.respond_to?(candidate, include_private)
        end
      end

      def resolve_constant_name(name, inherit:)
        constant_name_candidates(name).find do |candidate|
          begin
            @target.const_defined?(candidate, inherit)
          rescue ArgumentError
            @target.const_defined?(candidate)
          end
        end
      end

      def method_name_candidates(name)
        normalized_name = name.to_sym
        snake_name = Util.underscore(normalized_name)
        camel_name = camelize(snake_name)

        [
          normalized_name,
          snake_name,
          prefixed_method_name(normalized_name),
          prefixed_method_name(camel_name)
        ].compact.uniq
      end

      def constant_name_candidates(name)
        normalized_name = name.to_sym

        [
          normalized_name,
          prefixed_constant_name(normalized_name)
        ].compact.uniq
      end

      def prefixed_method_name(name)
        return nil if @method_prefix.empty?

        :"#{@method_prefix}#{name}"
      end

      def prefixed_constant_name(name)
        return nil if @constant_prefix.empty?

        :"#{@constant_prefix}_#{name}"
      end

      def camelize(name)
        name.to_s.split("_").map(&:capitalize).join
      end
    end

    class OpenGLBindingsGL < PrefixedModuleAdapter
      RESOURCE_METHODS = {
        GenBuffers: :glGenBuffers,
        DeleteBuffers: :glDeleteBuffers,
        GenTextures: :glGenTextures,
        DeleteTextures: :glDeleteTextures,
        GenRenderbuffers: :glGenRenderbuffers,
        DeleteRenderbuffers: :glDeleteRenderbuffers,
        GenFramebuffers: :glGenFramebuffers,
        DeleteFramebuffers: :glDeleteFramebuffers,
        GenVertexArrays: :glGenVertexArrays,
        DeleteVertexArrays: :glDeleteVertexArrays
      }.freeze

      def self.load
        require "opengl"
        OpenGL.extend(OpenGL)
        new(OpenGL)
      end

      def initialize(target)
        super(target: target, method_prefix: "gl", constant_prefix: "GL")
      end

      def load_lib(*args)
        target.load_lib(*args)
      end

      def ShaderSource(shader_id, source)
        source_buffer = source.to_s
        source_buffer = "#{source_buffer}\0" unless source_buffer.end_with?("\0")
        source_pointer = Fiddle::Pointer[source_buffer]

        target.glShaderSource(shader_id, 1, [source_pointer.to_i].pack("J"), nil)
      end

      def GetIntegerv(pname, storage)
        fill_integer_storage(storage) do |buffer|
          target.glGetIntegerv(pname, buffer)
        end
      end

      def GetShaderiv(shader_id, pname, storage)
        fill_integer_storage(storage) do |buffer|
          target.glGetShaderiv(shader_id, pname, buffer)
        end
      end

      def GetProgramiv(program_id, pname, storage)
        fill_integer_storage(storage) do |buffer|
          target.glGetProgramiv(program_id, pname, buffer)
        end
      end

      def GetShaderInfoLog(shader_id)
        read_info_log(log_length_for_shader(shader_id)) do |buffer_size, length_buffer, log_buffer|
          target.glGetShaderInfoLog(shader_id, buffer_size, length_buffer, log_buffer)
        end
      end

      def GetProgramInfoLog(program_id)
        read_info_log(log_length_for_program(program_id)) do |buffer_size, length_buffer, log_buffer|
          target.glGetProgramInfoLog(program_id, buffer_size, length_buffer, log_buffer)
        end
      end

      RESOURCE_METHODS.each do |ruby_name, target_name|
        if ruby_name.to_s.start_with?("Gen")
          define_method(ruby_name) do |count, storage = nil|
            generate_ids(target_name, count, storage)
          end
        else
          define_method(ruby_name) do |count_or_id, ids = nil|
            delete_ids(target_name, count_or_id, ids)
          end
        end
      end

      private

      def fill_integer_storage(storage)
        count = storage.is_a?(Array) ? [storage.length, 1].max : 1
        buffer = "\0" * (Fiddle::SIZEOF_INT * count)

        yield buffer

        values = buffer.unpack("i!*")
        return values.first if !storage.is_a?(Array) && count == 1
        return values.first(count) unless storage.is_a?(Array)

        storage.replace(values.first(count))
        storage
      end

      def read_info_log(buffer_size)
        actual_buffer_size = [buffer_size.to_i, 1].max
        length_buffer = "\0" * Fiddle::SIZEOF_INT
        log_buffer = "\0" * actual_buffer_size

        yield actual_buffer_size, length_buffer, log_buffer

        written_length = length_buffer.unpack1("i!").to_i
        return log_buffer.byteslice(0, written_length) if written_length.positive?

        log_buffer.split("\0", 2).first.to_s
      end

      def log_length_for_shader(shader_id)
        storage = [0]
        GetShaderiv(shader_id, const_get(:INFO_LOG_LENGTH), storage)
        storage.first.to_i
      end

      def log_length_for_program(program_id)
        storage = [0]
        GetProgramiv(program_id, const_get(:INFO_LOG_LENGTH), storage)
        storage.first.to_i
      end

      def generate_ids(target_name, count, storage)
        actual_count = count.to_i
        buffer = "\0" * (Fiddle::SIZEOF_INT * actual_count)

        target.public_send(target_name, actual_count, buffer)

        ids = buffer.unpack("I!*").first(actual_count)
        return ids.first if !storage.is_a?(Array) && actual_count == 1
        return ids unless storage.is_a?(Array)

        storage.replace(ids)
        storage
      end

      def delete_ids(target_name, count_or_id, ids)
        if ids
          actual_count = count_or_id.to_i
          buffer = Array(ids).pack("I!*")
        else
          actual_count = 1
          buffer = [count_or_id].pack("I!*")
        end

        target.public_send(target_name, actual_count, buffer)
        nil
      end
    end

    class OpenGLBindingsGLFW < PrefixedModuleAdapter
      LIBRARY_CANDIDATES = [
        ["libglfw.3.dylib", "/opt/homebrew/lib"],
        ["libglfw.dylib", "/opt/homebrew/lib"],
        ["libglfw.3.dylib", "/opt/homebrew/opt/glfw/lib"],
        ["libglfw.dylib", "/opt/homebrew/opt/glfw/lib"],
        ["libglfw.3.dylib", "/usr/local/lib"],
        ["libglfw.dylib", "/usr/local/lib"],
        ["libglfw.3.dylib", "/usr/local/opt/glfw/lib"],
        ["libglfw.dylib", "/usr/local/opt/glfw/lib"]
      ].freeze

      def self.load
        require "opengl" unless Object.const_defined?(:OpenGL)
        require "glfw"
        load_library!
        new(GLFW)
      end

      def self.load_library!
        LIBRARY_CANDIDATES.each do |lib, path|
          next unless File.exist?(File.join(path, lib))

          GLFW.load_lib(lib, path)
          return
        rescue StandardError
          next
        end

        GLFW.load_lib
      end

      def initialize(target)
        super(target: target, method_prefix: "glfw", constant_prefix: "GLFW")
      end

      def load_lib(*args)
        target.load_lib(*args)
      end

      def Init
        target.glfwInit != 0
      end

      def CreateWindow(width, height, title, monitor, share)
        window = target.glfwCreateWindow(width, height, title.to_s, monitor, share)
        return nil if window.respond_to?(:null?) && window.null?

        window
      end

      def WindowShouldClose(window)
        target.glfwWindowShouldClose(window) != 0
      end

      def GetWindowSize(window)
        read_size_pair do |width_buffer, height_buffer|
          target.glfwGetWindowSize(window, width_buffer, height_buffer)
        end
      end

      def GetFramebufferSize(window)
        read_size_pair do |width_buffer, height_buffer|
          target.glfwGetFramebufferSize(window, width_buffer, height_buffer)
        end
      end

      private

      def read_size_pair
        width_buffer = "\0" * Fiddle::SIZEOF_INT
        height_buffer = "\0" * Fiddle::SIZEOF_INT

        yield width_buffer, height_buffer

        [
          width_buffer.unpack1("i!"),
          height_buffer.unpack1("i!")
        ]
      end
    end
  end
end
