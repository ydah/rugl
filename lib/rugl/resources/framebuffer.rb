# frozen_string_literal: true

module Rugl
  module Resources
    class Framebuffer < Base
      attr_reader :width, :height, :color_attachment, :depth_attachment, :stencil_attachment, :depth_stencil_attachment

      def initialize(context, opts)
        super(context)
        @width = opts.fetch(:width).to_i
        @height = opts.fetch(:height).to_i
        @target = gl_const(:FRAMEBUFFER)
        @owned_attachments = []
        @id = allocate_gl_id(:GenFramebuffers)

        begin
          bind
          setup_color_attachment(opts.fetch(:color, true))
          setup_depth_and_stencil(opts)
          validate_complete!
          unbind
        rescue StandardError
          cleanup_failed_initialization
          raise
        end
      end

      def bind
        ensure_alive!
        gl_call(:BindFramebuffer, @target, @id)
        self
      end

      def unbind
        return unless gl_supports?(:BindFramebuffer)

        gl_call(:BindFramebuffer, @target, 0)
      end

      def use
        ensure_alive!
        bind
        return self unless block_given?

        begin
          yield self
        ensure
          unbind
        end
      end

      def resize(width, height)
        ensure_alive!
        @width = width.to_i
        @height = height.to_i

        [@color_attachment, @depth_attachment, @stencil_attachment, @depth_stencil_attachment].compact.each do |attachment|
          attachment.resize(@width, @height) if attachment.respond_to?(:resize)
        end

        bind
        reattach_all
        validate_complete!
        unbind
        self
      end

      def destroy
        return if destroyed?

        delete_gl_id(:DeleteFramebuffers, @id)
        @owned_attachments.each(&:destroy)
        mark_destroyed!
        nil
      end

      private

      def setup_color_attachment(color_option)
        @color_attachment = case color_option
                            when true
                              own_attachment(Texture.new(context, width: @width, height: @height, format: :rgba))
                            when Texture
                              color_option
                            when nil, false
                              nil
                            else
                              raise ResourceError, "Invalid framebuffer color attachment: #{color_option.inspect}"
                            end

        return unless @color_attachment

        attach_texture(gl_const(:COLOR_ATTACHMENT0), @color_attachment)
      end

      def setup_depth_and_stencil(opts)
        if opts[:depth_stencil]
          attachment = opts[:depth_stencil] == true ? own_attachment(Renderbuffer.new(context, width: @width, height: @height, format: :depth24_stencil8)) : opts[:depth_stencil]
          @depth_stencil_attachment = attachment
          attach_renderbuffer(gl_const(:DEPTH_STENCIL_ATTACHMENT), attachment)
          return
        end

        depth_option = opts.fetch(:depth, true)
        @depth_attachment = case depth_option
                            when true
                              own_attachment(Renderbuffer.new(context, width: @width, height: @height, format: :depth_component24))
                            when Renderbuffer, Texture
                              depth_option
                            when nil, false
                              nil
                            else
                              raise ResourceError, "Invalid framebuffer depth attachment: #{depth_option.inspect}"
                            end

        if @depth_attachment.is_a?(Texture)
          attach_texture(gl_const(:DEPTH_ATTACHMENT), @depth_attachment)
        elsif @depth_attachment
          attach_renderbuffer(gl_const(:DEPTH_ATTACHMENT), @depth_attachment)
        end

        stencil_option = opts.fetch(:stencil, false)
        @stencil_attachment = case stencil_option
                              when true
                                own_attachment(Renderbuffer.new(context, width: @width, height: @height, format: :depth24_stencil8))
                              when Renderbuffer
                                stencil_option
                              when nil, false
                                nil
                              else
                                raise ResourceError, "Invalid framebuffer stencil attachment: #{stencil_option.inspect}"
                              end

        attach_renderbuffer(gl_const(:STENCIL_ATTACHMENT), @stencil_attachment) if @stencil_attachment
      end

      def own_attachment(resource)
        @owned_attachments << resource
        resource
      end

      def reattach_all
        attach_texture(gl_const(:COLOR_ATTACHMENT0), @color_attachment) if @color_attachment

        if @depth_attachment
          if @depth_attachment.is_a?(Texture)
            attach_texture(gl_const(:DEPTH_ATTACHMENT), @depth_attachment)
          else
            attach_renderbuffer(gl_const(:DEPTH_ATTACHMENT), @depth_attachment)
          end
        end

        attach_renderbuffer(gl_const(:STENCIL_ATTACHMENT), @stencil_attachment) if @stencil_attachment
        attach_renderbuffer(gl_const(:DEPTH_STENCIL_ATTACHMENT), @depth_stencil_attachment) if @depth_stencil_attachment
      end

      def attach_texture(attachment, texture)
        gl_call(:FramebufferTexture2D, @target, attachment, gl_const(:TEXTURE_2D), texture.id, 0)
      end

      def attach_renderbuffer(attachment, renderbuffer)
        gl_call(:FramebufferRenderbuffer, @target, attachment, gl_const(:RENDERBUFFER), renderbuffer.id)
      end

      def validate_complete!
        return unless gl_supports?(:CheckFramebufferStatus)

        status = gl_call(:CheckFramebufferStatus, @target)
        return if status == gl_const(:FRAMEBUFFER_COMPLETE)

        raise ResourceError, "Framebuffer is incomplete (status=#{status})"
      end

      def cleanup_failed_initialization
        delete_gl_id(:DeleteFramebuffers, @id) if @id
        @owned_attachments.each(&:destroy)
        mark_destroyed!
      rescue StandardError
        nil
      end
    end
  end
end
