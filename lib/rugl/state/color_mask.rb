# frozen_string_literal: true

module Rugl
  module State
    class ColorMask
      class << self
        def apply(gl:, params:)
          mask = normalize(params)
          Util.gl_call(gl, :ColorMask, *mask)
        end

        def default
          [true, true, true, true]
        end

        private

        def normalize(params)
          values = params.nil? ? default : Array(params)
          values = values[0, 4]
          values << true while values.length < 4
          values.map { |value| !!value }
        end
      end
    end
  end
end
