# frozen_string_literal: true

module Rugl
  module Resources
    class Texture < Base
      FILTER_MAP = Util::TEXTURE_FILTER_MAP
      WRAP_MAP = Util::TEXTURE_WRAP_MAP
      FORMAT_MAP = Util::TEXTURE_FORMAT_MAP

      PIXEL_TYPE_MAP = {
        uint8: :UNSIGNED_BYTE,
        uint16: :UNSIGNED_SHORT,
        uint32: :UNSIGNED_INT,
        float: :FLOAT
      }.freeze

      attr_reader :width, :height, :format, :type, :min_filter, :mag_filter, :wrap_s, :wrap_t, :mipmap

      def initialize(context, source = {})
        super(context)
        opts = normalize_source(source)

        @width = opts.fetch(:width).to_i
        @height = opts.fetch(:height).to_i
        @format = opts.fetch(:format, :rgba).to_sym
        @type = opts.fetch(:type, :uint8).to_sym
        @min_filter = opts.fetch(:min_filter, :linear).to_sym
        @mag_filter = opts.fetch(:mag_filter, :linear).to_sym
        @wrap_s = opts.fetch(:wrap_s, :clamp_to_edge).to_sym
        @wrap_t = opts.fetch(:wrap_t, :clamp_to_edge).to_sym
        @mipmap = !!opts[:mipmap]
        @target = gl_const(:TEXTURE_2D)

        @id = allocate_gl_id(:GenTextures)
        bind
        apply_parameters
        upload_image(opts[:data])
        generate_mipmap_if_needed
      end

      def bind(unit = nil)
        ensure_alive!

        if unit && gl_supports?(:ActiveTexture)
          gl_call(:ActiveTexture, gl_const(:TEXTURE0) + unit.to_i)
        end
        gl_call(:BindTexture, @target, @id)

        self
      end

      def update(data:)
        ensure_alive!
        bind
        upload_image(data)
        generate_mipmap_if_needed
        self
      end

      def subimage(data:, x:, y:, width:, height:)
        ensure_alive!
        bind

        payload = normalize_pixels(data, width: width, height: height)
        gl_call(
          :TexSubImage2D,
          @target,
          0,
          x.to_i,
          y.to_i,
          width.to_i,
          height.to_i,
          gl_format,
          gl_pixel_type,
          payload
        )

        generate_mipmap_if_needed
        self
      end

      def resize(width, height)
        ensure_alive!
        @width = width.to_i
        @height = height.to_i
        bind
        upload_image(nil)
        generate_mipmap_if_needed
        self
      end

      def destroy
        return if destroyed?

        delete_gl_id(:DeleteTextures, @id)
        mark_destroyed!
        nil
      end

      private

      def normalize_source(source)
        return source if source.is_a?(Hash)

        if source.is_a?(String)
          raise ResourceError, "Texture file loading requires optional image loader integration: #{source}"
        end

        raise ResourceError, "Texture source must be a Hash or String path"
      end

      def apply_parameters
        gl_call(:TexParameteri, @target, gl_const(:TEXTURE_MIN_FILTER), Util.to_gl_texture_filter(@min_filter, gl: gl))
        gl_call(:TexParameteri, @target, gl_const(:TEXTURE_MAG_FILTER), Util.to_gl_texture_filter(@mag_filter, gl: gl))
        gl_call(:TexParameteri, @target, gl_const(:TEXTURE_WRAP_S), Util.to_gl_texture_wrap(@wrap_s, gl: gl))
        gl_call(:TexParameteri, @target, gl_const(:TEXTURE_WRAP_T), Util.to_gl_texture_wrap(@wrap_t, gl: gl))
      end

      def upload_image(data)
        payload = normalize_pixels(data, width: @width, height: @height)
        gl_call(
          :TexImage2D,
          @target,
          0,
          gl_format,
          @width,
          @height,
          0,
          gl_format,
          gl_pixel_type,
          payload
        )
      end

      def normalize_pixels(data, width:, height:)
        return blank_pixel_buffer(width: width, height: height) if data.nil?

        return data if data.is_a?(String)

        values = Array(data).flatten
        case @type
        when :uint8
          values.map(&:to_i).pack("C*")
        when :uint16
          values.map(&:to_i).pack("S*")
        when :uint32
          values.map(&:to_i).pack("L*")
        when :float
          values.map(&:to_f).pack("f*")
        else
          raise ResourceError, "Unsupported texture pixel type: #{@type.inspect}"
        end
      end

      def blank_pixel_buffer(width:, height:)
        channels = @format == :rgba ? 4 : 4
        ("\0" * channels * width.to_i * height.to_i)
      end

      def gl_format
        Util.to_gl_texture_format(@format, gl: gl)
      end

      def gl_pixel_type
        const_name = PIXEL_TYPE_MAP.fetch(@type) do
          raise ResourceError, "Unsupported texture pixel type: #{@type.inspect}"
        end
        gl_const(const_name)
      end

      def generate_mipmap_if_needed
        return unless @mipmap
        return unless gl_supports?(:GenerateMipmap)

        gl_call(:GenerateMipmap, @target)
      end
    end
  end
end
