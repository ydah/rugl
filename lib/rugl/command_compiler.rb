# frozen_string_literal: true

module Rugl
  class CommandCompiler
    STATE_KEYS = %i[
      depth blend stencil scissor cull polygon_offset color_mask
      front_face line_width dither sample viewport
    ].freeze

    def initialize(context)
      @context = context
    end

    def compile(opts)
      validate_command_opts!(opts)

      program = get_or_create_program(opts.fetch(:vert), opts.fetch(:frag))
      attributes = compile_attributes(opts[:attributes] || {}, program)
      uniforms = compile_uniforms(opts[:uniforms] || {}, program)
      elements = opts[:elements]
      state = compile_state(opts)

      draw_params = {
        count: opts[:count],
        primitive: opts.fetch(:primitive, :triangles),
        offset: opts.fetch(:offset, 0),
        instances: opts[:instances]
      }

      vao = create_vao(attributes, elements)

      Command.new(
        context: @context,
        program: program,
        vao: vao,
        attributes: attributes,
        uniforms: uniforms,
        elements: elements,
        state: state,
        draw_params: draw_params,
        framebuffer: opts[:framebuffer]
      )
    end

    private

    def validate_command_opts!(opts)
      raise CommandError, "command options must be a Hash" unless opts.is_a?(Hash)
      raise CommandError, "command requires :vert shader source" if opts[:vert].to_s.empty?
      raise CommandError, "command requires :frag shader source" if opts[:frag].to_s.empty?
    end

    def get_or_create_program(vert_source, frag_source)
      key = [vert_source.hash, frag_source.hash]
      @context.shader_cache[key] ||= Program.new(
        gl: @context.gl,
        vert_source: vert_source,
        frag_source: frag_source,
        debug: @context.debug
      )
    end

    def compile_attributes(raw_attributes, program)
      raw_attributes.each_with_object({}) do |(name, entry), compiled|
        compiled[name.to_sym] = compile_single_attribute(name.to_sym, entry, program)
      end
    end

    def compile_single_attribute(name, entry, program)
      location = program.attribute_location(name)

      case entry
      when Resources::Buffer
        {
          location: location,
          buffer: entry,
          source: entry,
          dynamic: false,
          size: infer_attribute_size(entry),
          type: entry.type,
          stride: 0,
          offset: 0,
          divisor: nil,
          normalized: false
        }
      when Hash
        buffer_source = entry.fetch(:buffer, entry[:value])
        raise CommandError, "Attribute #{name} is missing :buffer" if buffer_source.nil?

        dynamic = Dynamic.dynamic?(buffer_source)
        {
          location: location,
          buffer: dynamic ? nil : buffer_source,
          source: buffer_source,
          dynamic: dynamic,
          size: entry.fetch(:size, infer_attribute_size(buffer_source)),
          type: entry.fetch(:type, infer_attribute_type(buffer_source)),
          stride: entry.fetch(:stride, 0),
          offset: entry.fetch(:offset, 0),
          divisor: entry[:divisor],
          normalized: entry.fetch(:normalized, false)
        }
      else
        raise CommandError, "Attribute #{name} must be a Buffer or Hash definition"
      end
    end

    def compile_uniforms(raw_uniforms, program)
      uniform_types = program.uniform_types

      raw_uniforms.each_with_object({}) do |(name, value), compiled|
        uniform_name = name.to_sym
        type = uniform_types.fetch(uniform_name, infer_uniform_type(value))
        compiled[uniform_name] = {
          value: value,
          type: type,
          location: program.uniform_location(uniform_name)
        }
      end
    end

    def compile_state(opts)
      STATE_KEYS.each_with_object({}) do |key, state|
        state[key] = opts[key] if opts.key?(key)
      end
    end

    def create_vao(attributes, elements)
      vao = Resources::Vao.new(@context)
      vao.bind

      attributes.each_value do |spec|
        next if spec[:dynamic]

        vao.setup_attribute(
          location: spec[:location],
          buffer: spec[:buffer],
          size: spec[:size],
          type: spec[:type],
          stride: spec[:stride],
          offset: spec[:offset],
          divisor: spec[:divisor],
          normalized: spec[:normalized]
        )
      end

      elements&.bind
      vao.unbind
      vao
    end

    def infer_attribute_size(buffer_like)
      return 2 unless buffer_like.respond_to?(:length)

      length = buffer_like.length.to_i
      return 1 if length <= 1
      return 2 if (length % 2).zero?
      return 3 if (length % 3).zero?
      return 4 if (length % 4).zero?

      1
    end

    def infer_attribute_type(buffer_like)
      return :float unless buffer_like.respond_to?(:type)

      buffer_like.type
    end

    def infer_uniform_type(value)
      return :sampler2D if value.is_a?(Resources::Texture)

      return :int if value.is_a?(Integer)
      return :float if value.is_a?(Numeric)
      return :bool if value == true || value == false

      if value.is_a?(Array)
        case value.length
        when 2 then :vec2
        when 3 then :vec3
        when 4 then :vec4
        when 9 then :mat3
        when 16 then :mat4
        else
          :float
        end
      else
        :float
      end
    end
  end
end
