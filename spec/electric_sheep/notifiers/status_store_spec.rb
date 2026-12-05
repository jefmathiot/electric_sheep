require 'spec_helper'
require 'tmpdir'

describe ElectricSheep::Notifiers::StatusStore do
  let(:job) { stub(id: 'My-Job') }

  it 'reads nothing when no status has been stored' do
    Dir.mktmpdir do |dir|
      host = stub(working_directory: dir)
      subject.new(host, job).read.must_be_nil
    end
  end

  it 'writes and reads back the status in the job directory' do
    Dir.mktmpdir do |dir|
      store = subject.new(stub(working_directory: dir), job)
      store.write(:failed).must_equal true
      store.read.must_equal :failed
      File.read(File.join(dir, 'my-job', '.last_status')).must_equal 'failed'
      store.write(:success)
      store.read.must_equal :success
    end
  end

  it 'expands $HOME' do
    store = subject.new(stub(working_directory: '$HOME/.es'), job)
    store.path.must_equal File.join(Dir.home, '.es', 'my-job', '.last_status')
    subject.new(stub(working_directory: nil), job).path
           .must_equal File.join(Dir.home, '.electric_sheep', 'my-job',
                                 '.last_status')
  end

  it 'does not raise on I/O errors' do
    store = subject.new(stub(working_directory: '/dev/null/nope'), job)
    store.read.must_be_nil
    store.write(:success).must_equal false
  end
end
