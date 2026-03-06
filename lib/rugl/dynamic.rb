# frozen_string_literal: true

module Rugl
  module Dynamic
    class Base
      attr_reader :name

      def initialize(name)
        @name = normalize_name(name)
      end

      private

      def normalize_name(name)
        case name
        when Symbol
          name
        when String
          name.strip.to_sym
        else
          raise ArgumentError, "Dynamic marker name must be a Symbol or String"
        end
      end
    end

    class Prop < Base; end
    class ContextVar < Base; end
    class ThisVar < Base; end

    module_function

    def dynamic?(value)
      value.is_a?(Base) || value.is_a?(Proc)
    end

    def resolve(value, context:, props:, this_obj: nil)
      case value
      when Prop
        fetch_key!(props, value.name, scope: "prop")
      when ContextVar
        fetch_key!(context, value.name, scope: "context")
      when ThisVar
        raise CommandError, "Missing this object" if this_obj.nil?

        fetch_key!(this_obj, value.name, scope: "this")
      when Proc
        resolve_proc(value, context: context, props: props)
      when Array
        value.map { |entry| resolve(entry, context: context, props: props, this_obj: this_obj) }
      when Hash
        value.each_with_object({}) do |(key, entry), memo|
          memo[key] = resolve(entry, context: context, props: props, this_obj: this_obj)
        end
      else
        value
      end
    end

    def resolve_proc(proc_value, context:, props:)
      case proc_value.arity
      when 0
        proc_value.call
      when 1
        proc_value.call(context)
      else
        proc_value.call(context, props)
      end
    end
    private_class_method :resolve_proc

    def fetch_key!(source, key, scope:)
      normalized = normalize_source(source)
      return normalized[key] if normalized.key?(key)

      raise CommandError, "Missing #{scope}: #{key}"
    end
    private_class_method :fetch_key!

    def normalize_source(source)
      return source if source.respond_to?(:key?) && source.respond_to?(:[])

      return source.to_h if source.respond_to?(:to_h)

      raise CommandError, "Dynamic source does not support Hash-like access"
    end
    private_class_method :normalize_source
  end
end
