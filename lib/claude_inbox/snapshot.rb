# frozen_string_literal: true

require_relative "../claude_inbox"
require_relative "records"

module ClaudeInbox
  # The sections as the screen shows them, written to a file for another
  # front end to read, so the triage rules run once, here. Rewritten when
  # the rows change and every HEARTBEAT seconds regardless, so a reader can
  # tell a quiet inbox from one that has quit.
  class Snapshot
    DEFAULT_PATH = File.join(CONFIG_DIR, "snapshot.json")
    HEARTBEAT = 5

    def self.disabled = new(path: nil)

    def initialize(path: DEFAULT_PATH)
      @path = path
      @update = nil
      @body = nil
      @written_at = nil
      @mutex = Mutex.new
    end

    # The notice for a newer claude-inbox, or nil. Held here rather than passed
    # to each write because the poller writes too, without knowing of it.
    attr_writer :update

    # Called from the poller's threads and the screen's alike.
    def write(sections, now)
      return unless @path
      body = {"sections" => sections.to_h { |name, rows| [name.to_s, rows.map { |row| row_hash(row) }] }, "update" => @update}.compact
      @mutex.synchronize do
        return if body == @body && now.to_i - @written_at < HEARTBEAT
        @body = body
        @written_at = now.to_i
        Records.save(@path, {"version" => 1, "written_at" => @written_at, **body})
      end
    end

    private

    def row_hash(row)
      s = row.session
      pr = s.pr
      {
        "id" => row.key, "harness" => s.harness_name.to_s, "session" => s.session_id, "label" => row.label, "state" => STATE_WORDS.fetch(s.effective_state, s.effective_state), "actionable" => s.attachable?,
        "waiting" => s.waiting_on_work? || nil, "unread" => row.unread? || nil, "line" => s.line, "wake_at" => row.wake_at, "remote" => s.remote_url, "color" => s.color,
        "last_message_at" => s.last_message_at&.to_i,
        "pr" => pr && {"short" => pr.short, "state" => pr.state&.downcase, "url" => pr.url},
        **backend(s)
      }.compact
    end

    # What tria needs to open a row itself, for the rows its server runs.
    def backend(s) = s.provider ? {"backend" => s.harness.to_s, "thread" => s.id, "cwd" => s.cwd} : {}
  end
end
