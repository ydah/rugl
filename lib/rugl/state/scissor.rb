# frozen_string_literal: true

module Rugl
  module State
    class Scissor
      class << self
        def apply(gl:, params:)
          state = normalize(params)

          if state[:enable]
            Util.gl_call(gl, :Enable, Util.gl_const(:SCISSOR_TEST, gl: gl))
            box = state[:box]
            Util.gl_call(gl, :Scissor, box[:x].to_i, box[:y].to_i, box[:width].to_i, box[:height].to_i)
          else
            Util.gl_call(gl, :Disable, Util.gl_const(:SCISSOR_TEST, gl: gl))
          end
        end

        def default
          {
            enable: false,
            box: { x: 0, y: 0, width: 0, height: 0 }
          }
        end

        private

        def normalize(params)
          base = default
          params ||= {}

          {
            enable: params.fetch(:enable, base[:enable]),
            box: base[:box].merge(params.fetch(:box, {}))
          }
        end
      end
    end
  end
end
