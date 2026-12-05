require 'spec_helper'

describe ElectricSheep::Spawn do
  it 'returns empty outputs' do
    subject.exec('true').must_equal(out: '', err: '', exit_status: 0)
  end

  it 'returns the exit status' do
    subject.exec('exit 3')[:exit_status].must_equal 3
  end

  describe 'with an stdout' do
    let(:cmd) { 'echo x' }

    it 'adds the stdout in return hash' do
      subject.exec(cmd).must_equal(out: 'x', err: '', exit_status: 0)
    end

    it 'logs the stdout' do
      logger = mock
      logger.expects(:debug).with('x')
      subject.exec(cmd, logger)
    end
  end

  describe 'with an stderr' do
    it 'adds the stderr in the return hash' do
      subject.exec('echo y >&2; exit 1')
             .must_equal(out: '', err: 'y', exit_status: 1)
    end
  end

  it 'runs the command through a shell' do
    subject.exec('echo "a b" | tr a c')[:out].must_equal 'c b'
  end
end
