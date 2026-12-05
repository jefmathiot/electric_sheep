require 'spec_helper'

describe ElectricSheep::Retention::Pruner do
  let(:interactor) { mock }
  let(:logger) { stub_everything }
  let(:resource) do
    stub(name: 'db-20240103-000000.sql', basename: 'db', extension: '.sql')
  end

  def prune(keep = 1)
    subject.new(interactor, '/dir', resource, keep, logger).run!
  end

  it 'counts the resource even when the listing misses it' do
    interactor.stubs(:list_files).returns(['db-20240102-000000.sql'])
    interactor.expects(:delete_entry!).with('/dir', 'db-20240102-000000.sql')
    prune
  end

  it 'never touches unrelated entries' do
    interactor.stubs(:list_files).returns(%w[readme db-20240102-000000.sql.bak
                                             other-20240102-000000.sql])
    interactor.expects(:delete_entry!).never
    prune
  end

  it 'logs a summary' do
    interactor.stubs(:list_files).returns(['db-20240102-000000.sql'])
    interactor.stubs(:delete_entry!)
    logger.expects(:info).with(regexp_matches(/deleted db-2024/))
    logger.expects(:info).with(regexp_matches(/deleted 1 of 1/))
    prune
  end
end
