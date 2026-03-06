# frozen_string_literal: true

module Rugl
  module Resources
    class Renderbuffer < Base
      FORMAT_MAP = {
        depth_component24: :DEPTH_COMPONENT24,
        depth24_stencil8: :DEPTH24_STENCIL8,
        rgba8: :RGBA8
      }.freeze

      attr_reader :width, :height, :format

      def initialize(context, opts)
        super(context)
        @width = opts.fetch(:width).to_i
        @height = opts.fetch(:height).to_i
        @format = opts.fetch(:format, :depth_component24).to_sym
        @target = gl_const(:RENDERBUFFER)
        @id = allocate_gl_id(:GenRenderbuffers)

        bind
        allocate_storage(@width, @height)
      end

      def bind
        ensure_alive!
        gl_call(:BindRenderbuffer, @target, @id)
        self
      end

      def resize(width, height)
        ensure_alive!
        @width = width.to_i
        @height = height.to_i
        bind
        allocate_storage(@width, @height)
        self
      end

      def destroy
        return if destroyed?

        delete_gl_id(:DeleteRenderbuffers, @id)
        mark_destroyed!
        nil
      end

      private

      def allocate_storage(width, height)
        gl_call(:RenderbufferStorage, @target, gl_internal_format, width, height)
      end

      def gl_internal_format
        const_name = FORMAT_MAP.fetch(@format) do
          raise ResourceError, "Unsupported renderbuffer format: #{@format.inspect}"
        end
        gl_const(const_name)
      end
    end
  end
end
