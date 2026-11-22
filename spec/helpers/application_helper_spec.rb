require "rails_helper"

RSpec.describe ApplicationHelper, type: :helper do
  describe "#brick_class" do
    let(:parts) { %w[Intro Verse Chorus Bridge Solo Outro] }

    it "gives every part of a song its own colour, in the order the parts stand" do
      expect(parts.first(5).map { |part| helper.brick_class(parts, part) })
        .to eq(%w[brick-1 brick-2 brick-3 brick-4 brick-0])
    end

    it "starts over when the colours run out" do
      expect(helper.brick_class(parts, "Outro")).to eq("brick-1")
    end

    it "leaves a part the song does not know without a colour" do
      expect(helper.brick_class(parts, "Coda")).to be_nil
    end
  end
end
