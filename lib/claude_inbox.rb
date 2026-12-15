# frozen_string_literal: true

module ClaudeInbox
  VERSION = "0.15.0"
  ROOT = File.expand_path("..", __dir__)
  CHECKOUT = File.exist?(File.join(ROOT, ".git"))
  CONFIG_DIR = File.join(Dir.home, ".config", "claude-inbox")
end
