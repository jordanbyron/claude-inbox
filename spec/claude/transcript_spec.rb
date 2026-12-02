# frozen_string_literal: true

require "tmpdir"

RSpec.describe ClaudeInbox::Claude::Transcript do
  subject(:transcript) { described_class.new }

  let(:home) { Dir.mktmpdir }
  let(:path) { described_class.path("/Users/x/code/app", "u1", home: home) }
  let(:term) { session(id: nil, kind: "interactive", cwd: "/Users/x/code/app", session_id: "u1", status: "busy") }
  let(:user) do
    {"type" => "user", "timestamp" => "2026-10-21T15:00:00.000Z",
     "message" => {"role" => "user", "content" => "hi"}}
  end
  let(:assistant) do
    {"type" => "assistant", "timestamp" => "2026-10-21T15:01:30.000Z",
     "message" => {"role" => "assistant", "content" => []}}
  end
  let(:bookkeeping) do
    [{"type" => "last-prompt", "prompt" => "hi"}, {"type" => "cost-state", "costUSD" => 1},
      {"type" => "system", "timestamp" => "2026-10-21T16:00:00.000Z"}]
  end
  let(:write) do
    lambda do |records|
      FileUtils.mkdir_p(File.dirname(path))
      File.write(path, records.map { |r| JSON.generate(r) }.join("\n") + "\n")
    end
  end

  after { FileUtils.rm_rf(home) }

  it "keeps a directory's transcripts under a name with every slash and dot made a dash" do
    expect(described_class.path("/Users/x/.claude/w/p", "u1", home: "/Users/x")).to eq("/Users/x/.claude/projects/-Users-x--claude-w-p/u1.jsonl")
  end

  it "reads the time of the last message past the records that carry none" do
    write.call([user, assistant, *bookkeeping])
    expect(transcript.last_message_at(path)).to eq(Time.utc(2026, 10, 21, 15, 1, 30))
  end

  it "reaches a message that sits behind more than one chunk of other records" do
    filler = {"type" => "attachment", "timestamp" => "2026-10-21T15:02:00.000Z",
              "attachment" => "x" * described_class::CHUNK}
    write.call([user, filler, filler, bookkeeping.first])
    expect(transcript.last_message_at(path)).to eq(Time.utc(2026, 10, 21, 15, 0, 0))
  end

  it "answers nil for a missing file, an empty one and one with no message yet" do
    expect(transcript.last_message_at(path)).to be_nil
    write.call([])
    expect(transcript.last_message_at(path)).to be_nil
    write.call(bookkeeping)
    expect(transcript.last_message_at(path)).to be_nil
    expect(transcript.last_message_at(nil)).to be_nil
  end

  it "reads a file again only once it has grown" do
    write.call([user])
    expect(transcript.last_message_at(path)).to eq(Time.utc(2026, 10, 21, 15, 0, 0))
    write.call([user.merge("timestamp" => "2026-10-21T15:09:00.000Z")])
    expect(transcript.last_message_at(path)).to eq(Time.utc(2026, 10, 21, 15, 0, 0))
    write.call([user, assistant])
    expect(transcript.last_message_at(path)).to eq(Time.utc(2026, 10, 21, 15, 1, 30))
  end

  describe "the last messages" do
    let(:reminder) { user.merge("message" => {"role" => "user", "content" => "<system-reminder>\nnew tools\n</system-reminder>"}) }
    let(:tool_call) { assistant.merge("message" => {"role" => "assistant", "content" => [{"type" => "tool_use", "name" => "Bash"}]}) }
    let(:tool_result) { user.merge("message" => {"role" => "user", "content" => [{"type" => "tool_result", "content" => "ok"}]}) }
    let(:answer) do
      assistant.merge("message" => {"role" => "assistant",
                                    "content" => [{"type" => "thinking", "thinking" => "hm"}, {"type" => "text", "text" => "done: "}, {"type" => "text", "text" => "it boots"}]})
    end

    it "gives what the person and the agent said, oldest first, past tool calls, results and the CLI's reminders" do
      write.call([user, reminder, tool_call, tool_result, answer, *bookkeeping])
      expect(transcript.last_messages(term, count: 4, home: home)).to eq([["user", "hi"], ["assistant", "done: \nit boots"]])
    end

    it "stops at the count, keeping the newest" do
      write.call([user, answer, user.merge("message" => {"role" => "user", "content" => "<system-reminder>x</system-reminder>again"}), answer])
      expect(transcript.last_messages(term, count: 2, home: home)).to eq([["user", "again"], ["assistant", "done: \nit boots"]])
    end

    it "has none for a session with no transcript" do
      expect(transcript.last_messages(term, count: 4, home: home)).to eq([])
      expect(transcript.last_messages(session(id: nil, kind: "interactive", cwd: nil, session_id: nil), count: 4, home: home)).to eq([])
    end
  end

  it "finds a background session's transcript through its job file and an interactive one's through its directory" do
    write.call([user])
    named = File.join(home, "elsewhere.jsonl")
    File.write(named, JSON.generate(assistant) + "\n")
    bg = session(id: "abc12345", cwd: "/moved", session_id: "u1", transcript_path: named)
    lost = session(id: nil, kind: "interactive", cwd: "/Users/x/other", session_id: "u2", status: "busy")
    at = transcript.enrich([bg, term, lost], home: home).map(&:last_message_at)
    expect(at).to eq([Time.utc(2026, 10, 21, 15, 1, 30), Time.utc(2026, 10, 21, 15, 0, 0), nil])
  end
end
