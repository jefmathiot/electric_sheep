require 'spec_helper'

describe ElectricSheep::Interactors::RcloneInteractor do
  let(:shell) { mock }
  let(:local) { mock }
  let(:interactor) { subject.new(shell, config: '/etc/my rclone.conf', flags: ['--transfers', '4']) }
  let(:plain) { subject.new(shell) }
  let(:prefix) { 'rclone %s --config /etc/my\ rclone.conf --transfers 4' }

  def remote(directory: false)
    stub(remote: 'store', path: 'path/to/file.ext', directory?: directory)
  end

  def result(out = '')
    { out: out, err: '', exit_status: 0 }
  end

  it 'is stateless' do
    yielded = false
    plain.in_session { yielded = true }
    yielded.must_equal true
  end

  it 'uploads a file with copyto' do
    local.expects(:expand_path).with('in').returns('/local/in')
    shell.expects(:exec)
         .with("#{prefix % 'copyto'} /local/in store:path/to/file.ext")
    interactor.upload!(stub(path: 'in', directory?: false), remote, local)
  end

  it 'uploads a directory with copy' do
    local.expects(:expand_path).with('in').returns('/local/in')
    shell.expects(:exec)
         .with("#{prefix % 'copy'} /local/in store:path/to/file.ext")
    interactor.upload!(stub(path: 'in', directory?: true),
                       remote(directory: true), local)
  end

  it 'downloads a file without config nor flags' do
    local.expects(:expand_path).with('out').returns('/local/out')
    shell.expects(:exec)
         .with('rclone copyto store:path/to/file.ext /local/out')
    plain.download!(remote, stub(path: 'out'), local)
  end

  it 'downloads a directory' do
    local.expects(:expand_path).with('out').returns('/local/out')
    shell.expects(:exec)
         .with('rclone copy store:path/to/file.ext /local/out')
    plain.download!(remote(directory: true), stub(path: 'out'), local)
  end

  it 'escapes flags' do
    subject.new(shell, flags: ['--bwlimit=1M', '--x y'])
           .send(:cmd, 'copy', ['a'])
           .must_equal 'rclone copy --bwlimit\=1M --x\ y a'
  end

  it 'stats a resource' do
    shell.expects(:exec)
         .with("#{prefix % 'size'} --json store:path/to/file.ext")
         .returns(result('{"count":1,"bytes":1234}'))
    interactor.stat(remote).must_equal 1234
  end

  it 'deletes a file' do
    shell.expects(:exec)
         .with("#{prefix % 'deletefile'} store:path/to/file.ext")
    interactor.delete!(remote)
  end

  it 'purges a directory' do
    shell.expects(:exec).with("#{prefix % 'purge'} store:path/to/file.ext")
    interactor.delete!(remote(directory: true))
  end

  describe 'retention contract' do
    let(:lsjson) do
      'rclone lsjson --no-modtime --no-mimetype store:backups'
    end

    let(:listing) do
      '[{"Name":"a.tgz","IsDir":false},{"Name":"d","IsDir":true}]'
    end

    it 'lists entry names' do
      shell.expects(:exec).with(lsjson).returns(result(listing))
      plain.list_files('store:backups').must_equal ['a.tgz', 'd']
    end

    it 'returns [] if the directory does not exist' do
      shell.expects(:exec).with(lsjson)
           .raises(RuntimeError, 'Failed to lsjson: directory not found')
      plain.list_files('store:backups').must_equal []
    end

    it 'raises on other errors' do
      shell.expects(:exec).with(lsjson).raises(RuntimeError, 'boom')
      proc { plain.list_files('store:backups') }.must_raise RuntimeError
    end

    it 'deletes a file entry' do
      shell.expects(:exec).with(lsjson).returns(result(listing))
      shell.expects(:exec).with('rclone deletefile store:backups/a.tgz')
      plain.delete_entry!('store:backups', 'a.tgz')
    end

    it 'purges a directory entry' do
      shell.expects(:exec).with(lsjson).returns(result(listing))
      shell.expects(:exec).with('rclone purge store:backups/d')
      plain.delete_entry!('store:backups', 'd')
    end

    it 'handles remote roots' do
      shell.expects(:exec).with('rclone lsjson --no-modtime --no-mimetype store:')
           .returns(result(listing))
      shell.expects(:exec).with('rclone purge store:d')
      plain.delete_entry!('store:', 'd')
    end

    it 'refuses unsafe entry names' do
      ['', '.', '..', 'a/b'].each do |name|
        proc { plain.delete_entry!('store:backups', name) }
          .must_raise ElectricSheep::SheepException
      end
    end
  end
end
