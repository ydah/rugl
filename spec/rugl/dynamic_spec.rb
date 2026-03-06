# frozen_string_literal: true

RSpec.describe Rugl::Dynamic do
  describe ".dynamic?" do
    it "returns true for markers and proc" do
      expect(described_class.dynamic?(Rugl.prop(:x))).to be(true)
      expect(described_class.dynamic?(Rugl.context(:x))).to be(true)
      expect(described_class.dynamic?(Rugl.this(:x))).to be(true)
      expect(described_class.dynamic?(-> {})).to be(true)
    end

    it "returns false for static values" do
      expect(described_class.dynamic?(42)).to be(false)
      expect(described_class.dynamic?("value")).to be(false)
    end
  end

  describe ".resolve" do
    let(:context) { { tick: 10, time: 1.25 } }
    let(:props) { { color: [1, 0, 0, 1], count: 3 } }
    let(:this_obj) { { model: [1, 0, 0, 1] } }

    it "resolves prop markers" do
      value = described_class.resolve(Rugl.prop(:count), context: context, props: props)

      expect(value).to eq(3)
    end

    it "resolves context markers" do
      value = described_class.resolve(Rugl.context(:time), context: context, props: props)

      expect(value).to eq(1.25)
    end

    it "resolves this markers" do
      value = described_class.resolve(Rugl.this(:model), context: context, props: props, this_obj: this_obj)

      expect(value).to eq([1, 0, 0, 1])
    end

    it "resolves procs" do
      value = described_class.resolve(->(ctx, p) { ctx[:tick] + p[:count] }, context: context, props: props)

      expect(value).to eq(13)
    end

    it "resolves nested arrays and hashes" do
      value = described_class.resolve(
        {
          c: Rugl.prop(:color),
          nested: [Rugl.context(:tick), -> { 2 }]
        },
        context: context,
        props: props
      )

      expect(value).to eq({ c: [1, 0, 0, 1], nested: [10, 2] })
    end

    it "raises for missing prop" do
      expect do
        described_class.resolve(Rugl.prop(:missing), context: context, props: props)
      end.to raise_error(Rugl::CommandError, "Missing prop: missing")
    end

    it "raises for missing context" do
      expect do
        described_class.resolve(Rugl.context(:missing), context: context, props: props)
      end.to raise_error(Rugl::CommandError, "Missing context: missing")
    end

    it "raises for missing this scope" do
      expect do
        described_class.resolve(Rugl.this(:model), context: context, props: props)
      end.to raise_error(Rugl::CommandError, "Missing this object")
    end
  end
end
