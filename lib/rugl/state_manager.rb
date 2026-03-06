# frozen_string_literal: true

require_relative "state/blend"
require_relative "state/depth"
require_relative "state/stencil"
require_relative "state/scissor"
require_relative "state/cull"
require_relative "state/polygon_offset"
require_relative "state/color_mask"

module Rugl
  class StateManager
    HANDLERS = {
      blend: ->(gl, value) { State::Blend.apply(gl: gl, params: value) },
      depth: ->(gl, value) { State::Depth.apply(gl: gl, params: value) },
      stencil: ->(gl, value) { State::Stencil.apply(gl: gl, params: value) },
      scissor: ->(gl, value) { State::Scissor.apply(gl: gl, params: value) },
      cull: ->(gl, value) { State::Cull.apply(gl: gl, params: value) },
      polygon_offset: ->(gl, value) { State::PolygonOffset.apply(gl: gl, params: value) },
      color_mask: ->(gl, value) { State::ColorMask.apply(gl: gl, params: value) }
    }.freeze

    attr_reader :current

    def initialize(gl: nil)
      @gl = gl
      @current = default_state
    end

    def apply(command_state, context:, props:)
      return {} unless @gl
      return {} if command_state.nil? || command_state.empty?

      previous = {}

      command_state.each do |key, value|
        resolved = Dynamic.resolve(value, context: context, props: props)
        next if @current[key] == resolved

        previous[key] = @current[key]
        set_gl_state(key, resolved)
        @current[key] = deep_copy(resolved)
      end

      previous
    end

    def restore(previous_state)
      return if !@gl || previous_state.nil? || previous_state.empty?

      previous_state.each do |key, value|
        set_gl_state(key, value)
        @current[key] = deep_copy(value)
      end
      nil
    end

    private

    def set_gl_state(key, value)
      handler = HANDLERS[key]
      if handler
        handler.call(@gl, value)
        return
      end

      case key
      when :front_face
        Util.gl_call(@gl, :FrontFace, Util.to_gl_front_face(value, gl: @gl))
      when :line_width
        Util.gl_call(@gl, :LineWidth, value.to_f)
      when :dither
        if value
          Util.gl_call(@gl, :Enable, Util.gl_const(:DITHER, gl: @gl))
        else
          Util.gl_call(@gl, :Disable, Util.gl_const(:DITHER, gl: @gl))
        end
      when :sample
        apply_sample_state(value || {})
      when :viewport
        apply_viewport(value)
      else
        raise CommandError, "Unsupported state key: #{key.inspect}"
      end
    end

    def apply_sample_state(value)
      if value[:enable]
        Util.gl_call(@gl, :Enable, Util.gl_const(:SAMPLE_ALPHA_TO_COVERAGE, gl: @gl)) if Util.gl_const(:SAMPLE_ALPHA_TO_COVERAGE, gl: @gl)
      else
        Util.gl_call(@gl, :Disable, Util.gl_const(:SAMPLE_ALPHA_TO_COVERAGE, gl: @gl)) if Util.gl_const(:SAMPLE_ALPHA_TO_COVERAGE, gl: @gl)
      end

      return unless value[:coverage]

      coverage = value[:coverage]
      Util.gl_call(@gl, :SampleCoverage, coverage.fetch(:value, 1.0).to_f, coverage.fetch(:invert, false) ? 1 : 0)
    rescue ArgumentError
      nil
    end

    def apply_viewport(value)
      return if value.nil?
      return unless value.is_a?(Hash)
      return unless value.key?(:width) && value.key?(:height)

      x = value.fetch(:x, 0)
      y = value.fetch(:y, 0)
      width = value.fetch(:width)
      height = value.fetch(:height)
      Util.gl_call(@gl, :Viewport, x.to_i, y.to_i, width.to_i, height.to_i)
    end

    def default_state
      {
        blend: State::Blend.default,
        depth: State::Depth.default,
        stencil: State::Stencil.default,
        scissor: State::Scissor.default,
        cull: State::Cull.default,
        polygon_offset: State::PolygonOffset.default,
        color_mask: State::ColorMask.default,
        front_face: :ccw,
        line_width: 1.0,
        dither: false,
        sample: { enable: false },
        viewport: nil
      }
    end

    def deep_copy(value)
      Marshal.load(Marshal.dump(value))
    rescue StandardError
      value
    end
  end
end
