# frozen_string_literal: true

module Rugl
  class Command
    def initialize(context:, program:, vao:, attributes:, uniforms:, elements:, state:, draw_params:, framebuffer:)
      @context = context
      @program = program
      @vao = vao
      @attributes = attributes
      @uniforms = uniforms
      @elements = elements
      @state = state
      @draw_params = draw_params
      @framebuffer = framebuffer
      @texture_unit_counter = 0
      @bound_framebuffer = nil
    end

    def call(props_or_array = {}, &block)
      if block
        execute_scoped(props_or_array || {}, &block)
      elsif props_or_array.is_a?(Array)
        execute_batch(props_or_array)
      else
        execute_single(props_or_array || {})
      end
    end

    def destroy
      @vao&.destroy
      nil
    end

    private

    def execute_single(props)
      context_vars, merged_props = resolved_context_and_props(props)

      bind_framebuffer(context_vars, merged_props)
      previous_state = @context.state_manager.apply(@state, context: context_vars, props: merged_props)
      @program.use

      begin
        @vao&.bind
        reset_texture_unit_counter
        apply_attributes(context_vars, merged_props)
        apply_uniforms(context_vars, merged_props)
        draw(context_vars, merged_props)
      ensure
        @vao&.unbind
        @context.state_manager.restore(previous_state)
        unbind_framebuffer
      end

      nil
    end

    def execute_batch(props_array)
      context_vars = @context.current_context
      merged_context = context_vars.merge(@context.current_scope_props)

      bind_framebuffer(merged_context, {})
      previous_state = @context.state_manager.apply(@state, context: merged_context, props: {})
      @program.use
      @vao&.bind

      begin
        props_array.each do |props|
          merged_props = @context.current_scope_props.merge(props || {})
          reset_texture_unit_counter
          apply_attributes(merged_context, merged_props)
          apply_uniforms(merged_context, merged_props)
          draw(merged_context, merged_props)
        end
      ensure
        @vao&.unbind
        @context.state_manager.restore(previous_state)
        unbind_framebuffer
      end

      nil
    end

    def execute_scoped(props)
      context_vars, merged_props = resolved_context_and_props(props)

      bind_framebuffer(context_vars, merged_props)
      previous_state = @context.state_manager.apply(@state, context: context_vars, props: merged_props)
      @program.use
      reset_texture_unit_counter
      apply_uniforms(context_vars, merged_props)

      @context.push_scope(state: @state, props: merged_props)
      yield
    ensure
      @context.pop_scope
      @context.state_manager.restore(previous_state) if previous_state
      unbind_framebuffer
    end

    def resolved_context_and_props(props)
      context_vars = @context.current_context
      inherited_props = @context.current_scope_props
      merged_props = inherited_props.merge(props || {})
      [context_vars.merge(inherited_props), merged_props]
    end

    def bind_framebuffer(context_vars, props)
      target = Dynamic.resolve(@framebuffer, context: context_vars, props: props, this_obj: props)
      return if target.nil?

      unless target.respond_to?(:bind)
        raise CommandError, "Framebuffer target must respond to #bind"
      end

      target.bind
      @bound_framebuffer = target
    end

    def unbind_framebuffer
      return unless @bound_framebuffer

      if @bound_framebuffer.respond_to?(:unbind)
        @bound_framebuffer.unbind
      elsif @context.gl_supports?(:BindFramebuffer)
        @context.call_gl(:BindFramebuffer, @context.gl_constant(:FRAMEBUFFER), 0)
      end

      @bound_framebuffer = nil
    end

    def apply_uniforms(context_vars, props)
      @uniforms.each do |_name, spec|
        location = spec[:location]
        next if location.nil? || location.to_i.negative?

        value = Dynamic.resolve(spec[:value], context: context_vars, props: props, this_obj: props)
        set_uniform(location, spec[:type], value)
      end
    end

    def apply_attributes(context_vars, props)
      return unless @vao

      @attributes.each do |_name, spec|
        next unless spec[:dynamic]

        buffer = Dynamic.resolve(spec[:source], context: context_vars, props: props, this_obj: props)
        unless buffer.respond_to?(:bind)
          raise CommandError, "Dynamic attribute source must resolve to a buffer-like object"
        end

        @vao.setup_attribute(
          location: spec[:location],
          buffer: buffer,
          size: spec[:size],
          type: spec[:type],
          stride: spec[:stride],
          offset: spec[:offset],
          divisor: spec[:divisor],
          normalized: spec[:normalized]
        )
      end
    end

    def draw(context_vars, props)
      count = resolve_draw_value(@draw_params[:count], context_vars, props)
      count ||= @elements&.count
      raise CommandError, "Draw count is required" if count.nil?

      primitive = resolve_draw_value(@draw_params[:primitive], context_vars, props) || :triangles
      primitive_enum = Util.to_gl_primitive(primitive, gl: @context.gl)
      offset = resolve_draw_value(@draw_params[:offset], context_vars, props) || 0
      instances = resolve_draw_value(@draw_params[:instances], context_vars, props)

      if @elements
        if instances
          @context.call_gl(:DrawElementsInstanced, primitive_enum, count.to_i, @elements.gl_type, offset.to_i, instances.to_i)
        else
          @context.call_gl(:DrawElements, primitive_enum, count.to_i, @elements.gl_type, offset.to_i)
        end
      elsif instances
        @context.call_gl(:DrawArraysInstanced, primitive_enum, offset.to_i, count.to_i, instances.to_i)
      else
        @context.call_gl(:DrawArrays, primitive_enum, offset.to_i, count.to_i)
      end
    end

    def resolve_draw_value(value, context_vars, props)
      Dynamic.resolve(value, context: context_vars, props: props, this_obj: props)
    end

    def set_uniform(location, type, value)
      case type
      when :float
        @context.call_gl(:Uniform1f, location, value.to_f)
      when :vec2
        @context.call_gl(:Uniform2f, location, *Array(value).map(&:to_f)[0, 2])
      when :vec3
        @context.call_gl(:Uniform3f, location, *Array(value).map(&:to_f)[0, 3])
      when :vec4
        @context.call_gl(:Uniform4f, location, *Array(value).map(&:to_f)[0, 4])
      when :int
        @context.call_gl(:Uniform1i, location, value.to_i)
      when :bool
        numeric = value == true ? 1 : value == false ? 0 : value.to_i
        @context.call_gl(:Uniform1i, location, numeric)
      when :mat2
        @context.call_gl(:UniformMatrix2fv, location, 1, @context.gl_constant(:FALSE), Array(value).pack("f*"))
      when :mat3
        @context.call_gl(:UniformMatrix3fv, location, 1, @context.gl_constant(:FALSE), Array(value).pack("f*"))
      when :mat4
        @context.call_gl(:UniformMatrix4fv, location, 1, @context.gl_constant(:FALSE), Array(value).pack("f*"))
      when :sampler2D
        set_texture_uniform(location, value)
      else
        raise CommandError, "Unsupported uniform type: #{type.inspect}"
      end
    end

    def set_texture_uniform(location, texture)
      unless texture.respond_to?(:bind)
        raise CommandError, "sampler2D uniform expects a Texture-like object"
      end

      @context.call_gl(:ActiveTexture, @context.gl_constant(:TEXTURE0) + @texture_unit_counter)
      texture.bind(@texture_unit_counter)
      @context.call_gl(:Uniform1i, location, @texture_unit_counter)
      @texture_unit_counter += 1
    end

    def reset_texture_unit_counter
      @texture_unit_counter = 0
    end
  end
end
