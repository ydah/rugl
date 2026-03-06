# frozen_string_literal: true

module Rugl
  module State
    class PolygonOffset
      class << self
        def apply(gl:, params:)
          state = normalize(params)

          if state[:enable]
            Util.gl_call(gl, :Enable, Util.gl_const(:POLYGON_OFFSET_FILL, gl: gl))
            offset = state[:offset]
            Util.gl_call(gl, :PolygonOffset, offset[:factor].to_f, offset[:units].to_f)
          else
            Util.gl_call(gl, :Disable, Util.gl_const(:POLYGON_OFFSET_FILL, gl: gl))
          end
        end

        def default
          {
            enable: false,
            offset: { factor: 0.0, units: 0.0 }
          }
        end

        private

        def normalize(params)
          base = default
          params ||= {}

          {
            enable: params.fetch(:enable, base[:enable]),
            offset: base[:offset].merge(params.fetch(:offset, {}))
          }
        end
      end
    end
  end
end
