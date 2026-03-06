# frozen_string_literal: true

module Rugl
  module Resources
    class Buffer < Base
      attr_reader :length, :usage, :type, :byte_length, :target

      def initialize(context, source)
        super(context)
        @target = gl_const(:ARRAY_BUFFER)
        @usage = :static
        @type = :float
        @length = 0
        @byte_length = 0
        @id = allocate_gl_id(:GenBuffers)

        bind
        normalized = normalize_source(source)
        upload_payload(*normalized)
      end

      def bind
        ensure_alive!
        gl_call(:BindBuffer, @target, @id) if gl_supports?(:BindBuffer)
        self
      end

      def update(data:)
        ensure_alive!
        bind

        payload, count, bytes = normalize_data(data, type: @type)
        upload(payload, bytes)
        @length = count
        @byte_length = bytes

        self
      end

      def subdata(data, offset: 0)
        ensure_alive!
        raise ResourceError, "Buffer subdata requires data" if data.nil?

        bind
        payload, _count, bytes = normalize_data(data, type: @type)

        if gl_supports?(:BufferSubData)
          gl_call(:BufferSubData, @target, offset.to_i, bytes, payload)
        elsif gl_supports?(:NamedBufferSubData)
          gl_call(:NamedBufferSubData, @id, offset.to_i, bytes, payload)
        else
          raise ResourceError, "OpenGL backend does not support BufferSubData"
        end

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
        when Integer
          @usage = :static
          @type = :float
          [nil, 0, source.to_i]
        when Hash
          @usage = normalize_usage(source.fetch(:usage, :static))
          @type = normalize_type(source.fetch(:type, :float))

          if source.key?(:byte_length) && source[:data].nil?
            [nil, 0, source[:byte_length].to_i]
          else
            normalize_data(source[:data], type: @type)
          end
        else
          @usage = :static
          @type = :float
          normalize_data(source, type: @type)
        end
      end

      def upload_payload(payload, count, bytes)
        upload(payload, bytes)
        @length = count
        @byte_length = bytes
      end

      def upload(payload, byte_size)
        usage_enum = Util.to_gl_usage(@usage, gl: gl)

        if gl_supports?(:BufferData)
          gl_call(:BufferData, @target, byte_size, payload, usage_enum)
        elsif gl_supports?(:NamedBufferData)
          gl_call(:NamedBufferData, @id, byte_size, payload, usage_enum)
        else
          raise ResourceError, "OpenGL backend does not support BufferData"
        end
      end

      def normalize_usage(value)
        value = value.to_sym
        return value if Util::USAGE_MAP.key?(value)

        raise ResourceError, "Unsupported buffer usage: #{value.inspect}"
      end

      def normalize_type(value)
        value = value.to_sym
        return value if Util::BUFFER_TYPE_MAP.key?(value)

        raise ResourceError, "Unsupported buffer type: #{value.inspect}"
      end

      def normalize_data(data, type:)
        return [nil, 0, 0] if data.nil?

        if data.is_a?(String)
          return [data, data.bytesize, data.bytesize]
        end

        values = Array(data).flatten
        count = values.length

        case type
        when :float
          payload = values.map(&:to_f).pack("f*")
        when :uint8
          payload = values.map(&:to_i).pack("C*")
        when :uint16
          payload = values.map(&:to_i).pack("S*")
        when :uint32
          payload = values.map(&:to_i).pack("L*")
        else
          raise ResourceError, "Unsupported buffer type: #{type.inspect}"
        end

        [payload, count, payload.bytesize]
      end
    end
  end
end
