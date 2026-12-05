require 'spec_helper'

describe ElectricSheep::Metadata::Transport do
  include Support::Hosts
  include Support::Options

  let(:config) do
    ElectricSheep::Config.new
  end

  it do
    defines_options :action, :agent, :to
    requires :action, :agent, :to
  end

  it 'describes a copy' do
    subject.new(config, action: :copy).tap do |subject|
      subject.copy?.must_equal true
      subject.move?.must_equal false
    end
  end

  it 'describes a move' do
    subject.new(config, action: :move).tap do |subject|
      subject.move?.must_equal true
      subject.copy?.must_equal false
    end
  end

  it do
    expects_validation_error(subject.new(config, agent: 'foo'), :transport,
                             'Unknown transport "foo"')
  end

  it 'resolves the agent class' do
    ElectricSheep::Agents::Register
      .expects(:transport).with('foo')
      .returns(Object)
    subject.new(config, agent: 'foo').agent_klazz.must_equal Object
  end
end

describe ElectricSheep::Metadata::Transport, 'keep option' do
  let(:config) { ElectricSheep::Config.new }

  def build(keep)
    subject.new(config, action: :copy, agent: 'scp', to: 'h', keep: keep)
  end

  it 'defines the option' do
    subject.options.include?(:keep).must_equal true
  end

  it 'validates the keep option' do
    [3, { last: 3, daily: 7, weekly: 4, monthly: 6 }].each do |keep|
      transport = build(keep)
      transport.validate
      transport.errors[:keep].must_be_nil
    end
    [0, { yearly: 1 }, { last: -1 }, 'x'].each do |keep|
      transport = build(keep)
      transport.validate.must_equal false
      transport.errors[:keep].wont_be_nil
    end
  end
end
