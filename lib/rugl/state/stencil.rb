# frozen_string_literal: true

module Rugl
  module State
    class Stencil
      class << self
        def apply(gl:, params:)
          state = normalize(params)

          if state[:enable]
            Util.gl_call(gl, :Enable, Util.gl_const(:STENCIL_TEST, gl: gl))
          else
            Util.gl_call(gl, :Disable, Util.gl_const(:STENCIL_TEST, gl: gl))
          end

          Util.gl_call(gl, :StencilMask, state[:mask])

          apply_face_func(gl, :FRONT, state[:func_front])
          apply_face_func(gl, :BACK, state[:func_back])
          apply_face_op(gl, :FRONT, state[:op_front])
          apply_face_op(gl, :BACK, state[:op_back])
        end

        def default
          {
            enable: false,
            mask: 0xFF,
            func_front: { cmp: :always, ref: 0, mask: 0xFF },
            func_back: { cmp: :always, ref: 0, mask: 0xFF },
            op_front: { fail: :keep, zfail: :keep, zpass: :keep },
            op_back: { fail: :keep, zfail: :keep, zpass: :keep }
          }
        end

        private

        def normalize(params)
          params ||= {}
          base = default

          func = params[:func].is_a?(Hash) ? params[:func] : {}
          {
            enable: params.fetch(:enable, base[:enable]),
            mask: params.fetch(:mask, base[:mask]),
            func_front: normalize_func(base[:func_front], params[:func_front] || func),
            func_back: normalize_func(base[:func_back], params[:func_back] || func),
            op_front: normalize_op(base[:op_front], params[:op_front]),
            op_back: normalize_op(base[:op_back], params[:op_back])
          }
        end

        def normalize_func(base, input)
          return base if input.nil?

          {
            cmp: input.fetch(:cmp, base[:cmp]),
            ref: input.fetch(:ref, base[:ref]),
            mask: input.fetch(:mask, base[:mask])
          }
        end

        def normalize_op(base, input)
          return base if input.nil?

          {
            fail: input.fetch(:fail, base[:fail]),
            zfail: input.fetch(:zfail, base[:zfail]),
            zpass: input.fetch(:zpass, base[:zpass])
          }
        end

        def apply_face_func(gl, face, spec)
          Util.gl_call(
            gl,
            :StencilFuncSeparate,
            Util.gl_const(face, gl: gl),
            Util.to_gl_depth_func(spec[:cmp], gl: gl),
            spec[:ref].to_i,
            spec[:mask].to_i
          )
        end

        def apply_face_op(gl, face, spec)
          Util.gl_call(
            gl,
            :StencilOpSeparate,
            Util.gl_const(face, gl: gl),
            Util.to_gl_stencil_op(spec[:fail], gl: gl),
            Util.to_gl_stencil_op(spec[:zfail], gl: gl),
            Util.to_gl_stencil_op(spec[:zpass], gl: gl)
          )
        end
      end
    end
  end
end
