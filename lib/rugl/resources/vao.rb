# frozen_string_literal: true

module Rugl
  module Resources
    class Vao < Base
      attr_reader :id

      def initialize(context)
        super(context)
        @id = allocate_gl_id(:GenVertexArrays)
      end

      def bind
        ensure_alive!
        gl_call(:BindVertexArray, @id)
        self
      end

      def unbind
        return unless gl_supports?(:BindVertexArray)

        gl_call(:BindVertexArray, 0)
        self
      end

      def setup_attribute(location:, buffer:, size:, type: :float, stride: 0, offset: 0, divisor: nil, normalized: false)
        ensure_alive!
        raise ResourceError, "Attribute location must be >= 0" if location.to_i.negative?

        bind
        buffer.bind if buffer.respond_to?(:bind)

        gl_type = type.is_a?(Integer) ? type : Util.to_gl_buffer_type(type, gl: gl)
        normalized_flag = normalized ? gl_const(:TRUE) : gl_const(:FALSE)

        gl_call(:EnableVertexAttribArray, location.to_i)
        gl_call(
          :VertexAttribPointer,
          location.to_i,
          size.to_i,
          gl_type,
          normalized_flag,
          stride.to_i,
          offset.to_i
        )

        if !divisor.nil? && gl_supports?(:VertexAttribDivisor)
          gl_call(:VertexAttribDivisor, location.to_i, divisor.to_i)
        end

        self
      end

      def destroy
        return if destroyed?

        delete_gl_id(:DeleteVertexArrays, @id)
        mark_destroyed!
        nil
      end
    end
  end
end
