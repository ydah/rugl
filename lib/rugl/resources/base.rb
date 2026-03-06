# frozen_string_literal: true

module Rugl
  module Resources
    class Base
      attr_reader :context, :id

      def initialize(context)
        @context = context
        @destroyed = false
        @id = nil
        context.register_resource(self)
      end

      def destroyed?
        @destroyed
      end

      protected

      def ensure_alive!
        return unless @destroyed

        raise ResourceError, "Attempted to use destroyed #{self.class.name.split('::').last.downcase}##{@id}"
      end

      def gl
        context.gl
      end

      def gl_const(name)
        context.gl_constant(name)
      end

      def gl_supports?(name)
        context.gl_supports?(name)
      end

      def gl_call(name, *args)
        context.call_gl(name, *args)
      end

      def allocate_gl_id(generator)
        return next_fallback_id unless gl

        generated = gl_call(generator, 1)
        id = extract_generated_id(generated)
        return id if id

        storage = [0]
        gl_call(generator, 1, storage)
        return storage.first if storage.first && storage.first.positive?

        next_fallback_id
      rescue StandardError
        next_fallback_id
      end

      def delete_gl_id(deleter, id)
        return unless gl && id

        begin
          gl_call(deleter, 1, [id])
        rescue StandardError
          gl_call(deleter, id)
        end
      end

      def mark_destroyed!
        return if @destroyed

        @destroyed = true
        context.unregister_resource(self)
      end

      def extract_generated_id(generated)
        case generated
        when Integer
          generated
        when Array
          generated.first
        else
          nil
        end
      end

      def next_fallback_id
        @fallback_id_counter ||= 0
        @fallback_id_counter += 1
      end
    end
  end
end
