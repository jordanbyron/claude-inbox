# frozen_string_literal: true

module ClaudeInbox
  VERSION = "0.15.0"
  CHECKOUT = File.exist?(File.expand_path("../.git", __dir__))
  CONFIG_DIR = File.join(Dir.home, ".config", "claude-inbox")
end
