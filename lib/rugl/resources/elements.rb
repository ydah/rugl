# frozen_string_literal: true

module Rugl
  module Resources
    class Elements < Base
      attr_reader :length, :usage, :type, :byte_length, :target, :primitive, :count

      def initialize(context, source)
        super(context)
        @target = gl_const(:ELEMENT_ARRAY_BUFFER)
        @usage = :static
        @type = :uint16
        @primitive = :triangles
        @length = 0
        @count = 0
        @byte_length = 0
        @id = allocate_gl_id(:GenBuffers)

        bind
        payload, index_count, byte_size = normalize_source(source)
        upload(payload, byte_size)
        @length = index_count
        @count = index_count
        @byte_length = byte_size
      end

      def bind
        ensure_alive!
        gl_call(:BindBuffer, @target, @id) if gl_supports?(:BindBuffer)
        self
      end

      def update(data:)
        ensure_alive!
        bind

        payload, index_count, byte_size = normalize_indices(data)
        upload(payload, byte_size)
        @length = index_count
        @count = index_count
        @byte_length = byte_size

        self
      end

      def subdata(data, offset: 0)
        ensure_alive!

        payload, _count, byte_size = normalize_indices(data)
        gl_call(:BufferSubData, @target, offset.to_i, byte_size, payload)
        self
      end

      def destroy
        return if destroyed?

        delete_gl_id(:DeleteBuffers, @id)
        mark_destroyed!
        nil
      end

      def gl_type
        Util.to_gl_buffer_type(@type, gl: gl)
      end

      private

      def normalize_source(source)
        case source
        when Hash
          @usage = normalize_usage(source.fetch(:usage, :static))
          @type = normalize_type(source.fetch(:type, :uint16))
          @primitive = normalize_primitive(source.fetch(:primitive, :triangles))
          normalize_indices(source.fetch(:data))
        else
          @usage = :static
          @type = :uint16
          @primitive = :triangles
          normalize_indices(source)
        end
      end

      def normalize_indices(data)
        raise ResourceError, "Elements data is required" if data.nil?

        values = Array(data).flatten.map(&:to_i)
        payload = case @type
                  when :uint8
                    values.pack("C*")
                  when :uint16
                    values.pack("S*")
                  when :uint32
                    values.pack("L*")
                  else
                    raise ResourceError, "Unsupported element type: #{@type.inspect}"
                  end
        [payload, values.length, payload.bytesize]
      end

      def upload(payload, byte_size)
        usage_enum = Util.to_gl_usage(@usage, gl: gl)
        gl_call(:BufferData, @target, byte_size, payload, usage_enum)
      end

      def normalize_usage(value)
        value = value.to_sym
        return value if Util::USAGE_MAP.key?(value)

        raise ResourceError, "Unsupported elements usage: #{value.inspect}"
      end

      def normalize_type(value)
        value = value.to_sym
        return value if %i[uint8 uint16 uint32].include?(value)

        raise ResourceError, "Unsupported element type: #{value.inspect}"
      end

      def normalize_primitive(value)
        value = value.to_sym
        return value if Util::PRIMITIVE_MAP.key?(value)

        raise ResourceError, "Unsupported primitive: #{value.inspect}"
      end
    end
  end
end
