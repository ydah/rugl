# frozen_string_literal: true

module Rugl
  module State
    class Cull
      class << self
        def apply(gl:, params:)
          state = default.merge(params || {})

          if state[:enable]
            Util.gl_call(gl, :Enable, Util.gl_const(:CULL_FACE, gl: gl))
            Util.gl_call(gl, :CullFace, Util.to_gl_cull_face(state[:face], gl: gl))
          else
            Util.gl_call(gl, :Disable, Util.gl_const(:CULL_FACE, gl: gl))
          end
        end

        def default
          {
            enable: false,
            face: :back
          }
        end
      end
    end
  end
end
