# frozen_string_literal: true

require "tmpdir"

RSpec.describe ClaudeInbox::Trust do
  describe "projects" do
    let(:dir) { Dir.mktmpdir }
    let(:path) { File.join(dir, "claude.json") }

    after { FileUtils.remove_entry(dir) }

    it "lists the directories whose trust dialog was accepted" do
      expect(described_class.projects(path: fixture_path("claude.json"))).to eq(["/Users/me/code/claude-inbox", "/Users/me/code/comma3"])
    end

    it "lists none when the file is missing, unparsable or another shape" do
      expect(described_class.projects(path: path)).to eq([])
      ["{", "[]", '"projects"', '{"projects": []}', '{"projects": {"/x": true}}'].each do |body|
        File.write(path, body)
        expect(described_class.projects(path: path)).to eq([])
      end
    end

    it "skips a key that is not an absolute path" do
      accepted = {"hasTrustDialogAccepted" => true}
      File.write(path, JSON.generate("projects" => {"code/x" => accepted, "/a\0b" => accepted, "/ok" => accepted}))
      expect(described_class.projects(path: path)).to eq(["/ok"])
    end
  end
end
