# frozen_string_literal: true

module Rugl
  module State
    class Blend
      class << self
        def apply(gl:, params:)
          state = normalize(params)

          if state[:enable]
            Util.gl_call(gl, :Enable, Util.gl_const(:BLEND, gl: gl))
            apply_func(gl, state[:func])
            apply_equation(gl, state[:equation])
            apply_color(gl, state[:color])
          else
            Util.gl_call(gl, :Disable, Util.gl_const(:BLEND, gl: gl))
          end
        end

        def default
          {
            enable: false,
            func: {
              src_rgb: :one,
              dst_rgb: :zero,
              src_alpha: :one,
              dst_alpha: :zero
            },
            equation: {
              rgb: :add,
              alpha: :add
            },
            color: [0.0, 0.0, 0.0, 0.0]
          }
        end

        private

        def normalize(params)
          params = {} if params.nil?
          base = default

          func_input = params.fetch(:func, {})
          equation_input = params.fetch(:equation, {})

          {
            enable: params.fetch(:enable, base[:enable]),
            func: normalize_func(base[:func], func_input),
            equation: normalize_equation(base[:equation], equation_input),
            color: params.fetch(:color, base[:color])
          }
        end

        def normalize_func(base, input)
          if input.is_a?(Hash)
            src = input[:src]
            dst = input[:dst]
            {
              src_rgb: input.fetch(:src_rgb, src || base[:src_rgb]),
              dst_rgb: input.fetch(:dst_rgb, dst || base[:dst_rgb]),
              src_alpha: input.fetch(:src_alpha, src || base[:src_alpha]),
              dst_alpha: input.fetch(:dst_alpha, dst || base[:dst_alpha])
            }
          else
            {
              src_rgb: input || base[:src_rgb],
              dst_rgb: base[:dst_rgb],
              src_alpha: input || base[:src_alpha],
              dst_alpha: base[:dst_alpha]
            }
          end
        end

        def normalize_equation(base, input)
          if input.is_a?(Hash)
            {
              rgb: input.fetch(:rgb, base[:rgb]),
              alpha: input.fetch(:alpha, base[:alpha])
            }
          else
            {
              rgb: input || base[:rgb],
              alpha: input || base[:alpha]
            }
          end
        end

        def apply_func(gl, func)
          Util.gl_call(
            gl,
            :BlendFuncSeparate,
            Util.to_gl_blend_func(func[:src_rgb], gl: gl),
            Util.to_gl_blend_func(func[:dst_rgb], gl: gl),
            Util.to_gl_blend_func(func[:src_alpha], gl: gl),
            Util.to_gl_blend_func(func[:dst_alpha], gl: gl)
          )
        end

        def apply_equation(gl, equation)
          Util.gl_call(
            gl,
            :BlendEquationSeparate,
            Util.to_gl_blend_equation(equation[:rgb], gl: gl),
            Util.to_gl_blend_equation(equation[:alpha], gl: gl)
          )
        end

        def apply_color(gl, color)
          values = Array(color).map(&:to_f)
          values = values[0, 4]
          values << 0.0 while values.length < 4
          Util.gl_call(gl, :BlendColor, *values)
        end
      end
    end
  end
end
