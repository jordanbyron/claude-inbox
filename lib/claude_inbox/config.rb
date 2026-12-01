# frozen_string_literal: true

require "shellwords"
require_relative "../claude_inbox"

module ClaudeInbox
  # Arguments for every launch. They go before the typed ones, so a typed
  # flag wins.
  module Config
    PATH = File.join(CONFIG_DIR, "config")

    def self.argv(typed, path:)
      args(path) + typed
    end

    def self.args(path)
      File.readlines(path).flat_map { |line| Shellwords.split(line.sub(/(\A|\s)#.*/, "")) }
    rescue Errno::ENOENT
      []
    rescue ArgumentError => e
      raise ArgumentError, "#{path}: #{e.message}"
    end
    private_class_method :args
  end
end
