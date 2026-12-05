require 'spec_helper'
# rubocop:disable Lint/ConstantDefinitionInBlock

describe ElectricSheep::Agent do
  class AgentOptionsMetadata < ElectricSheep::Metadata::Base
    option :format
    option :test
    option :select
    option :with
    option :plain
  end

  class OptionsAgent
    include ElectricSheep::Agent

    def initialize(metadata)
      @metadata = metadata
    end

    def read(name)
      option(name)
    end
  end

  let(:agent) do
    OptionsAgent.new(AgentOptionsMetadata.new(
                       format: 'custom', test: 't', select: 's', with: 'w', plain: 'p'
                     ))
  end

  it 'reads options named like private Kernel methods' do
    %i[format test select].each do |name|
      agent.read(name).must_equal({ format: 'custom', test: 't',
                                    select: 's' }[name])
    end
  end

  it 'reads the with option despite Object#with' do
    agent.read(:with).must_equal 'w'
  end

  it 'reads regular options' do
    agent.read(:plain).must_equal 'p'
  end
end
# rubocop:enable Lint/ConstantDefinitionInBlock
