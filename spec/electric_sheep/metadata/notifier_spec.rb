require 'spec_helper'

describe ElectricSheep::Metadata::Notifier do
  include Support::Options

  let(:config) do
    ElectricSheep::Config.new
  end

  it do
    defines_options :agent
    requires :agent
  end

  it do
    expects_validation_error(subject.new(config, agent: 'foo'), :notifier,
                             'Unknown notifier "foo"')
  end

  it 'resolves the agent class' do
    ElectricSheep::Agents::Register.expects(:notifier).with('foo')
                                   .returns(Object)
    subject.new(config, agent: 'foo').agent_klazz.must_equal Object
  end

  describe 'notification condition' do
    it 'defines the on option, defaulting to always' do
      defines_options :on
      subject.new(config, agent: 'email').condition.must_equal :always
    end

    it 'accepts symbols and strings' do
      %w[always failure success change].each do |value|
        [value, value.to_sym].each do |on|
          metadata = subject.new(config, agent: 'email', on: on,
                                         from: 'a', to: 'b', using: 'c')
          metadata.condition.must_equal value.to_sym
          metadata.validate.must_equal true
        end
      end
    end

    it 'rejects unknown conditions' do
      expects_validation_error(subject.new(config, agent: 'email', on: 'nope'),
                               :on, 'Invalid notification condition "nope"')
    end
  end
end
