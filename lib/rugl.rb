# frozen_string_literal: true

require_relative "rugl/version"

module Rugl
  class Error < StandardError; end
  class ShaderCompileError < Error; end
  class ProgramLinkError < Error; end
  class CommandError < Error; end
  class ResourceError < Error; end
  class ContextError < Error; end

  def self.create(**opts)
    Context.new(**opts)
  end

  def self.prop(name)
    Dynamic::Prop.new(name)
  end

  def self.context(name)
    Dynamic::ContextVar.new(name)
  end

  def self.this(name)
    Dynamic::ThisVar.new(name)
  end
end

require_relative "rugl/dynamic"
require_relative "rugl/util"
require_relative "rugl/context"
