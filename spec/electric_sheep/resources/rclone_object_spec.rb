require 'spec_helper'

describe ElectricSheep::Resources::RcloneObject do
  include Support::Options
  include Support::Files::Named
  include Support::Files::Extended

  it do
    defines_options :remote, :kind
    requires :remote
  end

  it 'is remote only' do
    subject.new.local?.must_equal false
  end

  it 'knows whether it is a directory' do
    subject.new(kind: 'directory').directory?.must_equal true
    subject.new(kind: 'file').directory?.must_equal false
    subject.new(kind: 'file').file?.must_equal true
  end

  it 'normalizes its path' do
    subject.new(path: 'path/to/file.ext').tap do |resource|
      resource.extension.must_equal '.ext'
      resource.basename.must_equal 'file'
      resource.parent.must_equal 'path/to'
    end
  end

  it 'converts to a location' do
    location = subject.new(remote: 'store', parent: 'dir').to_location
    location.id.must_equal 'store:dir'
    location.type.must_equal :remote
  end
end
